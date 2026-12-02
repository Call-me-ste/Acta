import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/database/database_service.dart';
import 'package:planner/features/backup/backup_controller.dart';
import 'package:planner/features/backup/backup_service.dart';
import 'package:planner/features/notes/note_attachment_store.dart';
import 'package:planner/features/settings/app_settings_controller.dart';
import 'package:planner/features/updates/github_update.dart';
import 'package:planner/features/updates/update_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const tag = 'v1.3.0-build.250';
  const filename = 'acta-$tag-android-arm64.apk';
  final asset = <String, Object>{
    'name': filename,
    'state': 'uploaded',
    'size': 32000000,
    'digest': 'sha256:${'a' * 64}',
    'browser_download_url':
        'https://github.com/Call-me-ste/Acta/releases/download/$tag/$filename',
  };
  Map<String, Object> release([Map<String, Object>? onlyAsset]) => {
        'tag_name': tag,
        'draft': false,
        'prerelease': false,
        'assets': [onlyAsset ?? asset],
      };

  test('segnala una release ufficiale con build più alta', () {
    final update = GitHubUpdate.fromJson(release(), installedBuild: 54);
    expect(update?.build, 250);
    expect(update?.page.toString(), '$actaReleasePage$tag');
  });

  test('ignora release vecchie, bozze, prerelease e APK di altri canali', () {
    expect(GitHubUpdate.fromJson(release(), installedBuild: 250), isNull);
    expect(GitHubUpdate.fromJson(release(), installedBuild: 251), isNull);
    for (final entry in [
      {...release(), 'draft': true},
      {...release(), 'prerelease': true},
      {...release(), 'tag_name': '$tag\n'},
      release({...asset, 'name': 'app-qa-release.apk'}),
      release({...asset, 'digest': 'missing'}),
      release({...asset, 'size': -1}),
      release(
          {...asset, 'browser_download_url': 'https://example.org/$filename'}),
    ]) {
      expect(GitHubUpdate.fromJson(entry, installedBuild: 54), isNull);
    }
  });

  test('raggruppa i controlli e nasconde la scheda per la sessione', () async {
    var calls = 0;
    final controller = UpdateController(
      canCheck: () async => true,
      fetch: () async {
        calls++;
        return GitHubUpdate.fromJson(release());
      },
    );
    addTearDown(controller.dispose);
    await Future.wait([controller.check(), controller.check()]);
    expect(calls, 1);
    expect(controller.visible?.build, 250);
    controller.dismiss();
    expect(controller.visible, isNull);
    expect(controller.available?.build, 250);
    await controller.check();
    expect(calls, 1);
    await controller.check(manual: true);
    expect(calls, 2);
    expect(controller.available?.build, 250);
    expect(controller.visible, isNull);
  });

  test('un errore di rete lascia il banner assente', () async {
    final controller = UpdateController(
      canCheck: () async => true,
      fetch: () async => throw StateError('offline'),
    );
    addTearDown(controller.dispose);
    await controller.check();
    expect(controller.visible, isNull);
    expect(controller.status, UpdateCheckStatus.failed);
  });

  test('una release non pubblicata è distinta da un errore di rete', () async {
    final controller = UpdateController(
      canCheck: () async => true,
      fetch: () async => throw const GitHubReleaseNotFound(),
    );
    addTearDown(controller.dispose);
    await controller.check(manual: true);
    expect(controller.status, UpdateCheckStatus.noPublicRelease);
  });

  test('gli altri canali leggono la release solo su richiesta', () async {
    var calls = 0;
    final controller = UpdateController(
      canCheck: () async => false,
      fetch: () async {
        calls++;
        return GitHubUpdate.fromJson(release());
      },
    );
    addTearDown(controller.dispose);
    await controller.check();
    expect(calls, 0);
    await controller.check(manual: true);
    expect(calls, 1);
    expect(controller.status, UpdateCheckStatus.readOnly);
    expect(controller.latest?.build, 250);
    expect(controller.visible, isNull);
  });

  test(
      'legge data e novità come testo, senza link o istruzioni di installazione',
      () {
    final update = GitHubUpdate.fromJson({
      ...release(),
      'published_at': '2026-11-25T09:00:00Z',
      'body':
          'Novità\n- **Più veloce**\n- [App](https://example.org)\n\nInstallazione\n- Altro',
    });
    expect(update?.publishedAt, DateTime.utc(2026, 11, 25, 9));
    expect(update?.notes, ['Più veloce', 'App']);
    expect(update?.size, 32000000);
    expect(update?.sha256, 'a' * 64);
  });

  test('dal download verificato alla conferma Android con la copia pronta',
      () async {
    final temp = await Directory.systemTemp.createTemp('acta-install-');
    addTearDown(() => temp.delete(recursive: true));
    final database = DatabaseService();
    await database.init(dbPath: ':memory:');
    addTearDown(database.close);
    final backup = BackupController(
      database,
      AppSettingsController(database.settings),
      servizio: BackupService(database, cartella: temp),
    );
    addTearDown(backup.dispose);
    final controller = UpdateController(
      canCheck: () async => true,
      fetch: () async => GitHubUpdate.fromJson(release()),
    );
    addTearDown(controller.dispose);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final calls = <String>[];
    messenger.setMockMethodCallHandler(UpdateController.channel, (call) async {
      calls.add(call.method);
      if (call.method == 'downloadUpdate') {
        expect(call.arguments, containsPair('sha256', 'a' * 64));
        expect(backup.copiaPreAggiornamento, isNull);
      } else if (call.method == 'installUpdate') {
        expect(call.arguments, tag);
        expect(backup.copiaPreAggiornamento, isNotNull);
      }
      return null;
    });
    addTearDown(() =>
        messenger.setMockMethodCallHandler(UpdateController.channel, null));

    await controller.check(manual: true);
    await controller.install(
      controller.available!,
      backup,
      NoteAttachmentStore(database, temp),
    );
    expect(controller.installError, isNull);
    expect(calls, ['downloadUpdate', 'installUpdate']);
  });
}
