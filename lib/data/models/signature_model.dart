import '../../core/utils/parsing.dart';

class QgSignature {
  QgSignature({
    required this.id,
    this.documentId,
    required this.algorithm,
    this.algorithmDisplay,
    this.publicKey,
    this.signatureData,
    this.documentHash,
    this.timestamp,
    this.validUntil,
    this.isValid = true,
    this.quantumSafe = true,
    this.signatureSize,
    this.signatureSizeFormatted,
    this.createdAt,
  });

  final String id;
  final String? documentId;
  final String algorithm;
  final String? algorithmDisplay;
  final String? publicKey;
  final String? signatureData;
  final String? documentHash;
  final DateTime? timestamp;
  final DateTime? validUntil;
  final bool isValid;
  final bool quantumSafe;
  final int? signatureSize;
  final String? signatureSizeFormatted;
  final DateTime? createdAt;

  String get displayAlgorithm =>
      algorithmDisplay ?? algorithm.replaceAll('-', ' ');

  bool get isSlhDsa => algorithm.startsWith('SLH-DSA');
  String get nistStandard =>
      isSlhDsa ? 'NIST FIPS 205 (SLH-DSA)' : 'NIST FIPS 204 (ML-DSA)';

  factory QgSignature.fromJson(Map<String, dynamic> json) {
    DateTime? parseDate(String? v) =>
        (v == null || v.isEmpty) ? null : DateTime.tryParse(v);
    return QgSignature(
      id: json['id'] as String? ?? '',
      documentId: json['document_id'] as String?,
      algorithm: json['algorithm'] as String? ?? '',
      algorithmDisplay: json['algorithm_display'] as String?,
      publicKey: json['public_key'] as String?,
      signatureData: json['signature_data'] as String?,
      documentHash: json['document_hash'] as String?,
      timestamp: parseDate(json['timestamp'] as String?),
      validUntil: parseDate(json['valid_until'] as String?),
      isValid: json['is_valid'] as bool? ?? true,
      quantumSafe: json['quantum_safe'] as bool? ?? true,
      signatureSize: intFromJson(json['signature_size']),
      signatureSizeFormatted: json['signature_size_formatted'] as String?,
      createdAt: parseDate(json['created_at'] as String?),
    );
  }
}

class VerificationSigner {
  const VerificationSigner({
    this.name,
    this.email,
    this.country,
    this.algorithm,
    this.postQuantum = true,
  });

  final String? name;
  final String? email;
  final String? country;
  final String? algorithm;
  final bool postQuantum;

  factory VerificationSigner.fromJson(Map<String, dynamic> json) =>
      VerificationSigner(
        name: json['name'] as String?,
        email: json['email'] as String?,
        country: json['country'] as String?,
        algorithm: json['algorithm'] as String?,
        postQuantum: json['post_quantum'] as bool? ?? true,
      );
}

class VerificationResult {
  VerificationResult({
    required this.valid,
    this.quantumSafe = true,
    this.documentHash,
    this.algorithm,
    this.verificationTimestamp,
    this.details = const {},
    this.reason,
    this.method,
    this.hybrid = false,
    this.revoked = false,
    this.signedAt,
    this.timeStamped = false,
    this.signer,
    this.signers = const [],
  });

  final bool valid;
  final bool quantumSafe;
  final String? documentHash;
  final String? algorithm;
  final DateTime? verificationTimestamp;
  final Map<String, dynamic> details;
  final String? reason;
  final String? method;
  final bool hybrid;
  final bool revoked;
  final DateTime? signedAt;
  final bool timeStamped;
  final VerificationSigner? signer;
  final List<VerificationSigner> signers;

  String? get algorithmFamily => details['algorithm_family'] as String?;
  String? get nistStandard => details['nist_standard'] as String?;
  String? get securityLevel => details['security_level'] as String?;
  String? get algorithmType => details['algorithm_type'] as String?;
  String? get estimatedSecurityUntil =>
      details['estimated_security_until'] as String?;

  static DateTime? _date(Object? raw) {
    if (raw is String) return DateTime.tryParse(raw);
    if (raw is num) return DateTime.fromMillisecondsSinceEpoch(raw.toInt());
    return null;
  }

  factory VerificationResult.fromJson(Map<String, dynamic> json) {
    final stamp = json['time_stamp'];
    final signer = json['signer'];
    final signers = json['signers'];
    return VerificationResult(
      valid: json['valid'] as bool? ?? false,
      quantumSafe: json['quantum_safe'] as bool? ?? true,
      documentHash: json['document_hash'] as String?,
      algorithm: json['algorithm'] as String?,
      verificationTimestamp: _date(json['verification_timestamp']),
      details: json['details'] is Map<String, dynamic>
          ? json['details'] as Map<String, dynamic>
          : const {},
      reason: json['reason'] as String?,
      method: json['verification_method'] as String?,
      hybrid: json['hybrid'] as bool? ?? false,
      revoked: json['revoked'] as bool? ?? false,
      signedAt: _date(json['signed_at']),
      timeStamped: stamp is Map<String, dynamic> && stamp['valid'] == true,
      signer: signer is Map<String, dynamic>
          ? VerificationSigner.fromJson(signer)
          : null,
      signers: signers is List
          ? signers
              .whereType<Map<String, dynamic>>()
              .map(VerificationSigner.fromJson)
              .toList()
          : const [],
    );
  }
}
