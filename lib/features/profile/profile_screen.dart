import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/app_config.dart';
import '../../core/security/biometric_auth_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/app_diagnostics.dart';
import '../../core/utils/formatters.dart';
import '../../data/providers/providers.dart';
import '../../widgets/quantum_logo.dart';
import '../auth/auth_controller.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  late final TextEditingController _firstName;
  late final TextEditingController _lastName;
  final _oldPassword = TextEditingController();
  final _newPassword = TextEditingController();
  final _confirmPassword = TextEditingController();
  bool _editMode = false;
  bool _savingProfile = false;
  bool _savingPassword = false;
  bool _probing = false;
  String? _probeResult;
  bool? _biometricAvailable;
  bool _bioBusy = false;

  @override
  void initState() {
    super.initState();
    final user = ref.read(authProvider).user;
    _firstName = TextEditingController(text: user?.firstName ?? '');
    _lastName = TextEditingController(text: user?.lastName ?? '');
    ref.read(biometricAuthProvider).isAvailable().then((available) {
      if (mounted) setState(() => _biometricAvailable = available);
    });
  }

  @override
  void dispose() {
    _firstName.dispose();
    _lastName.dispose();
    _oldPassword.dispose();
    _newPassword.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    setState(() => _savingProfile = true);
    try {
      await ref.read(authProvider.notifier).updateProfile(
            firstName: _firstName.text.trim(),
            lastName: _lastName.text.trim(),
          );
      if (mounted) {
        setState(() => _editMode = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Perfil actualizado')));
      }
    } catch (e) {
      _snack('Error: $e');
    } finally {
      if (mounted) setState(() => _savingProfile = false);
    }
  }

  Future<void> _changePassword() async {
    if (_oldPassword.text.isEmpty) {
      _snack('Introduce la contraseña actual');
      return;
    }
    if (_newPassword.text.length < 8) {
      _snack('La nueva contraseña debe tener al menos 8 caracteres');
      return;
    }
    if (_newPassword.text != _confirmPassword.text) {
      _snack('Las contraseñas no coinciden');
      return;
    }
    setState(() => _savingPassword = true);
    try {
      await ref.read(authProvider.notifier).changePassword(
            oldPassword: _oldPassword.text,
            newPassword: _newPassword.text,
          );
      if (mounted) {
        _oldPassword.clear();
        _newPassword.clear();
        _confirmPassword.clear();
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Contraseña cambiada')));
      }
    } catch (e) {
      _snack('Error: $e');
    } finally {
      if (mounted) setState(() => _savingPassword = false);
    }
  }

  Future<void> _runProbe() async {
    setState(() {
      _probing = true;
      _probeResult = null;
    });
    final client = ref.read(apiClientProvider);
    final sw = Stopwatch()..start();
    try {
      final me = await client.get('/auth/me');
      final t1 = sw.elapsedMilliseconds;
      final docs = await client.get(
        '/documents',
        queryParameters: {'page': '1', 'limit': '1'},
      );
      final t2 = sw.elapsedMilliseconds;
      final pag = docs['pagination'];
      final total = pag is Map ? pag['total'] : docs['total'];
      final email =
          me['email'] ?? (me['user'] is Map ? me['user']['email'] : null);
      _setProbe('me: OK ${t1}ms ($email)\ndocuments: OK ${t2}ms (total=$total)');
    } catch (e) {
      _setProbe('ERROR ${sw.elapsedMilliseconds}ms: ${client.describeError(e)}\nraw: $e');
    }
  }

  void _setProbe(String text) {
    if (!mounted) return;
    setState(() {
      _probeResult = text;
      _probing = false;
    });
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cerrar sesión'),
        content: const Text(
            '¿Seguro que quieres cerrar sesión en QuantumGuard?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                minimumSize: const Size(0, 44)),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(authProvider.notifier).logout();
    }
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg)));
  }

  /// Turning the gate on requires a live biometric challenge first, so the
  /// preference can never be enabled on a device that can't actually honour
  /// it. Turning it off never needs a challenge — it only relaxes a gate.
  Future<void> _toggleBiometricUnlock(bool enable) async {
    if (!enable) {
      await ref.read(authProvider.notifier).setBiometricUnlockEnabled(false);
      return;
    }
    setState(() => _bioBusy = true);
    final status = await ref
        .read(biometricAuthProvider)
        .authenticate('Confirma tu huella o rostro para activar el desbloqueo');
    if (!mounted) return;
    setState(() => _bioBusy = false);
    if (status == BiometricStatus.success) {
      await ref.read(authProvider.notifier).setBiometricUnlockEnabled(true);
      _snack('Desbloqueo biométrico activado');
      return;
    }
    _snack(switch (status) {
      BiometricStatus.unavailable =>
        'Configura una huella o rostro en los ajustes del dispositivo primero',
      BiometricStatus.lockedOut =>
        'Demasiados intentos. Espera un momento e inténtalo de nuevo',
      BiometricStatus.cancelled => 'Verificación cancelada',
      _ => 'No se pudo verificar la biometría',
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final user = auth.user;
    final scheme = Theme.of(context).colorScheme;
    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Perfil')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.account_circle_outlined,
                        size: 56, color: scheme.onSurface.withValues(alpha: 0.3)),
                    const SizedBox(height: 16),
                    const Text(
                      'Sesión no disponible',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Tu sesión ha caducado o no está activa. Vuelve a iniciar sesión para continuar.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: scheme.onSurface.withValues(alpha: 0.6),
                          fontSize: 13.5),
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: () => context.go('/login'),
                      child: const Text('Iniciar sesión'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Perfil')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
        children: [
          Center(
            child: Column(
              children: [
                CircleAvatar(
                  radius: 42,
                  backgroundColor: AppTheme.seed.withValues(alpha: 0.12),
                  child: Text(
                    Formatters.initials(user.displayName),
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.seed,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  user.displayName,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  user.email,
                  style: TextStyle(
                    fontSize: 14,
                    color: scheme.onSurface.withValues(alpha: 0.55),
                  ),
                ),
                const SizedBox(height: 6),
                if (user.createdAt != null)
                  Text(
                    'Miembro desde ${Formatters.date(user.createdAt)}',
                    style: TextStyle(
                      fontSize: 12,
                      color: scheme.onSurface.withValues(alpha: 0.4),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.person,
                          size: 19, color: AppTheme.seed),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Datos personales',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: scheme.onSurface,
                          ),
                        ),
                      ),
                      if (!_editMode)
                        TextButton(
                          onPressed: () =>
                              setState(() => _editMode = true),
                          child: const Text('Editar'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (_editMode) ...[
                    Row(children: [
                      Expanded(
                        child: TextField(
                          controller: _firstName,
                          decoration:
                              const InputDecoration(labelText: 'Nombre'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _lastName,
                          decoration: const InputDecoration(
                              labelText: 'Apellidos'),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _savingProfile
                                ? null
                                : () => setState(() => _editMode = false),
                            child: const Text('Cancelar'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton(
                            onPressed:
                                _savingProfile ? null : _saveProfile,
                            child: _savingProfile
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2))
                                : const Text('Guardar'),
                          ),
                        ),
                      ],
                    ),
                  ] else ...[
                    _infoRow('Nombre', user.firstName),
                    _infoRow('Apellidos', user.lastName),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.lock_reset,
                          size: 19, color: AppTheme.seed),
                      const SizedBox(width: 10),
                      Text(
                        'Cambiar contraseña',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: scheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _oldPassword,
                    obscureText: true,
                    decoration: const InputDecoration(
                        labelText: 'Contraseña actual'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _newPassword,
                    obscureText: true,
                    decoration: const InputDecoration(
                        labelText: 'Nueva contraseña (mín. 8)'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _confirmPassword,
                    obscureText: true,
                    decoration: const InputDecoration(
                        labelText: 'Confirmar nueva contraseña'),
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton(
                    onPressed:
                        _savingPassword ? null : _changePassword,
                    style: ElevatedButton.styleFrom(
                        minimumSize: const Size(0, 48)),
                    child: _savingPassword
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child:
                                CircularProgressIndicator(strokeWidth: 2))
                        : const Text('Actualizar contraseña'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.fingerprint,
                          size: 19, color: AppTheme.seed),
                      const SizedBox(width: 10),
                      Text(
                        'Seguridad',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: scheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: auth.biometricUnlockEnabled,
                    onChanged: (_biometricAvailable == false || _bioBusy)
                        ? null
                        : _toggleBiometricUnlock,
                    secondary: _bioBusy
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : null,
                    title: const Text('Desbloqueo con huella o rostro'),
                    subtitle: Text(
                      _biometricAvailable == false
                          ? 'No hay biometría configurada en este dispositivo'
                          : 'Pide tu huella o rostro al abrir la app y al firmar '
                              'un documento',
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onSurface.withValues(alpha: 0.5),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.bug_report_outlined,
                          size: 19, color: AppTheme.seed),
                      const SizedBox(width: 10),
                      Text(
                        'Diagnóstico',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: scheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton.icon(
                    onPressed: _probing ? null : _runProbe,
                    style: ElevatedButton.styleFrom(
                        minimumSize: const Size(0, 44)),
                    icon: _probing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.network_check, size: 18),
                    label: const Text('Probar API ahora'),
                  ),
                  if (_probeResult != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.black,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _probeResult!,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11.5,
                          height: 1.5,
                          color: Color(0xFF00FF66),
                        ),
                      ),
                    ),
                  ],
                  if (AppDiagnostics.errors.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      'Errores capturados:',
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onSurface.withValues(alpha: 0.5),
                      ),
                    ),
                    const SizedBox(height: 4),
                    for (final e in AppDiagnostics.errors.reversed.take(3))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Text(
                          e,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 10.5,
                            color: Colors.redAccent,
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.info_outline,
                          size: 19, color: AppTheme.seed),
                      const SizedBox(width: 10),
                      Text(
                        'Acerca de',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: scheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  FutureBuilder<PackageInfo>(
                    future: PackageInfo.fromPlatform(),
                    builder: (context, snap) => _infoRow(
                      'Versión',
                      snap.data == null
                          ? '…'
                          : 'v${snap.data!.version} (build ${snap.data!.buildNumber})',
                    ),
                  ),
                  _infoRow('API', AppConfig.apiBaseUrl),
                  const SizedBox(height: 8),
                  Text(
                    'QuantumGuard protege tus documentos con firmas '
                    'post-cuánticas NIST: ML-DSA (FIPS 204), '
                    'SLH-DSA (FIPS 205) e intercambio de claves '
                    'ML-KEM (FIPS 203). Resistentes a ataques con '
                    'computadoras cuánticas.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: scheme.onSurface.withValues(alpha: 0.55),
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextButton.icon(
                    onPressed: () => _open(AppConfig.webAppUrl),
                    icon: const Icon(Icons.open_in_new, size: 17),
                    label: const Text('Abrir app web'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: _confirmLogout,
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.red,
              side: const BorderSide(color: Colors.red),
            ),
            icon: const Icon(Icons.logout, size: 19),
            label: const Text('Cerrar sesión'),
          ),
          const SizedBox(height: 24),
          Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const QuantumLogo(size: 22),
                const SizedBox(width: 8),
                Text(
                  'QuantumGuard · ${AppConfig.vendor}',
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.onSurface.withValues(alpha: 0.4),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _open(String url) async {
    final uri = Uri.parse(url);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Widget _infoRow(String label, String? value) {
    final scheme = Theme.of(context).colorScheme;
    if (value == null || value.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: scheme.onSurface.withValues(alpha: 0.5),
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: scheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
