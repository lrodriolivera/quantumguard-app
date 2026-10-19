// Integration test against the live QuantumGuard API.
// Run with:
//   flutter test test/integration/api_integration_test.dart \
//     --dart-define=TEST_ACCOUNT_EMAIL=... --dart-define=TEST_ACCOUNT_PASSWORD=...
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quantumguard/config/app_config.dart';
import 'package:quantumguard/core/utils/zip_bundle.dart';
import 'package:quantumguard/data/models/document_model.dart';
import 'package:quantumguard/data/models/kem_model.dart';
import 'package:quantumguard/data/models/signature_model.dart';

// No default: an empty credential would otherwise sign in as no one and
// silently skip every assertion that depends on `accessToken`/`documentId`.
const _email = String.fromEnvironment('TEST_ACCOUNT_EMAIL');
const _password = String.fromEnvironment('TEST_ACCOUNT_PASSWORD');

void main() {
  late Dio dio;
  late String accessToken;
  late String documentId;
  late QgSignature signature;
  late SignedBundle bundle;
  late String fileName;
  late Uint8List fileContent;

  setUpAll(() async {
    if (_email.isEmpty || _password.isEmpty) {
      throw StateError(
        'Faltan TEST_ACCOUNT_EMAIL/TEST_ACCOUNT_PASSWORD. Pasa ambos con '
        '--dart-define al correr este test; no hay credenciales por defecto.',
      );
    }
    fileName = 'it_test_${DateTime.now().millisecondsSinceEpoch}.txt';
    fileContent = Uint8List.fromList(utf8.encode(
      'Documento de prueba de integración QuantumGuard.\n'
      'Firma post-cuántica NIST. Integridad garantizada.',
    ));

    dio = Dio(BaseOptions(
      baseUrl: AppConfig.apiBaseUrl,
      connectTimeout: const Duration(seconds: 20),
      receiveTimeout: const Duration(seconds: 120),
    ));

    final login = await dio.post<dynamic>(
      '/auth/login',
      data: {'email': _email, 'password': _password},
    );
    final map = login.data as Map<String, dynamic>;
    accessToken = map['accessToken'] as String;
    dio.options.headers['Authorization'] = 'Bearer $accessToken';
  });

  test('login devuelve tokens y usuario', () {
    expect(accessToken, isNotEmpty);
  });

  test('GET /auth/me devuelve el usuario', () async {
    final res = await dio.get<dynamic>('/auth/me');
    final data = res.data as Map<String, dynamic>;
    final user = data['user'] as Map<String, dynamic>? ?? data;
    expect(user['email'], _email);
  });

  test('GET /documents/stats devuelve estadísticas', () async {
    final res = await dio.get<dynamic>('/documents/stats');
    final data = res.data as Map<String, dynamic>;
    final stats = data['stats'] as Map<String, dynamic>? ?? data;
    expect(stats['total'], isA<num>());
    expect(stats['byStatus'], isA<Map<String, dynamic>>());
    final parsed = DocumentStats.fromJson(data);
    expect(parsed.total, greaterThanOrEqualTo(0));
  });

  test('GET /documents lista con paginación', () async {
    final res = await dio.get<dynamic>(
      '/documents',
      queryParameters: {'page': 1, 'limit': 5},
    );
    final data = res.data as Map<String, dynamic>;
    expect(data['documents'], isA<List<dynamic>>());
    final pagination = data['pagination'] as Map<String, dynamic>;
    final p = Pagination.fromJson(pagination);
    expect(p.page, 1);
    expect(p.limit, 5);
    expect(p.total, greaterThanOrEqualTo(0));
  });

  test('upload + sign (ML-DSA-44)', () async {
    final upload = await dio.post<dynamic>(
      '/documents/upload',
      data: FormData.fromMap({
        'file': MultipartFile.fromBytes(fileContent, filename: fileName),
      }),
    );
    final uploadData = upload.data as Map<String, dynamic>;
    final doc = QgDocument.fromJson(
        uploadData['document'] as Map<String, dynamic>);
    expect(doc.id, isNotEmpty);
    expect(doc.filename, fileName);
    documentId = doc.id;

    final sign = await dio.post<dynamic>(
      '/documents/$documentId/sign',
      data: FormData.fromMap({
        'file': MultipartFile.fromBytes(fileContent, filename: fileName),
        'algorithm': 'ML-DSA-44',
      }),
    );
    final signData = sign.data as Map<String, dynamic>;
    final signedDoc = QgDocument.fromJson(
        signData['document'] as Map<String, dynamic>);
    expect(signedDoc.isSigned, isTrue);
    expect(signedDoc.status, 'signed');
    signature = QgSignature.fromJson(
        signData['signature'] as Map<String, dynamic>);
    expect(signature.algorithm, 'ML-DSA-44');
    expect(signature.signatureData, isNotEmpty);
    expect(signature.publicKey, isNotEmpty);
  });

  test('GET /documents/:id devuelve el detalle con firma', () async {
    final res = await dio.get<dynamic>('/documents/$documentId');
    final data = res.data as Map<String, dynamic>;
    final doc = QgDocument.fromJson(
        data['document'] as Map<String, dynamic>);
    expect(doc.isSigned, isTrue);
    final sigs = data['signatures'] as List<dynamic>? ?? const [];
    expect(sigs, isNotEmpty);
  });

  test('GET /documents/:id/download devuelve bundle ZIP', () async {
    final res = await dio.get<List<int>>(
      '/documents/$documentId/download',
      options: Options(responseType: ResponseType.bytes),
    );
    final bytes = Uint8List.fromList(res.data ?? const <int>[]);
    expect(bytes.length, greaterThan(256));
    expect(String.fromCharCodes(bytes.take(2)), 'PK');
    bundle = SignedBundle.fromZipBytes(bytes);
    expect(bundle.originalFileName, fileName);
    expect(bundle.originalBytes, fileContent);
    expect(bundle.certificate['document'], isA<Map<String, dynamic>>());
    expect(bundle.signerCertificatePem, contains('BEGIN CERTIFICATE'));
    expect(bundle.caCertificatePem, contains('BEGIN CERTIFICATE'));
  });

  test('POST /documents/verify valida la firma (camelCase publicKey)',
      () async {
    final inputs = SignedBundle.verificationInputs(bundle.certificate);
    final res = await dio.post<dynamic>(
      '/documents/verify',
      data: FormData.fromMap({
        'file':
            MultipartFile.fromBytes(bundle.originalBytes, filename: fileName),
        'signature': inputs.signature,
        'publicKey': inputs.publicKey,
        'algorithm': inputs.algorithm,
      }),
    );
    final data = res.data as Map<String, dynamic>;
    final result = VerificationResult.fromJson(data);
    expect(result.valid, isTrue,
        reason: 'La firma recién emitida debe ser válida: $data');
    expect(result.quantumSafe, isTrue);
    expect(result.algorithm, 'ML-DSA-44');
  });

  test('POST /documents/verify detecta documento alterado', () async {
    final inputs = SignedBundle.verificationInputs(bundle.certificate);
    final tampered = List<int>.from(bundle.originalBytes);
    tampered[tampered.length - 1] ^= 0xFF;
    Object? failure;
    VerificationResult? result;
    try {
      final res = await dio.post<dynamic>(
        '/documents/verify',
        data: FormData.fromMap({
          'file': MultipartFile.fromBytes(tampered, filename: fileName),
          'signature': inputs.signature,
          'publicKey': inputs.publicKey,
          'algorithm': inputs.algorithm,
        }),
      );
      result = VerificationResult.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      failure = e;
    }
    if (result != null) {
      expect(result.valid, isFalse,
          reason: 'El documento alterado debe fallar la verificación');
    } else {
      expect(failure, isNotNull,
          reason: 'Debe fallar o devolver valid=false');
    }
  });

  test('KEM: keypair → encapsulate → decapsulate (ML-KEM-768)', () async {
    final kpRes = await dio.post<dynamic>(
      '/kem/keypair/generate',
      data: {'algorithm': 'ML-KEM-768'},
    );
    final kp = KemKeypair.fromJson(kpRes.data as Map<String, dynamic>);
    expect(kp.publicKey, isNotEmpty);
    expect(kp.keypairId, isNotEmpty);
    expect(kp.algorithm, 'ML-KEM-768');

    final encRes = await dio.post<dynamic>(
      '/kem/encapsulate',
      data: {'public_key': kp.publicKey, 'algorithm': 'ML-KEM-768'},
    );
    final enc =
        KemEncapsulationResult.fromJson(encRes.data as Map<String, dynamic>);
    expect(enc.ciphertext, isNotEmpty);
    expect(enc.sharedSecret, isNotEmpty);

    final decRes = await dio.post<dynamic>(
      '/kem/decapsulate',
      data: {
        'ciphertext': enc.ciphertext,
        'keypair_id': kp.keypairId,
        'algorithm': 'ML-KEM-768',
      },
    );
    final dec = KemDecapsulationResult.fromJson(
        decRes.data as Map<String, dynamic>);
    expect(dec.sharedSecret, isNotEmpty);
    expect(dec.sharedSecret, enc.sharedSecret,
        reason: 'Los shared secrets emisor/receptor deben coincidir');
  });

  test('KEM: algoritmos publicados incluyen ML-KEM', () async {
    final res = await dio.get<dynamic>('/kem/algorithms');
    final data = res.data as Map<String, dynamic>;
    final algos = data['algorithms'] as Map<String, dynamic>? ?? {};
    expect(algos.keys, contains('ML-KEM-768'));
  });

  test('cleanup: DELETE /documents/:id', () async {
    final res = await dio.delete<dynamic>('/documents/$documentId');
    expect(res.statusCode, anyOf(200, 204));
  });
}
