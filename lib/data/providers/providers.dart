import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/security/biometric_auth_service.dart';
import '../api/api_client.dart';
import '../repositories/auth_repository.dart';
import '../repositories/document_repository.dart';
import '../repositories/kem_repository.dart';

final apiClientProvider = Provider<ApiClient>((ref) {
  final client = ApiClient();
  ref.onDispose(client.clearSession);
  return client;
});

final biometricAuthProvider = Provider<BiometricAuthService>(
  (ref) => BiometricAuthService(),
);

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.watch(apiClientProvider)),
);

final documentRepositoryProvider = Provider<DocumentRepository>(
  (ref) => DocumentRepository(ref.watch(apiClientProvider)),
);

final kemRepositoryProvider = Provider<KemRepository>(
  (ref) => KemRepository(ref.watch(apiClientProvider)),
);
