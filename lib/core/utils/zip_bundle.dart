import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

/// A signed document bundle as produced by GET /documents/:id/download
/// (ZIP with `original_<file>`, `<file>`, `<base>_quantum_certificate.json`,
/// and optional PKI artifacts).
class SignedBundle {
  SignedBundle({
    required this.originalFileName,
    required this.originalBytes,
    required this.certificate,
    this.sealedFileName,
    this.sealedBytes,
    this.signerCertificatePem,
    this.caCertificatePem,
    this.cmsSignatureB64,
  });

  final String originalFileName;
  final Uint8List originalBytes;
  final Map<String, dynamic> certificate;
  final String? sealedFileName;
  final Uint8List? sealedBytes;
  final String? signerCertificatePem;
  final String? caCertificatePem;
  final String? cmsSignatureB64;

  String get baseName {
    final name = certificate['document']?['filename'] as String? ?? '';
    return name.replaceFirst(RegExp(r'\.[^.]+$'), '');
  }

  factory SignedBundle.fromZipBytes(List<int> zipBytes) {
    final archive = ZipDecoder().decodeBytes(zipBytes);
    String? originalFileName;
    Uint8List? originalBytes;
    String? certJson;
    String? sealedFileName;
    Uint8List? sealedBytes;
    String? signerPem;
    String? caPem;

    for (final file in archive) {
      final name = file.name;
      final content = file.content;
      if (name.endsWith('_quantum_certificate.json')) {
        certJson = utf8.decode(content, allowMalformed: true);
      } else if (name.startsWith('original_')) {
        originalFileName = name;
        originalBytes = Uint8List.fromList(content);
      } else if (name == 'signer_certificate.pem') {
        signerPem = utf8.decode(content, allowMalformed: true);
      } else if (name == 'ca_certificate.pem') {
        caPem = utf8.decode(content, allowMalformed: true);
      } else if (originalFileName != null &&
          sealedFileName == null &&
          name != originalFileName) {
        // The sealed/original PDF copy inside the bundle
        sealedFileName = name;
        sealedBytes = Uint8List.fromList(content);
      }
    }

    if (originalFileName == null ||
        originalBytes == null ||
        certJson == null) {
      throw const FormatException(
        'El ZIP no contiene un bundle firmado válido de QuantumGuard',
      );
    }
    final cert = json.decode(certJson) as Map<String, dynamic>;
    return SignedBundle(
      originalFileName: originalFileName
          .replaceFirst(RegExp(r'^original_'), ''),
      originalBytes: originalBytes,
      certificate: cert,
      sealedFileName: sealedFileName,
      sealedBytes: sealedBytes,
      signerCertificatePem: signerPem,
      caCertificatePem: caPem,
    );
  }

  static Map<String, dynamic> parseCertificateJson(String jsonContent) {
    final map = json.decode(jsonContent) as Map<String, dynamic>;
    if (map['signature'] == null || map['document'] == null) {
      throw const FormatException(
        'El certificado JSON no tiene la estructura esperada',
      );
    }
    return map;
  }

  /// Extracts verification inputs from a certificate map.
  static ({String signature, String publicKey, String algorithm})
      verificationInputs(Map<String, dynamic> certificate) {
    final sig = certificate['signature'] as Map<String, dynamic>?;
    if (sig == null) throw const FormatException('Certificado sin firma');
    final signature = sig['signature_data'] as String?;
    final publicKey = sig['public_key'] as String?;
    final algorithm = sig['algorithm'] as String?;
    if (signature == null ||
        publicKey == null ||
        publicKey.isEmpty ||
        signature.isEmpty) {
      throw const FormatException(
        'El certificado no incluye signature_data o public_key',
      );
    }
    return (
      signature: signature,
      publicKey: publicKey,
      algorithm: algorithm ?? 'ML-DSA-44',
    );
  }
}
