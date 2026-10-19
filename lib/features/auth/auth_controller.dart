import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/api/api_client.dart';
import '../../data/models/user_model.dart';
import '../../data/providers/providers.dart';
import '../../data/repositories/auth_repository.dart';

class AuthState {
  const AuthState({
    this.user,
    this.isLoading = false,
    this.biometricUnlockEnabled = false,
  });

  final QgUser? user;
  final bool isLoading;

  /// Whether resuming this device's saved session requires a fingerprint/face
  /// challenge. Loaded from secure storage in [AuthController.init].
  final bool biometricUnlockEnabled;

  bool get isAuthenticated => user != null;

  AuthState copyWith({
    QgUser? user,
    bool? clearUser,
    bool? isLoading,
    bool? biometricUnlockEnabled,
  }) =>
      AuthState(
        user: clearUser == true ? null : (user ?? this.user),
        isLoading: isLoading ?? this.isLoading,
        biometricUnlockEnabled:
            biometricUnlockEnabled ?? this.biometricUnlockEnabled,
      );
}

class AuthController extends Notifier<AuthState> {
  AuthRepository get _repo => ref.read(authRepositoryProvider);
  ApiClient get _api => ref.read(apiClientProvider);

  @override
  AuthState build() {
    _api.onSessionExpired = _onSessionExpired;
    return const AuthState(isLoading: true);
  }

  void _onSessionExpired() {
    state = const AuthState();
  }

  /// Restores the session from secure storage on app start. The biometric
  /// preference is device-level (not cleared on logout), so it is loaded
  /// unconditionally — even when there is no session to restore.
  Future<void> init() async {
    final biometricEnabled = await _api.tokens.isBiometricUnlockEnabled();
    final hasTokens = await _api.hasStoredSession();
    if (!hasTokens) {
      state = AuthState(biometricUnlockEnabled: biometricEnabled);
      return;
    }
    try {
      final user = await _repo.me();
      state = AuthState(user: user, biometricUnlockEnabled: biometricEnabled);
    } catch (_) {
      await _api.clearSession();
      state = AuthState(biometricUnlockEnabled: biometricEnabled);
    }
  }

  /// Turns the device's fingerprint/face gate on or off for this session.
  /// The caller must already have confirmed a successful biometric challenge
  /// before enabling it, so the preference can't be set without proving the
  /// device actually has a usable biometric.
  Future<void> setBiometricUnlockEnabled(bool enabled) async {
    await _api.tokens.setBiometricUnlockEnabled(enabled);
    state = state.copyWith(biometricUnlockEnabled: enabled);
  }

  Future<void> login({required String email, required String password}) async {
    state = state.copyWith(isLoading: true);
    try {
      final result = await _repo.login(email: email, password: password);
      await _api.tokens.saveTokens(
        accessToken: result.accessToken,
        refreshToken: result.refreshToken,
      );
      state = AuthState(
        user: result.user,
        biometricUnlockEnabled: await _api.tokens.isBiometricUnlockEnabled(),
      );
    } on DioException catch (e) {
      state = state.copyWith(isLoading: false);
      throw ApiException(_api.describeError(e));
    } catch (e) {
      state = state.copyWith(isLoading: false);
      rethrow;
    }
  }

  Future<void> register({
    required String email,
    required String password,
    String firstName = '',
    String lastName = '',
  }) async {
    state = state.copyWith(isLoading: true);
    try {
      final result = await _repo.register(
        email: email,
        password: password,
        firstName: firstName,
        lastName: lastName,
      );
      await _api.tokens.saveTokens(
        accessToken: result.accessToken,
        refreshToken: result.refreshToken,
      );
      state = AuthState(
        user: result.user,
        biometricUnlockEnabled: await _api.tokens.isBiometricUnlockEnabled(),
      );
    } on DioException catch (e) {
      state = state.copyWith(isLoading: false);
      throw ApiException(_api.describeError(e));
    } catch (e) {
      state = state.copyWith(isLoading: false);
      rethrow;
    }
  }

  Future<void> refreshUser() async {
    try {
      final user = await _repo.me();
      state = state.copyWith(user: user);
    } catch (_) {
      // keep current user; non-fatal
    }
  }

  Future<QgUser> updateProfile({String? firstName, String? lastName}) async {
    final user = await _repo.updateProfile(
      firstName: firstName,
      lastName: lastName,
    );
    state = state.copyWith(user: user);
    return user;
  }

  Future<void> changePassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    await _repo.changePassword(
      oldPassword: oldPassword,
      newPassword: newPassword,
    );
  }

  Future<void> logout() async {
    await _api.clearSession();
    state = const AuthState();
  }
}

final authProvider =
    NotifierProvider<AuthController, AuthState>(AuthController.new);
