import 'package:local_auth/local_auth.dart';

import 'biometric_gateway.dart';

/// Outcome of a biometric challenge, mapped from `local_auth`'s raw
/// [LocalAuthException] codes so callers never need to know them.
enum BiometricStatus {
  /// The user authenticated successfully with a fingerprint/face.
  success,

  /// The user dismissed the prompt, the system interrupted it, or a single
  /// failed match attempt was reported without side effects.
  cancelled,

  /// No biometric is enrolled, or the device has no biometric hardware.
  unavailable,

  /// Too many failed attempts; the OS is temporarily or permanently blocking
  /// biometric auth.
  lockedOut,

  /// Anything else (plugin/platform error).
  error,
}

/// Wraps device biometric authentication (fingerprint/face) used to gate
/// app unlock and sensitive actions like signing a document.
class BiometricAuthService {
  BiometricAuthService({BiometricGateway? gateway})
      : _gateway = gateway ?? LocalAuthBiometricGateway();

  final BiometricGateway _gateway;

  /// Whether this device can run a biometric challenge right now (hardware
  /// present and at least one fingerprint/face enrolled).
  Future<bool> isAvailable() async {
    try {
      if (!await _gateway.isDeviceSupported()) return false;
      if (!await _gateway.canCheckBiometrics()) return false;
      final enrolled = await _gateway.getAvailableBiometrics();
      return enrolled.isNotEmpty;
    } on LocalAuthException {
      return false;
    }
  }

  /// Shows the system biometric prompt with [reason] as the rationale text.
  Future<BiometricStatus> authenticate(String reason) async {
    try {
      final ok = await _gateway.authenticate(reason);
      return ok ? BiometricStatus.success : BiometricStatus.cancelled;
    } on LocalAuthException catch (e) {
      return switch (e.code) {
        LocalAuthExceptionCode.noBiometricHardware ||
        LocalAuthExceptionCode.noBiometricsEnrolled ||
        LocalAuthExceptionCode.noCredentialsSet ||
        LocalAuthExceptionCode.biometricHardwareTemporarilyUnavailable =>
          BiometricStatus.unavailable,
        LocalAuthExceptionCode.temporaryLockout ||
        LocalAuthExceptionCode.biometricLockout =>
          BiometricStatus.lockedOut,
        LocalAuthExceptionCode.userCanceled ||
        LocalAuthExceptionCode.systemCanceled ||
        LocalAuthExceptionCode.userRequestedFallback =>
          BiometricStatus.cancelled,
        _ => BiometricStatus.error,
      };
    }
  }
}
