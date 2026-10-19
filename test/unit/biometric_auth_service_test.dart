import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth/local_auth.dart';
import 'package:quantumguard/core/security/biometric_auth_service.dart';
import 'package:quantumguard/core/security/biometric_gateway.dart';

/// Hand-written fake: no platform channel involved, just the seam the
/// service actually depends on.
class _FakeBiometricGateway implements BiometricGateway {
  bool deviceSupported = true;
  bool canCheck = true;
  List<BiometricType> enrolled = [BiometricType.fingerprint];
  bool authenticateResult = true;
  Object? authenticateError;
  String? lastReason;

  @override
  Future<bool> isDeviceSupported() async => deviceSupported;

  @override
  Future<bool> canCheckBiometrics() async => canCheck;

  @override
  Future<List<BiometricType>> getAvailableBiometrics() async => enrolled;

  @override
  Future<bool> authenticate(String localizedReason) async {
    lastReason = localizedReason;
    if (authenticateError != null) throw authenticateError!;
    return authenticateResult;
  }
}

void main() {
  late _FakeBiometricGateway gateway;
  late BiometricAuthService service;

  setUp(() {
    gateway = _FakeBiometricGateway();
    service = BiometricAuthService(gateway: gateway);
  });

  group('isAvailable', () {
    test('true when the device supports biometrics and one is enrolled',
        () async {
      expect(await service.isAvailable(), isTrue);
    });

    test('false when the device has no biometric hardware', () async {
      gateway.deviceSupported = false;
      expect(await service.isAvailable(), isFalse);
    });

    test('false when canCheckBiometrics is false', () async {
      gateway.canCheck = false;
      expect(await service.isAvailable(), isFalse);
    });

    test('false when no biometric is enrolled', () async {
      gateway.enrolled = [];
      expect(await service.isAvailable(), isFalse);
    });

    test('false when the gateway throws', () async {
      final throwingService =
          BiometricAuthService(gateway: _ThrowingSupportGateway());
      expect(await throwingService.isAvailable(), isFalse);
    });
  });

  group('authenticate', () {
    test('passes the reason through to the gateway', () async {
      await service.authenticate('Confirma tu identidad');
      expect(gateway.lastReason, 'Confirma tu identidad');
    });

    test('success when the gateway returns true', () async {
      gateway.authenticateResult = true;
      expect(await service.authenticate('x'), BiometricStatus.success);
    });

    test('cancelled when the gateway returns false without throwing',
        () async {
      gateway.authenticateResult = false;
      expect(await service.authenticate('x'), BiometricStatus.cancelled);
    });

    for (final code in [
      LocalAuthExceptionCode.userCanceled,
      LocalAuthExceptionCode.systemCanceled,
      LocalAuthExceptionCode.userRequestedFallback,
    ]) {
      test('cancelled when the gateway throws ${code.name}', () async {
        gateway.authenticateError = LocalAuthException(code: code);
        expect(await service.authenticate('x'), BiometricStatus.cancelled);
      });
    }

    for (final code in [
      LocalAuthExceptionCode.noBiometricHardware,
      LocalAuthExceptionCode.noBiometricsEnrolled,
      LocalAuthExceptionCode.noCredentialsSet,
      LocalAuthExceptionCode.biometricHardwareTemporarilyUnavailable,
    ]) {
      test('unavailable when the gateway throws ${code.name}', () async {
        gateway.authenticateError = LocalAuthException(code: code);
        expect(await service.authenticate('x'), BiometricStatus.unavailable);
      });
    }

    for (final code in [
      LocalAuthExceptionCode.temporaryLockout,
      LocalAuthExceptionCode.biometricLockout,
    ]) {
      test('lockedOut when the gateway throws ${code.name}', () async {
        gateway.authenticateError = LocalAuthException(code: code);
        expect(await service.authenticate('x'), BiometricStatus.lockedOut);
      });
    }

    test('error for anything else the gateway throws', () async {
      gateway.authenticateError =
          const LocalAuthException(code: LocalAuthExceptionCode.deviceError);
      expect(await service.authenticate('x'), BiometricStatus.error);
    });

    test('error when the gateway throws a non-LocalAuthException', () async {
      gateway.authenticateError = StateError('unexpected');
      await expectLater(
        () => service.authenticate('x'),
        throwsA(isA<StateError>()),
      );
    });
  });
}

class _ThrowingSupportGateway implements BiometricGateway {
  @override
  Future<bool> isDeviceSupported() => throw const LocalAuthException(
        code: LocalAuthExceptionCode.deviceError,
      );

  @override
  Future<bool> canCheckBiometrics() async => true;

  @override
  Future<List<BiometricType>> getAvailableBiometrics() async => [];

  @override
  Future<bool> authenticate(String localizedReason) async => false;
}
