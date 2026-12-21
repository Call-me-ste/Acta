import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';
import 'package:cryptography/cryptography.dart';
import 'package:path/path.dart' as p;

import '../../core/sync/encrypted_file_codec.dart';
import '../../core/sync/recovery_envelope.dart';
import 'backup_attachment_files.dart';

class PortableBackupTooLarge extends FormatException {
  const PortableBackupTooLarge()
      : super('La copia supera il limite supportato da Acta.');
}

/// A standalone SQLite snapshot and its immutable attachments, authenticated
/// as one portable archive using the user's recovery key (v1) or a password/PIN
/// envelope wrapping that key (v2, backwards-compatible with v1).
class PortableEncryptedBackup {
  const PortableEncryptedBackup();

  static const extension = '.planner';
  static const _identity = 'planner/portable-backup/v1';
  static const _database = 'planner.db';
  static const _maximumSize = 32 * 1024 * 1024 * 1024;
  static const maximumFileSize = _maximumSize + 4 * 1024 * 1024;
  static const _v1Magic = [80, 76, 65, 1];
  static const _v2Magic = [80, 76, 65, 2];
  static const _maxEnvelopeBytes = 16 * 1024;

  /// Restituisce `true` se [file] usa il formato v2 protetto da password/codice,
  /// `false` se usa il formato v1 (solo chiave di recupero).
  Future<bool> hasPasswordEnvelope(File file) async {
    final raf = await file.open();
    try {
      final magic = await raf.read(4);
      if (_matches(magic, _v2Magic)) return true;
      if (_matches(magic, _v1Magic)) return false;
      throw const FormatException('Formato della copia non riconosciuto.');
    } finally {
      await raf.close();
    }
  }

  /// Sblocca la chiave archivio da un file `.planner` v2 con [password] e ne
  /// verifica l'integrità prima di restituirla.
  Future<SecretKey> unlockWithPassword(File sealed, String password) async {
    if (await sealed.length() > maximumFileSize) {
      throw const PortableBackupTooLarge();
    }
    final (envelopeBytes, payloadOffset) = await _readV2Header(sealed);
    final key = await RecoveryEnvelope.unwrap(
      envelopeBytes,
      password,
      context: RecoveryEnvelope.portableContext,
    );
    await _withInnerPayload(sealed, payloadOffset, (inner) async {
      await verifyKey(inner, key);
    });
    return key;
  }

  Future<void> verifyKey(File sealed, SecretKey key) async {
    if (await sealed.length() > maximumFileSize) {
      throw const PortableBackupTooLarge();
    }
    final bytes = await key.extractBytes();
    Future<void> run(String path) => Isolate.run(
        () => EncryptedFileCodec(SecretKey(bytes)).verify(File(path), identity: _identity));
    if (await hasPasswordEnvelope(sealed)) {
      final (_, offset) = await _readV2Header(sealed);
      await _withInnerPayload(sealed, offset, (inner) => run(inner.path));
      return;
    }
    await run(sealed.path);
  }

  Future<File> write({
    required File database,
    required Directory blobPool,
    required Directory staging,
    required SecretKey key,
  }) async {
    final data = (
      database: database.path,
      pool: blobPool.path,
      stage: staging.path,
      key: await key.extractBytes(),
    );
    return Isolate.run(() => _write(data));
  }

  /// Scrive una copia portatile `.planner` v2: payload v1 cifrato con [key] +
  /// busta PBKDF2/AES-GCM protetta da [password] (o codice trasferimento).
  Future<File> writeWithPassword({
    required File database,
    required Directory blobPool,
    required Directory staging,
    required SecretKey key,
    required String password,
    String filePrefix = 'Acta',
    int iterations = RecoveryEnvelope.defaultIterations,
  }) async {
    final inner = await write(
      database: database,
      blobPool: blobPool,
      staging: staging,
      key: key,
    );
    try {
      final envelope = await RecoveryEnvelope.wrap(
        key,
        password,
        context: RecoveryEnvelope.portableContext,
        iterations: iterations,
      );
      final date = DateTime.now().toIso8601String().substring(0, 10);
      final target = File(p.join(staging.path, '$filePrefix-$date$extension'));
      final header = Uint8List(8)..setRange(0, 4, _v2Magic);
      ByteData.sublistView(header).setUint32(4, envelope.length);
      final out = target.openWrite();
      try {
        out.add(header);
        out.add(envelope);
        await out.addStream(inner.openRead());
        await out.flush();
      } finally {
        await out.close();
      }
      return target;
    } finally {
      if (await inner.exists()) await inner.delete();
    }
  }

  Future<File> read({
    required File sealed,
    required Directory staging,
    required Directory blobPool,
    required SecretKey key,
  }) async {
    final bytes = await key.extractBytes();
    Future<File> run(String path) => Isolate.run(() => _read((
          sealed: path,
          pool: blobPool.path,
          stage: staging.path,
          key: bytes,
        )));
    if (await hasPasswordEnvelope(sealed)) {
      final (_, offset) = await _readV2Header(sealed);
      return _withInnerPayload(sealed, offset, (inner) => run(inner.path));
    }
    return run(sealed.path);
  }

