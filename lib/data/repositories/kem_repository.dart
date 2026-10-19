import '../api/api_client.dart';
import '../models/kem_model.dart';

class KemRepository {
  KemRepository(this._api);

  final ApiClient _api;

  Future<KemKeypair> generateKeypair({String algorithm = 'ML-KEM-768'}) async {
    final data = await _api.post(
      '/kem/keypair/generate',
      data: {'algorithm': algorithm},
    );
    return KemKeypair.fromJson(data);
  }

  Future<KemEncapsulationResult> encapsulate({
    required String publicKey,
    String algorithm = 'ML-KEM-768',
  }) async {
    final data = await _api.post(
      '/kem/encapsulate',
      data: {'public_key': publicKey, 'algorithm': algorithm},
    );
    return KemEncapsulationResult.fromJson(data);
  }

  Future<KemDecapsulationResult> decapsulate({
    required String ciphertext,
    required String keypairId,
    String algorithm = 'ML-KEM-768',
  }) async {
    final data = await _api.post(
      '/kem/decapsulate',
      data: {
        'ciphertext': ciphertext,
        'keypair_id': keypairId,
        'algorithm': algorithm,
      },
    );
    return KemDecapsulationResult.fromJson(data);
  }

  Future<Map<String, KemAlgorithmInfo>> algorithms() async {
    final data = await _api.get('/kem/algorithms');
    final map = data['algorithms'] as Map<String, dynamic>? ??
        <String, dynamic>{};
    return map.map(
      (k, v) => MapEntry(k, KemAlgorithmInfo.fromJson(k, v as Map<String, dynamic>)),
    );
  }
}
