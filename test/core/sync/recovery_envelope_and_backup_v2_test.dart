import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:planner/core/database/database_service.dart';
import 'package:planner/core/sync/encrypted_sync_gateway.dart';
import 'package:planner/core/sync/recovery_envelope.dart';
import 'package:planner/core/sync/sync_gateway.dart';
import 'package:planner/features/backup/portable_encrypted_backup.dart';

class _MemoryGateway implements SyncGateway {
  final Map<String, List<int>> files = {};

  @override
  Future<List<int>?> read(String path) async => files[path];

  @override
  Future<void> write(String path, List<int> bytes) async {
    files[path] = List<int>.from(bytes);
  }

  @override
  Future<List<String>> list(String prefix) async =>
      files.keys.where((k) => k.startsWith(prefix)).toList();

  @override
  Future<void> delete(String path) async => files.remove(path);
}

void main() {
  group('RecoveryEnvelope', () {
    test('wrap/unwrap con password e codice a 9 cifre con o senza trattini',
        () async {
      final master = await AesGcm.with256bits().newSecretKey();
      final masterBytes = await master.extractBytes();

      final sealed = await RecoveryEnvelope.wrap(
        master,
        'MiaPasswordSicura2026!',
        context: RecoveryEnvelope.driveContext,
        iterations: 10000,
      );
      final opened = await RecoveryEnvelope.unwrap(
        sealed,
        'MiaPasswordSicura2026!',
        context: RecoveryEnvelope.driveContext,
      );
      expect(await opened.extractBytes(), masterBytes);

      final code = RecoveryEnvelope.generateTransferCode();
      expect(RegExp(r'^\d{3}-\d{3}-\d{3}$').hasMatch(code), isTrue);
      final transferSealed = await RecoveryEnvelope.wrap(
        master,
        code,
        context: RecoveryEnvelope.portableContext,
        iterations: 10000,
      );
      final fromNoDashes = await RecoveryEnvelope.unwrap(
        transferSealed,
        code.replaceAll('-', ' '),
        context: RecoveryEnvelope.portableContext,
      );
      expect(await fromNoDashes.extractBytes(), masterBytes);
    });

    test('rifiuta password errata e contesto diverso', () async {
      final master = await AesGcm.with256bits().newSecretKey();
      final sealed = await RecoveryEnvelope.wrap(
        master,
        'PasswordGiusta123',
        context: RecoveryEnvelope.driveContext,
        iterations: 10000,
      );
      await expectLater(
        RecoveryEnvelope.unwrap(
          sealed,
          'PasswordSbagliata',
          context: RecoveryEnvelope.driveContext,
        ),
        throwsA(isA<RecoveryPasswordInvalid>()),
      );
      await expectLater(
        RecoveryEnvelope.unwrap(
          sealed,
          'PasswordGiusta123',
          context: RecoveryEnvelope.portableContext,
        ),
        throwsA(isA<RecoveryPasswordInvalid>()),
      );
    });
  });

  group('PortableEncryptedBackup v1 + v2 backwards compatibility', () {
    late Directory root;
    late File dbFile;

    setUp(() async {
      root = Directory.systemTemp.createTempSync('acta-backup-v2-test-');
      dbFile = File(p.join(root.path, 'planner.db'));
      final db = DatabaseService();
      await db.init(dbPath: dbFile.path);
      db.insertEvent({
        'id': 'ev-1',
        'title': 'Controllo compatibilità',
        'start_time': 1700000000000,
        'end_time': 1700003600000,
      });
      db.close();
    });

    tearDown(() {
      if (root.existsSync()) root.deleteSync(recursive: true);
    });

    test('v1 (PLA\\x01) resta leggibile e riconoscibile senza busta password',
        () async {
      final key = await AesGcm.with256bits().newSecretKey();
      final pool = Directory(p.join(root.path, 'pool'))..createSync();
      final stageOut = Directory(p.join(root.path, 'out'))..createSync();
      final stageIn = Directory(p.join(root.path, 'in'))..createSync();
      const backup = PortableEncryptedBackup();

      final v1 = await backup.write(
        database: dbFile,
        blobPool: pool,
        staging: stageOut,
        key: key,
      );
      expect(await backup.hasPasswordEnvelope(v1), isFalse);
      await backup.verifyKey(v1, key);
      final restoredDb = await backup.read(
        sealed: v1,
        staging: stageIn,
        blobPool: pool,
        key: key,
      );
      expect(await restoredDb.exists(), isTrue);
      final check = DatabaseService();
      await check.init(dbPath: restoredDb.path);
      expect(check.getEvents().map((e) => e['title']),
          ['Controllo compatibilità']);
      check.close();
    });

    test('v2 (PLA\\x02) si sblocca con password o codice e anche con chiave',
        () async {
      final key = await AesGcm.with256bits().newSecretKey();
      final pool = Directory(p.join(root.path, 'pool'))..createSync();
      final stageOut = Directory(p.join(root.path, 'out'))..createSync();
      final stageIn = Directory(p.join(root.path, 'in'))..createSync();
      const backup = PortableEncryptedBackup();

      final v2 = await backup.writeWithPassword(
        database: dbFile,
        blobPool: pool,
        staging: stageOut,
        key: key,
        password: '482-915-037',
        filePrefix: 'Acta-Trasferimento',
        iterations: 10000,
      );
      expect(p.basename(v2.path), startsWith('Acta-Trasferimento-'));
      expect(await backup.hasPasswordEnvelope(v2), isTrue);

      await expectLater(
        backup.unlockWithPassword(v2, '000-000-000'),
        throwsA(isA<RecoveryPasswordInvalid>()),
      );

      final unlocked = await backup.unlockWithPassword(v2, '482915037');
      expect(await unlocked.extractBytes(), await key.extractBytes());
      await backup.verifyKey(v2, key);

      final restoredDb = await backup.read(
        sealed: v2,
        staging: stageIn,
        blobPool: pool,
        key: unlocked,
      );
      final check = DatabaseService();
      await check.init(dbPath: restoredDb.path);
      expect(check.getEvents().map((e) => e['title']),
          ['Controllo compatibilità']);
      check.close();
    });
  });

  group('EncryptedSyncGateway key-envelope', () {
    test('writeKeyEnvelope / unlockKeyEnvelope compatibile con archivio esistente',
        () async {
      final raw = _MemoryGateway();
      final master = await AesGcm.with256bits().newSecretKey();
      final enc = EncryptedSyncGateway(raw, master);
      await enc.requireCompatibleArchive('manifest.json');
      await enc.write('manifest.json', [123, 125]);

      expect(await EncryptedSyncGateway.alreadyInitialized(raw), isTrue);
      expect(await EncryptedSyncGateway.hasKeyEnvelope(raw), isFalse);

      await EncryptedSyncGateway.writeKeyEnvelope(
        raw,
        master,
        'BackupDrive2026!',
        iterations: 10000,
      );
      expect(await EncryptedSyncGateway.hasKeyEnvelope(raw), isTrue);

      final unlocked = await EncryptedSyncGateway.unlockKeyEnvelope(
        raw,
        'BackupDrive2026!',
      );
      expect(await unlocked.extractBytes(), await master.extractBytes());

      await expectLater(
        EncryptedSyncGateway.unlockKeyEnvelope(raw, 'Errata2026!'),
        throwsA(isA<RecoveryPasswordInvalid>()),
      );
    });
  });
}
