import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/security/biometric_auth_service.dart';
import '../../core/theme/app_theme.dart';
import '../../data/providers/providers.dart';
import '../../widgets/quantum_logo.dart';
import '../auth/auth_controller.dart';

/// Wraps the whole app and locks it behind a fingerprint/face challenge
/// whenever there is a saved session and the user turned biometric unlock on
/// in Profile — on cold start, and every time the app returns from the
/// background. The challenge is never fired automatically; the lock screen
/// always waits for the user to tap "Desbloquear" first. Does nothing when
/// there is no session or the preference is off, so it never gets in the way
/// of the login screen.
class AppLockGate extends ConsumerStatefulWidget {
  const AppLockGate({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends ConsumerState<AppLockGate>
    with WidgetsBindingObserver {
  bool _locked = false;
  bool _checking = false;
  BiometricStatus? _lastStatus;

  /// When the native biometric prompt itself finishes dismissing, Android
  /// delivers one more `resumed` lifecycle event — indistinguishable, from
  /// this observer's point of view, from the user switching back in from
  /// another app. Without this cooldown, that trailing event immediately
  /// re-locks the screen right after a successful unlock (seen as a flash of
  /// the dashboard that snaps back to the fingerprint prompt).
  static const _resumeNoiseCooldown = Duration(seconds: 2);
  DateTime? _authSettledAt;

  bool get _shouldGuard {
    final auth = ref.read(authProvider);
    return auth.isAuthenticated && auth.biometricUnlockEnabled;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Cold start: by now `main()` already restored the session, so this
    // reflects "there is a saved session to protect", not a fresh login.
    // The challenge itself waits for an explicit tap on "Desbloquear" — on
    // some OEMs (MIUI/HyperOS) showing the fingerprint prompt briefly pauses
    // the Activity, and if that ever caused the OS to kill and relaunch the
    // app, auto-firing here would relaunch the prompt on every relaunch too,
    // turning a transient glitch into an endless loop.
    if (_shouldGuard) _locked = true;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Re-lock on return from background, but — same reasoning as cold start —
    // never auto-fire the challenge; wait for the user to tap "Desbloquear".
    if (state != AppLifecycleState.resumed ||
        _locked ||
        _checking ||
        !_shouldGuard) {
      return;
    }
    final settledAt = _authSettledAt;
    if (settledAt != null &&
        DateTime.now().difference(settledAt) < _resumeNoiseCooldown) {
      return; // trailing resume from our own biometric prompt closing
    }
    setState(() => _locked = true);
  }

  Future<void> _attemptUnlock() async {
    if (_checking || !mounted) return;
    setState(() {
      _checking = true;
      _lastStatus = null;
    });
    final biometrics = ref.read(biometricAuthProvider);
    final status = await biometrics.authenticate(
      'Desbloquea QuantumGuard para continuar',
    );
    _authSettledAt = DateTime.now();
    if (!mounted) return;
    setState(() {
      _checking = false;
      _lastStatus = status;
      if (status == BiometricStatus.success) _locked = false;
    });
  }

  Future<void> _logoutAndUnlock() async {
    await ref.read(authProvider.notifier).logout();
    if (mounted) setState(() => _locked = false);
  }

  @override
  Widget build(BuildContext context) {
    if (!_locked) return widget.child;
    return _LockScreen(
      checking: _checking,
      status: _lastStatus,
      onRetry: _attemptUnlock,
      onLogout: _logoutAndUnlock,
    );
  }
}

class _LockScreen extends StatelessWidget {
  const _LockScreen({
    required this.checking,
    required this.status,
    required this.onRetry,
    required this.onLogout,
  });

  final bool checking;
  final BiometricStatus? status;
  final VoidCallback onRetry;
  final VoidCallback onLogout;

  String? get _message => switch (status) {
        BiometricStatus.cancelled =>
          'Verificación cancelada. Vuelve a intentarlo.',
        BiometricStatus.unavailable =>
          'No hay una huella o rostro configurado en este equipo. '
              'Configúralo en los ajustes del sistema o cierra sesión.',
        BiometricStatus.lockedOut =>
          'Demasiados intentos. Espera un momento e inténtalo de nuevo.',
        BiometricStatus.error =>
          'No se pudo verificar la biometría. Inténtalo de nuevo.',
        BiometricStatus.success || null => null,
      };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final message = _message;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const QuantumLogo(size: 64),
                const SizedBox(height: 24),
                Text(
                  'QuantumGuard bloqueado',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Verifica tu identidad para continuar',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: scheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
                const SizedBox(height: 28),
                if (checking)
                  const CircularProgressIndicator()
                else
                  Icon(Icons.fingerprint, size: 56, color: AppTheme.seed),
                if (message != null) ...[
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.red.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      message,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 12.5, height: 1.4),
                    ),
                  ),
                ],
                const SizedBox(height: 28),
                if (!checking)
                  ElevatedButton.icon(
                    onPressed: onRetry,
                    icon: const Icon(Icons.fingerprint, size: 20),
                    label: const Text('Desbloquear'),
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(220, 48),
                    ),
                  ),
                const SizedBox(height: 10),
                TextButton(
                  onPressed: checking ? null : onLogout,
                  child: const Text('Cerrar sesión'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
