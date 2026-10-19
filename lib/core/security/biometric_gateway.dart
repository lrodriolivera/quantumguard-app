import 'package:local_auth/local_auth.dart';

/// Thin seam over `package:local_auth` so [BiometricAuthService] can be
/// unit-tested with a hand-written fake instead of the platform channel.
abstract interface class BiometricGateway {
  Future<bool> isDeviceSupported();
  Future<bool> canCheckBiometrics();
  Future<List<BiometricType>> getAvailableBiometrics();
  Future<bool> authenticate(String localizedReason);
}

class LocalAuthBiometricGateway implements BiometricGateway {
  LocalAuthBiometricGateway([LocalAuthentication? auth])
      : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  @override
  Future<bool> isDeviceSupported() => _auth.isDeviceSupported();

  @override
  Future<bool> canCheckBiometrics() => _auth.canCheckBiometrics;

  @override
  Future<List<BiometricType>> getAvailableBiometrics() =>
      _auth.getAvailableBiometrics();

  @override
  Future<bool> authenticate(String localizedReason) => _auth.authenticate(
        localizedReason: localizedReason,
        // Biometría propiamente dicha: sin recurrir al PIN/patrón del equipo.
        biometricOnly: true,
        // Algunos fabricantes (p. ej. MIUI/HyperOS en Xiaomi) pausan
        // brevemente la Activity mientras muestran su propio overlay de
        // huella. Sin esto, local_auth interpreta esa pausa como que la app
        // pasó a segundo plano y cancela el intento — lo que se percibe como
        // un bucle que pide la huella sin parar. Con esto, el plugin
        // reintenta solo al volver a primer plano en vez de fallar.
        persistAcrossBackgrounding: true,
      );
}
