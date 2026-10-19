import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../api/api_client.dart';
import '../models/document_model.dart';
import '../models/signature_model.dart';

class DocumentRepository {
  DocumentRepository(this._api);

  final ApiClient _api;

  Future<QgDocument> upload({
    required String fileName,
    required Uint8List bytes,
  }) async {
    final data = await _api.post(
      '/documents/upload',
      data: FormData.fromMap({
        'file': MultipartFile.fromBytes(bytes, filename: fileName),
      }),
      receiveTimeout: const Duration(minutes: 3),
    );
    return QgDocument.fromJson(
        data['document'] as Map<String, dynamic>);
  }

  /// The server signs the bytes stored at upload time, so the file is not re-sent.
  Future<({QgDocument document, QgSignature signature})> sign({
    required String documentId,
    required String algorithm,
    String country = 'CL',
    bool hybrid = true,
  }) async {
    final data = await _api.post(
      '/documents/$documentId/sign',
      data: FormData.fromMap({
        'algorithm': algorithm,
        'country': country,
        'hybrid': hybrid.toString(),
      }),
      receiveTimeout: const Duration(minutes: 3),
    );
    return (
      document:
          QgDocument.fromJson(data['document'] as Map<String, dynamic>),
      signature:
          QgSignature.fromJson(data['signature'] as Map<String, dynamic>),
    );
  }

  Future<({List<QgDocument> documents, Pagination pagination})> list({
    int page = 1,
    int limit = 10,
    String? status,
  }) async {
    final data = await _api.get(
      '/documents',
      queryParameters: {
        'page': page,
        'limit': limit,
        if (status != null && status != 'all') 'status': status,
      },
    );
    final docs = (data['documents'] as List<dynamic>? ?? const [])
        .map((d) => QgDocument.fromJson(d as Map<String, dynamic>))
        .toList();
    return (
      documents: docs,
      pagination:
          Pagination.fromJson(data['pagination'] as Map<String, dynamic>),
    );
  }

  Future<DocumentStats> stats() async {
    final data = await _api.get('/documents/stats');
    return DocumentStats.fromJson(data);
  }

  Future<({QgDocument document, List<QgSignature> signatures})>
      detail(String id) async {
    final data = await _api.get('/documents/$id');
    final sigs = (data['signatures'] as List<dynamic>? ?? const [])
        .map((s) => QgSignature.fromJson(s as Map<String, dynamic>))
        .toList();
    return (
      document:
          QgDocument.fromJson(data['document'] as Map<String, dynamic>),
      signatures: sigs,
    );
  }

  Future<Uint8List> download(String id) async {
    return _api.getBytes('/documents/$id/download');
  }

  Future<void> delete(String id) async {
    await _api.delete('/documents/$id');
  }

  Future<VerificationResult> verify({
    required String fileName,
    required Uint8List fileBytes,
    required String signature,
    required String publicKey,
    required String algorithm,
  }) async {
    final data = await _api.post(
      '/documents/verify',
      data: FormData.fromMap({
        'file': MultipartFile.fromBytes(fileBytes, filename: fileName),
        'signature': signature,
        'publicKey': publicKey,
        'algorithm': algorithm,
      }),
      receiveTimeout: const Duration(minutes: 2),
    );
    return VerificationResult.fromJson(data);
  }

  Future<VerificationResult> verifyPdf({
    required String fileName,
    required Uint8List fileBytes,
  }) async {
    final data = await _api.post(
      '/documents/verify-pdf',
      data: FormData.fromMap({
        'file': MultipartFile.fromBytes(fileBytes, filename: fileName),
      }),
      receiveTimeout: const Duration(minutes: 2),
    );
    return VerificationResult.fromJson(data);
  }
}
