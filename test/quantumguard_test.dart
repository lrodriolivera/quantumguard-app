import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:quantumguard/core/utils/formatters.dart';
import 'package:quantumguard/core/utils/zip_bundle.dart';
import 'package:quantumguard/data/models/signature_model.dart';
import 'package:quantumguard/data/api/api_client.dart';
import 'package:quantumguard/data/models/document_model.dart';
import 'package:quantumguard/data/models/kem_model.dart';
import 'package:quantumguard/data/models/signature_algorithm.dart';
import 'package:quantumguard/data/providers/providers.dart';
import 'package:quantumguard/data/repositories/document_repository.dart';
import 'package:quantumguard/features/documents/documents_controller.dart';

Uint8List _zipWith(Map<String, List<int>> entries) {
  final archive = Archive();
  entries.forEach((name, content) {
    archive.addFile(ArchiveFile(name, content.length, content));
  });
  return ZipEncoder().encodeBytes(archive);
}

void main() {
  test('VerificationResult parses hybrid, time-stamp, signer and revocation', () {
    final r = VerificationResult.fromJson({
      'valid': false,
      'reason': 'La firma fue revocada por su titular',
      'verification_method': 'registry',
      'hybrid': true,
      'revoked': true,
      'signed_at': '2026-10-19T17:50:20+00:00',
      'time_stamp': {'valid': true, 'gen_time': '2026-10-19T17:50:20+00:00'},
      'signer': {'name': 'Rene', 'email': 'rene@example.com', 'country': 'CO'},
      'signers': [
        {'algorithm': 'ML-DSA-65', 'post_quantum': true},
        {'algorithm': 'ECDSA-P256', 'post_quantum': false},
      ],
    });
    expect(r.valid, isFalse);
    expect(r.revoked, isTrue);
    expect(r.hybrid, isTrue);
    expect(r.timeStamped, isTrue);
    expect(r.signedAt, DateTime.parse('2026-10-19T17:50:20+00:00'));
    expect(r.signer?.country, 'CO');
    expect(r.signers.map((s) => s.postQuantum), [true, false]);
    expect(r.reason, contains('revocada'));
  });

  test('VerificationResult tolerates legacy responses', () {
    final r = VerificationResult.fromJson({'valid': true, 'algorithm': 'ML-DSA-44'});
    expect(r.valid, isTrue);
    expect(r.signers, isEmpty);
    expect(r.signer, isNull);
    expect(r.timeStamped, isFalse);
  });

  group('Formatters', () {
    test('bytes', () {
      expect(Formatters.bytes(null), '—');
      expect(Formatters.bytes(0), '—');
      expect(Formatters.bytes(512), '512 B');
      expect(Formatters.bytes(2048), '2.0 KB');
      expect(Formatters.bytes(5 * 1024 * 1024), '5.0 MB');
    });

    test('hash truncates with ellipsis', () {
      expect(Formatters.hash(null), '—');
      expect(Formatters.hash('abc'), 'abc');
      final h = 'a' * 64;
      expect(Formatters.hash(h, length: 16), '${'a' * 16}…');
    });

    test('shortBase64 strips whitespace and truncates', () {
      expect(Formatters.shortBase64(''), '—');
      expect(Formatters.shortBase64('ab cd', length: 8), 'abcd');
      expect(Formatters.shortBase64('x' * 40, length: 8), '${'x' * 8}…');
    });

    test('initials', () {
      expect(Formatters.initials('Luis Fernando'), 'LF');
      expect(Formatters.initials('luis'), 'L');
      expect(Formatters.initials('   '), '?');
      expect(Formatters.initials('Ana María García'), 'AG');
    });

    test('date es_ES formatea sin lanzar (locale inicializado)', () async {
      await initializeDateFormatting('es_ES');
      expect(Formatters.date(null), '—');
      expect(Formatters.date(DateTime(2026, 10, 15)), contains('2026'));
      expect(
        Formatters.dateTime(DateTime(2026, 10, 15, 10, 30)),
        contains('10:30'),
      );
    });

    test('main() inicializa el locale de intl (regresión pantallas en blanco)',
        () {
      final src = File('lib/main.dart').readAsStringSync();
      expect(src, contains('initializeDateFormatting'));
    });
  });

  group('SignedBundle', () {
    final certificate = {
      'quantum_signature_certificate': {
        'version': '1.0',
        'issuer': 'QuantumGuard',
        'standard': 'NIST FIPS 204',
      },
      'document': {
        'filename': 'contrato.pdf',
        'size_bytes': 11,
        'mime_type': 'application/pdf',
        'sha3_256_hash': 'f' * 64,
      },
      'signature': {
        'id': 'sig_1',
        'algorithm': 'ML-DSA-65',
        'quantum_safe': true,
        'document_hash': 'f' * 64,
        'public_key': 'pubkey-b64',
        'signature_data': 'signature-b64',
        'signed_at': '2026-10-14T12:00:00.000Z',
      },
      'verification': {'endpoint': '/documents/verify'},
    };
    final original = utf8.encode('%PDF-1.4 fake');
    final sealed = utf8.encode('%PDF-1.4 sealed');

    test('parses a well-formed signed bundle ZIP', () {
      final zip = _zipWith({
        'original_contrato.pdf': original,
        'contrato.pdf': sealed,
        'contrato_quantum_certificate.json':
            utf8.encode(json.encode(certificate)),
        'signer_certificate.pem': utf8.encode('-----BEGIN CERTIFICATE-----'),
        'ca_certificate.pem': utf8.encode('-----BEGIN CERTIFICATE-----'),
      });
      final bundle = SignedBundle.fromZipBytes(zip);
      expect(bundle.originalFileName, 'contrato.pdf');
      expect(bundle.originalBytes, original);
      expect(bundle.sealedFileName, 'contrato.pdf');
      expect(bundle.sealedBytes, sealed);
      expect(bundle.signerCertificatePem, '-----BEGIN CERTIFICATE-----');
      expect(bundle.certificate['document']['filename'], 'contrato.pdf');

      final inputs = SignedBundle.verificationInputs(bundle.certificate);
      expect(inputs.signature, 'signature-b64');
      expect(inputs.publicKey, 'pubkey-b64');
      expect(inputs.algorithm, 'ML-DSA-65');
    });

    test('rejects a ZIP without certificate or original', () {
      final zip = _zipWith({'random.txt': utf8.encode('hola')});
      expect(() => SignedBundle.fromZipBytes(zip), throwsFormatException);
    });

    test('parseCertificateJson validates structure', () {
      final map =
          SignedBundle.parseCertificateJson(json.encode(certificate));
      expect(map['signature'], isA<Map<String, dynamic>>());
      expect(
        () => SignedBundle.parseCertificateJson('{"foo": 1}'),
        throwsFormatException,
      );
    });

    test('verificationInputs falls back to default algorithm', () {
      final cert = {
        'signature': {
          'public_key': 'pk',
          'signature_data': 'sig',
        },
      };
      expect(SignedBundle.verificationInputs(cert).algorithm, 'ML-DSA-44');
    });
  });

  group('Algorithm catalogs', () {
    test('signature algorithms', () {
      expect(SignatureAlgorithmCatalog.defaultAlgorithm, 'ML-DSA-44');
      expect(SignatureAlgorithmCatalog.find('ML-DSA-65').nistLevel, 3);
      expect(SignatureAlgorithmCatalog.find('SLH-DSA-SHA2-256s').standard,
          'FIPS 205');
      expect(
          SignatureAlgorithmCatalog.find('inexistente').id, 'ML-DSA-44');
    });

    test('KEM algorithms', () {
      expect(KemAlgorithmCatalog.defaultAlgorithm, 'ML-KEM-768');
      expect(KemAlgorithmCatalog.algorithms, hasLength(3));
      final kem512 = KemAlgorithmCatalog.algorithms.first;
      expect(kem512.publicKeySizeBytes, 800);
      expect(kem512.sharedSecretSizeBytes, 32);
    });
  });

  group('DocumentsController', () {
    test('load() termina con isLoading=false y documentos cargados', () async {
      final container = ProviderContainer(overrides: [
        documentRepositoryProvider
            .overrideWith((ref) => _FakeDocumentRepository()),
      ]);
      addTearDown(container.dispose);

      await container.read(documentsProvider.notifier).load();

      final state = container.read(documentsProvider);
      expect(state.isLoading, isFalse,
          reason: 'El spinner no debe quedarse girando tras load()');
      expect(state.error, isNull);
      expect(state.documents, hasLength(1));
      expect(state.documents.first.filename, 'a.pdf');
      expect(state.stats, isNotNull);
    });

    test('load() con error termina con isLoading=false y error visible',
        () async {
      final container = ProviderContainer(overrides: [
        documentRepositoryProvider
            .overrideWith((ref) => _FakeDocumentRepository(fail: true)),
      ]);
      addTearDown(container.dispose);

      await container.read(documentsProvider.notifier).load();

      final state = container.read(documentsProvider);
      expect(state.isLoading, isFalse);
      expect(state.error, isNotNull);
      expect(state.documents, isEmpty);
    });
  });
}

class _FakeDocumentRepository extends DocumentRepository {
  _FakeDocumentRepository({this.fail = false}) : super(ApiClient(dio: Dio()));

  final bool fail;

  @override
  Future<({List<QgDocument> documents, Pagination pagination})> list({
    int page = 1,
    int limit = 10,
    String? status,
  }) async {
    if (fail) throw Exception('red caída');
    return (
      documents: [
        QgDocument(id: '1', filename: 'a.pdf', isSigned: true),
      ],
      pagination:
          const Pagination(total: 1, page: 1, limit: 10, totalPages: 1),
    );
  }

  @override
  Future<DocumentStats> stats() async => DocumentStats(total: 1, signed: 1);
}