  static bool _matches(List<int> bytes, List<int> magic) =>
      bytes.length == magic.length &&
      List.generate(magic.length, (i) => bytes[i] == magic[i]).every((ok) => ok);

  static Future<(List<int>, int)> _readV2Header(File file) async {
    final raf = await file.open();
    try {
      final header = await raf.read(8);
      if (header.length != 8 || !_matches(header.sublist(0, 4), _v2Magic)) {
        throw const FormatException('Formato copia protetta non valido.');
      }
      final len = ByteData.sublistView(Uint8List.fromList(header)).getUint32(4);
      if (len <= 0 || len > _maxEnvelopeBytes) {
        throw const FormatException('Intestazione copia protetta non valida.');
      }
      final envelope = await raf.read(len);
      if (envelope.length != len) {
        throw const FormatException('Copia protetta incompleta.');
      }
      return (envelope, 8 + len);
    } finally {
      await raf.close();
    }
  }

  static Future<T> _withInnerPayload<T>(
    File sealed,
    int offset,
    Future<T> Function(File inner) action,
  ) async {
    final dir = await sealed.parent.createTemp('.planner-v2-');
    final inner = File(p.join(dir.path, 'payload.planner'));
    try {
      final out = inner.openWrite();
      try {
        await out.addStream(sealed.openRead(offset));
        await out.flush();
      } finally {
        await out.close();
      }
      return await action(inner);
    } finally {
      if (await dir.exists()) await dir.delete(recursive: true);
    }
  }

  static Future<File> _write(
    ({String database, String pool, String stage, List<int> key}) data,
  ) async {
    final database = File(data.database);
    final zip = File(p.join(data.stage, 'content.zip'));
    final codec = EncryptedFileCodec(SecretKey(data.key));
    final attachments = <File>[];
    var size = await database.length();
    for (final id in BackupAttachmentFiles.references(database)) {
      for (final ext in ['.blob', '.thumb']) {
        final file = File(p.join(data.pool, id + ext));
        if (ext == '.thumb' && !await file.exists()) continue;
        size += await file.length();
        if (size > _maximumSize) throw const PortableBackupTooLarge();
        attachments.add(file);
      }
    }
    if (size > _maximumSize) throw const PortableBackupTooLarge();
    try {
      final files = ZipFileEncoder()
        ..create(zip.path, level: ZipFileEncoder.store);
      try {
        await files.addFile(database, _database);
        for (final file in attachments) {
          final name = p.basename(file.path);
          await codec.verify(file, identity: name);
          await files.addFile(file, name);
        }
      } finally {
        await files.close();
      }
      if (await zip.length() > _maximumSize) throw const PortableBackupTooLarge();
      final date = DateTime.now().toIso8601String().substring(0, 10);
      final archive = File(p.join(data.stage, 'Planner-$date$extension'));
      await codec.encrypt(zip, archive, identity: _identity);
      return archive;
    } finally {
      if (await zip.exists()) await zip.delete();
    }
  }

  static Future<File> _read(
    ({String sealed, String pool, String stage, List<int> key}) data,
  ) async {
    final sealed = File(data.sealed);
    if (await sealed.length() > maximumFileSize) throw const PortableBackupTooLarge();
    final codec = EncryptedFileCodec(SecretKey(data.key));
    final zip = File(p.join(data.stage, 'import.zip'));
    await codec.decrypt(sealed, zip, identity: _identity);
    final names = <String>{};
    final stream = InputFileStream(zip.path);
    var total = 0;
    try {
      final archive = ZipDecoder().decodeStream(stream, throwOnError: true);
      final allowed = RegExp(r'^[a-f0-9]{64}\.(blob|thumb)$');
      for (final entry in archive) {
        if (!entry.isFile ||
            entry.isSymbolicLink ||
            (entry.name != _database && !allowed.hasMatch(entry.name)) ||
            !names.add(entry.name)) {
          throw const FormatException('Contenuto della copia non valido');
        }
        total += entry.size;
        if (entry.size < 0 || total > _maximumSize) {
          throw const FormatException('Dimensione della copia non valida');
        }
        final output = OutputFileStream(p.join(data.stage, entry.name));
        try {
          entry.writeContent(output);
        } finally {
          await output.close();
        }
      }
    } finally {
      await stream.close();
      await zip.delete();
    }
    if (!names.remove(_database)) throw const FormatException('Database assente');
    final database = File(p.join(data.stage, _database));
    final blobs = BackupAttachmentFiles.references(database);
    if (blobs.any((id) => !names.contains('$id.blob')) ||
        names.any((name) => !blobs.contains(name.substring(0, 64)))) {
      throw const FormatException('Allegati incompleti nella copia');
    }
    for (final name in names) {
      await codec.verify(File(p.join(data.stage, name)), identity: name);
    }
    await BackupAttachmentFiles(Directory(data.pool), Directory(data.stage))
        .restore(database);
    return database;
  }
}
