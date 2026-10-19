import '../../core/utils/parsing.dart';

class KemKeypair {
  KemKeypair({
    required this.publicKey,
    required this.keypairId,
    required this.algorithm,
    this.publicKeySize = 0,
    this.secretKeySize = 0,
    this.createdAt,
    this.expiresAt,
    this.quantumSafe = true,
  });

  final String publicKey;

  /// The secret key stays on the server; decapsulation refers to it by id.
  final String keypairId;
  final DateTime? expiresAt;
  final String algorithm;
  final int publicKeySize;
  final int secretKeySize;
  final DateTime? createdAt;
  final bool quantumSafe;

  factory KemKeypair.fromJson(Map<String, dynamic> json) {
    return KemKeypair(
      publicKey: json['public_key'] as String? ?? '',
      keypairId: json['keypair_id'] as String? ?? '',
      expiresAt: json['expires_at'] == null
          ? null
          : DateTime.tryParse(json['expires_at'] as String),
      algorithm: json['algorithm'] as String? ?? '',
      publicKeySize: intFromJson(json['public_key_size']) ?? 0,
      secretKeySize: intFromJson(json['secret_key_size']) ?? 0,
      createdAt: json['created_at'] == null
          ? null
          : DateTime.tryParse(json['created_at'] as String),
      quantumSafe: json['quantum_safe'] as bool? ?? true,
    );
  }
}

class KemEncapsulationResult {
  KemEncapsulationResult({
    required this.ciphertext,
    required this.sharedSecret,
    required this.algorithm,
    this.ciphertextSize = 0,
    this.sharedSecretSize = 0,
    this.timestamp,
    this.quantumSafe = true,
  });

  final String ciphertext;
  final String sharedSecret;
  final String algorithm;
  final int ciphertextSize;
  final int sharedSecretSize;
  final DateTime? timestamp;
  final bool quantumSafe;

  factory KemEncapsulationResult.fromJson(Map<String, dynamic> json) {
    return KemEncapsulationResult(
      ciphertext: json['ciphertext'] as String? ?? '',
      sharedSecret: json['shared_secret'] as String? ?? '',
      algorithm: json['algorithm'] as String? ?? '',
      ciphertextSize: intFromJson(json['ciphertext_size']) ?? 0,
      sharedSecretSize: intFromJson(json['shared_secret_size']) ?? 0,
      timestamp: json['timestamp'] == null
          ? null
          : DateTime.tryParse(json['timestamp'] as String),
      quantumSafe: json['quantum_safe'] as bool? ?? true,
    );
  }
}

class KemDecapsulationResult {
  KemDecapsulationResult({
    required this.sharedSecret,
    required this.algorithm,
    this.sharedSecretSize = 0,
    this.timestamp,
    this.quantumSafe = true,
  });

  final String sharedSecret;
  final String algorithm;
  final int sharedSecretSize;
  final DateTime? timestamp;
  final bool quantumSafe;

  factory KemDecapsulationResult.fromJson(Map<String, dynamic> json) {
    return KemDecapsulationResult(
      sharedSecret: json['shared_secret'] as String? ?? '',
      algorithm: json['algorithm'] as String? ?? '',
      sharedSecretSize: intFromJson(json['shared_secret_size']) ?? 0,
      timestamp: json['timestamp'] == null
          ? null
          : DateTime.tryParse(json['timestamp'] as String),
      quantumSafe: json['quantum_safe'] as bool? ?? true,
    );
  }
}

class KemAlgorithmInfo {
  const KemAlgorithmInfo({
    required this.name,
    this.oqsName,
    this.family,
    this.standard,
    this.securityLevel,
    this.type,
    this.publicKeySizeBytes = 0,
    this.ciphertextSizeBytes = 0,
    this.sharedSecretSizeBytes = 0,
    this.description = '',
  });

  final String name;
  final String? oqsName;
  final String? family;
  final String? standard;
  final String? securityLevel;
  final String? type;
  final int publicKeySizeBytes;
  final int ciphertextSizeBytes;
  final int sharedSecretSizeBytes;
  final String description;

  factory KemAlgorithmInfo.fromJson(
      String name, Map<String, dynamic> json) {
    int i(String k) => intFromJson(json[k]) ?? 0;
    return KemAlgorithmInfo(
      name: name,
      oqsName: json['oqs_name'] as String?,
      family: json['family'] as String?,
      standard: json['standard'] as String?,
      securityLevel: json['security_level'] as String?,
      type: json['type'] as String?,
      publicKeySizeBytes: i('public_key_size_bytes'),
      ciphertextSizeBytes: i('ciphertext_size_bytes'),
      sharedSecretSizeBytes: i('shared_secret_size_bytes'),
    );
  }
}

/// Curated selection mirrored to the web KEM explorer.
class KemAlgorithmCatalog {
  const KemAlgorithmCatalog._();

  static const List<KemAlgorithmInfo> algorithms = [
    KemAlgorithmInfo(
      name: 'ML-KEM-512',
      oqsName: 'ML-KEM-512',
      family: 'ML-KEM (FIPS 203)',
      standard: 'NIST FIPS 203',
      securityLevel: 'NIST Level 1',
      type: 'KEM',
      publicKeySizeBytes: 800,
      ciphertextSizeBytes: 768,
      sharedSecretSizeBytes: 32,
      description: 'Rápido, menor seguridad',
    ),
    KemAlgorithmInfo(
      name: 'ML-KEM-768',
      oqsName: 'ML-KEM-768',
      family: 'ML-KEM (FIPS 203)',
      standard: 'NIST FIPS 203',
      securityLevel: 'NIST Level 3',
      type: 'KEM',
      publicKeySizeBytes: 1184,
      ciphertextSizeBytes: 1088,
      sharedSecretSizeBytes: 32,
      description: 'Recomendado para uso general',
    ),
    KemAlgorithmInfo(
      name: 'ML-KEM-1024',
      oqsName: 'ML-KEM-1024',
      family: 'ML-KEM (FIPS 203)',
      standard: 'NIST FIPS 203',
      securityLevel: 'NIST Level 5',
      type: 'KEM',
      publicKeySizeBytes: 1568,
      ciphertextSizeBytes: 1568,
      sharedSecretSizeBytes: 32,
      description: 'Máxima seguridad',
    ),
  ];

  static const String defaultAlgorithm = 'ML-KEM-768';
}
