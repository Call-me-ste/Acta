import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import '../../core/app_version.dart';
import '../backup/backup_attachment_files.dart';
import '../backup/backup_controller.dart';
import '../notes/note_attachment_store.dart';
import 'github_update.dart';

enum UpdateCheckStatus {
  idle,
  checking,
  available,
  upToDate,
  noCompatibleUpdate,
  noPublicRelease,
  readOnly,
  failed,
}

class UpdateController extends ChangeNotifier {
  UpdateController({
    Future<GitHubUpdate?> Function()? fetch,
    Future<bool> Function()? canCheck,
    this.installationEnabled = true,
  })  : _fetch = fetch ?? fetchGitHubUpdate,
        _canCheck = canCheck ?? _platformCanCheck;

  static const channel = MethodChannel('planner/updates');
  final Future<GitHubUpdate?> Function() _fetch;
  final Future<bool> Function() _canCheck;
  final bool installationEnabled;
  DateTime? _lastCheck;
  DateTime? _lastSuccessfulCheck;
  GitHubUpdate? _latest;
  int? _dismissed;
  bool? _eligible;
  bool _promptOnNext = false;
  bool _disposed = false;
  UpdateCheckStatus _status = UpdateCheckStatus.idle;
  String? _installProgress;
  String? _installError;

  UpdateCheckStatus get status => _status;
  GitHubUpdate? get latest => _latest;
  DateTime? get lastSuccessfulCheck => _lastSuccessfulCheck;
  GitHubUpdate? get available =>
      _status == UpdateCheckStatus.available ? _latest : null;
  GitHubUpdate? get visible =>
      !_promptOnNext || available?.build == _dismissed ? null : available;
  String? get installProgress => _installProgress;
  String? get installError => _installError;

  bool canInstall(GitHubUpdate release) {
    final current = available;
    return _installProgress == null &&
        current?.tag == release.tag &&
        current?.sha256 == release.sha256 &&
        current?.size == release.size;
  }

  static Future<bool> _platformCanCheck() async =>
      await channel.invokeMethod<bool>('canCheck') ?? false;

  Future<void> check({bool manual = false}) async {
    final now = DateTime.now();
    final last = _lastCheck;
    if (_disposed ||
        _installProgress != null ||
        _status == UpdateCheckStatus.checking ||
        (!manual && (!installationEnabled || _eligible == false)) ||
        (!manual &&
            last != null &&
            now.difference(last) < const Duration(minutes: 5))) {
      return;
    }
    _lastCheck = now;
    _setStatus(UpdateCheckStatus.checking);
    try {
      _eligible ??= installationEnabled && await _checkCapability();
      if (_disposed) return;
      if (!manual && _eligible == false) {
        _setStatus(UpdateCheckStatus.idle);
        return;
      }
      final release = await _fetch();
      if (_disposed) return;
      _latest = release;
      _promptOnNext = !manual;
      _lastSuccessfulCheck = DateTime.now();
      _installError = null;
      _setStatus(switch (release?.build) {
        null => UpdateCheckStatus.noCompatibleUpdate,
        final build when build <= AppVersion.build =>
          UpdateCheckStatus.upToDate,
        _ when _eligible == true => UpdateCheckStatus.available,
        _ => UpdateCheckStatus.readOnly,
      });
    } on GitHubReleaseNotFound {
      _latest = null;
      _lastSuccessfulCheck = DateTime.now();
      _setStatus(UpdateCheckStatus.noPublicRelease);
    } catch (_) {
      _setStatus(UpdateCheckStatus.failed);
    }
  }

  Future<bool> _checkCapability() async {
    try {
      return await _canCheck();
    } on MissingPluginException {
      return false;
    }
  }

  Future<void> install(GitHubUpdate release, BackupController backup,
      NoteAttachmentStore attachments) async {
    if (_disposed || !canInstall(release)) return;
    if (backup.occupato) {
      _installError = 'Attendi la fine del backup in corso e riprova.';
      notifyListeners();
      return;
    }
    _installError = null;
    _setProgress('Scarico e verifico l’aggiornamento…');
    try {
      await channel.invokeMethod<void>('downloadUpdate', {
        'tag': release.tag,
        'size': release.size,
        'sha256': release.sha256,
      });
      if (_disposed) return;
      _setProgress('Controllo la copia dei tuoi dati…');
      if (backup.occupato) {
        _installError = 'Attendi la fine del backup in corso e riprova.';
        return;
      }
      await backup.primaDiAggiornare();
      final copy = backup.copiaPreAggiornamento;
      if (backup.errore != null || copy == null) {
        _installError =
            backup.errore ?? 'La copia di sicurezza non è disponibile.';
        return;
      }
      final folder = backup.percorsoCartella;
      await BackupAttachmentFiles.verifyInPool(
        Directory(p.join(folder, 'note-attachments')),
        File(p.join(folder, copy.name)),
        attachments.existingArchiveKey,
      );
      if (_disposed) return;
      _setProgress('Attendi la conferma di Android…');
      await channel.invokeMethod<void>('installUpdate', release.tag);
    } on PlatformException catch (error) {
      _installError = switch (error.code) {
        'permission' =>
          'Consenti ad Acta di installare l’aggiornamento e riprova.',
        'integrity' =>
          'Il file non ha superato i controlli. Riprova più tardi.',
        'download' =>
          'Download non riuscito. Controlla la connessione e lo spazio libero.',
        _ => 'Android non ha aperto la conferma. Riprova.',
      };
    } catch (_) {
      _installError =
          'Impossibile completare l’aggiornamento. Controlla la copia e riprova.';
    } finally {
      if (!_disposed) _setProgress(null);
    }
  }

  void _setProgress(String? value) {
    _installProgress = value;
    notifyListeners();
  }

  void _setStatus(UpdateCheckStatus status) {
    if (_disposed) return;
    _status = status;
    notifyListeners();
  }

  void dismiss([int? build]) {
    _dismissed = build ?? available?.build;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
