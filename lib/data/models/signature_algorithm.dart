/// PQC signature algorithm metadata for the signing UI.
class SignatureAlgorithm {
  const SignatureAlgorithm({
    required this.id,
    required this.displayName,
    required this.group,
    required this.nistLevel,
    required this.description,
    required this.signatureSizeKb,
    this.standard = '',
  });

  final String id;
  final String displayName;
  final String group;
  final int nistLevel;
  final String description;
  final String signatureSizeKb;
  final String standard;
}

class SignatureAlgorithmCatalog {
  const SignatureAlgorithmCatalog._();

  static const List<SignatureAlgorithm> mlDsa = [
    SignatureAlgorithm(
      id: 'ML-DSA-44',
      displayName: 'ML-DSA-44',
      group: 'ML-DSA',
      nistLevel: 2,
      description: 'Recomendado para uso general',
      signatureSizeKb: '2.4 KB',
      standard: 'FIPS 204',
    ),
    SignatureAlgorithm(
      id: 'ML-DSA-65',
      displayName: 'ML-DSA-65',
      group: 'ML-DSA',
      nistLevel: 3,
      description: 'Para documentos sensibles',
      signatureSizeKb: '3.2 KB',
      standard: 'FIPS 204',
    ),
    SignatureAlgorithm(
      id: 'ML-DSA-87',
      displayName: 'ML-DSA-87',
      group: 'ML-DSA',
      nistLevel: 5,
      description: 'Máxima protección lattice',
      signatureSizeKb: '4.5 KB',
      standard: 'FIPS 204',
    ),
  ];

  static const List<SignatureAlgorithm> slhDsa = [
    SignatureAlgorithm(
      id: 'SLH-DSA-SHA2-128s',
      displayName: 'SLH-DSA-SHA2-128s',
      group: 'SLH-DSA',
      nistLevel: 1,
      description: 'Nivel 1 · hash-based',
      signatureSizeKb: '7.7 KB',
      standard: 'FIPS 205',
    ),
    SignatureAlgorithm(
      id: 'SLH-DSA-SHA2-192s',
      displayName: 'SLH-DSA-SHA2-192s',
      group: 'SLH-DSA',
      nistLevel: 3,
      description: 'Nivel 3 · hash-based',
      signatureSizeKb: '15.8 KB',
      standard: 'FIPS 205',
    ),
    SignatureAlgorithm(
      id: 'SLH-DSA-SHA2-256s',
      displayName: 'SLH-DSA-SHA2-256s',
      group: 'SLH-DSA',
      nistLevel: 5,
      description: 'Nivel 5 · hash-based',
      signatureSizeKb: '29.1 KB',
      standard: 'FIPS 205',
    ),
  ];

  static const String defaultAlgorithm = 'ML-DSA-44';

  static SignatureAlgorithm find(String id) =>
      [...mlDsa, ...slhDsa].firstWhere(
        (a) => a.id == id,
        orElse: () => mlDsa.first,
      );
}
