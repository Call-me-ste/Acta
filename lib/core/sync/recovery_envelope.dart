import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

class RecoveryPasswordInvalid extends FormatException {
  const RecoveryPasswordInvalid()
      : super('Password o codice non corretto. Controlla e riprova.');
}

/// Avvolge (cifra) la chiave master a 256 bit di Acta con una password utente
/// o un codice di trasferimento monouso usando PBKDF2-HMAC-SHA256 + AES-256-GCM.
///
/// La chiave master dell'archivio non cambia mai: così allegati, archivi Drive
/// e copie `.planner` v1 esistenti restano 100% compatibili.
class RecoveryEnvelope {
  const RecoveryEnvelope._();

  static const int defaultIterations = 210000;
  static const int _saltBytes = 32;
  static const String driveContext = 'planner/recovery-envelope/v1/drive';
  static const String portableContext = 'planner/recovery-envelope/v1/portable';

  /// Genera un codice monouso leggibile da 9 cifre (`XXX-XXX-XXX`) per il
  /// trasferimento da telefono a telefono.
  static String generateTransferCode() {
    final random = Random.secure();
    String group() => List.generate(3, (_) => random.nextInt(10)).join();
    return '${group()}-${group()}-${group()}';
  }

  /// Normalizza gli spazi esterni; per i codici numerici con trattini (`123-456-789`)
  /// ignora spazi e trattini così l'utente può digitarlo con o senza separatori.
  static String normalizeSecret(String secret) {
    final trimmed = secret.trim();
    if (RegExp(r'^[\d\s-]+$').hasMatch(trimmed)) {
      return trimmed.replaceAll(RegExp(r'[\s-]+'), '');
    }
    return trimmed;
  }

  static Future<List<int>> wrap(
    SecretKey archiveKey,
    String secret, {
    required String context,
    int iterations = defaultIterations,
  }) async {
    final normalized = normalizeSecret(secret);
    if (normalized.length < 6) {
      throw const FormatException(
          'Inserisci almeno 6 caratteri per proteggere la copia.');
    }
    final keyBytes = await archiveKey.extractBytes();
    if (keyBytes.length != 32) {
      throw const FormatException('Chiave archivio non valida.');
    }
    final random = Random.secure();
    final salt = Uint8List.fromList(
      List<int>.generate(_saltBytes, (_) => random.nextInt(256)),
    );
    return Isolate.run(() => _wrapSync(
          keyBytes: keyBytes,
          secret: normalized,
          salt: salt,
          context: context,
          iterations: iterations,
        ));
  }

  static Future<SecretKey> unwrap(
    List<int> envelopeBytes,
    String secret, {
    required String context,
  }) async {
    final normalized = normalizeSecret(secret);
    if (normalized.isEmpty) throw const RecoveryPasswordInvalid();
    final unwrapped = await Isolate.run(() => _unwrapSync(
          envelopeBytes: envelopeBytes,
          secret: normalized,
          context: context,
        ));
    return SecretKey(unwrapped);
  }

  static Future<List<int>> _wrapSync({
    required List<int> keyBytes,
    required String secret,
    required Uint8List salt,
    required String context,
    required int iterations,
  }) async {
    final kdf = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: iterations,
      bits: 256,
    );
    final wrappingKey = await kdf.deriveKey(
      secretKey: SecretKey(utf8.encode(secret)),
      nonce: salt,
    );
    final cipher = AesGcm.with256bits();
    final box = await cipher.encrypt(
      keyBytes,
      secretKey: wrappingKey,
      aad: utf8.encode(context),
    );
    final payload = <String, Object>{
      'v': 1,
      'kdf': 'pbkdf2-sha256',
      'iter': iterations,
      'salt': base64Url.encode(salt),
      'box': base64Url.encode(box.concatenation()),
    };
    return utf8.encode(jsonEncode(payload));
  }

  static Future<List<int>> _unwrapSync({
    required List<int> envelopeBytes,
    required String secret,
    required String context,
  }) async {
    final Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(envelopeBytes));
    } catch (_) {
      throw const FormatException('Busta di recupero non valida.');
    }
    if (decoded is! Map) {
      throw const FormatException('Busta di recupero non valida.');
    }
    final version = decoded['v'];
    final kdfName = decoded['kdf'];
    final iterations = decoded['iter'];
    final saltStr = decoded['salt'];
    final boxStr = decoded['box'];
    if (version != 1 ||
        kdfName != 'pbkdf2-sha256' ||
        iterations is! int ||
        iterations < 10000 ||
        iterations > 2000000 ||
        saltStr is! String ||
        boxStr is! String) {
      throw const FormatException('Formato busta di recupero non supportato.');
    }
    final salt = base64Url.decode(saltStr);
    final boxBytes = base64Url.decode(boxStr);
    final kdf = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: iterations,
      bits: 256,
    );
    final wrappingKey = await kdf.deriveKey(
      secretKey: SecretKey(utf8.encode(secret)),
      nonce: salt,
    );
    final cipher = AesGcm.with256bits();
    try {
      final clear = await cipher.decrypt(
        SecretBox.fromConcatenation(
          boxBytes,
          nonceLength: cipher.nonceLength,
          macLength: 16,
        ),
        secretKey: wrappingKey,
        aad: utf8.encode(context),
      );
      if (clear.length != 32) {
        throw const FormatException('Chiave decifrata non valida.');
      }
      return clear;
    } on SecretBoxAuthenticationError {
      throw const RecoveryPasswordInvalid();
    }
  }
}
