import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/kem_model.dart';
import '../../data/providers/providers.dart';

enum _KemStep { select, keypair, encapsulated, verified }

class _KemStateData {
  KemAlgorithmInfo algorithm;
  KemKeypair? keypair;
  KemEncapsulationResult? encapsulation;
  KemDecapsulationResult? decapsulation;

  _KemStateData(this.algorithm);
}

class KemScreen extends ConsumerStatefulWidget {
  const KemScreen({super.key});

  @override
  ConsumerState<KemScreen> createState() => _KemScreenState();
}

class _KemScreenState extends ConsumerState<KemScreen> {
  _KemStep _step = _KemStep.select;
  _KemStateData _data =
      _KemStateData(KemAlgorithmCatalog.algorithms[1]);
  bool _busy = false;
  String? _error;

  Future<void> _generate() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final kp = await ref
          .read(kemRepositoryProvider)
          .generateKeypair(algorithm: _data.algorithm.name);
      setState(() {
        _data.keypair = kp;
        _step = _KemStep.keypair;
      });
    } catch (e) {
      setState(() => _error = ref.read(apiClientProvider).describeError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _encapsulate() async {
    final kp = _data.keypair;
    if (kp == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await ref.read(kemRepositoryProvider).encapsulate(
            publicKey: kp.publicKey,
            algorithm: _data.algorithm.name,
          );
      setState(() {
        _data.encapsulation = result;
        _step = _KemStep.encapsulated;
      });
    } catch (e) {
      setState(() => _error = ref.read(apiClientProvider).describeError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _decapsulate() async {
    final kp = _data.keypair;
    final enc = _data.encapsulation;
    if (kp == null || enc == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await ref.read(kemRepositoryProvider).decapsulate(
            ciphertext: enc.ciphertext,
            keypairId: kp.keypairId,
            algorithm: _data.algorithm.name,
          );
      setState(() {
        _data.decapsulation = result;
        _step = _KemStep.verified;
      });
    } catch (e) {
      setState(() => _error = ref.read(apiClientProvider).describeError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _reset() {
    setState(() {
      _step = _KemStep.select;
      _data = _KemStateData(KemAlgorithmCatalog.algorithms[1]);
      _error = null;
    });
  }

  Future<void> _copy(String value, String label) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$label copiado al portapapeles')),
      );
    }
  }

  bool get _secretsMatch =>
      _data.encapsulation?.sharedSecret == _data.decapsulation?.sharedSecret;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('KEM post-cuántico'),
        actions: [
          if (_step != _KemStep.select)
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'Reiniciar demo',
              onPressed: _reset,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
        children: [
          _stepper(scheme),
          const SizedBox(height: 20),
          switch (_step) {
            _KemStep.select => _selectView(),
            _KemStep.keypair => _keypairView(scheme),
            _KemStep.encapsulated => _encapsulatedView(scheme),
            _KemStep.verified => _verifiedView(scheme),
          },
          if (_error != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: scheme.error.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Icon(Icons.error_outline,
                      size: 20, color: scheme.error),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _error!,
                      style: TextStyle(
                        fontSize: 13,
                        color: scheme.error,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _stepper(ColorScheme scheme) {
    final steps = [
      ('Algoritmo', 0),
      ('Keypair', 1),
      ('Encapsular', 2),
      ('Verificado', 3),
    ];
    final current = switch (_step) {
      _KemStep.select => 0,
      _KemStep.keypair => 1,
      _KemStep.encapsulated => 2,
      _KemStep.verified => 3,
    };
    return Row(
      children: [
        for (var i = 0; i < steps.length; i++) ...[
          if (i > 0)
            Expanded(
              child: Container(
                height: 2,
                margin: const EdgeInsets.symmetric(horizontal: 4),
                color: i <= current
                    ? AppTheme.seed
                    : scheme.onSurface.withValues(alpha: 0.15),
              ),
            ),
          _stepDot(steps[i].$1, i <= current, i == current),
        ],
      ],
    );
  }

  Widget _stepDot(String label, bool done, bool active) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: 64,
      child: Column(
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: done ? AppTheme.seed : scheme.onSurface.withValues(alpha: 0.08),
              shape: BoxShape.circle,
            ),
            child: done
                ? Icon(
                    active ? Icons.check : Icons.check,
                    size: 15,
                    color: Colors.white,
                  )
                : Center(
                    child: Text(
                      '',
                      style: TextStyle(
                        fontSize: 11,
                        color: scheme.onSurface.withValues(alpha: 0.4),
                      ),
                    ),
                  ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: active ? FontWeight.w800 : FontWeight.w500,
              color: active
                  ? AppTheme.seed
                  : scheme.onSurface.withValues(alpha: 0.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _selectView() {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Elige el algoritmo KEM (ML-KEM / Kyber, FIPS 203)',
          style: TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
            color: scheme.onSurface,
          ),
        ),
        const SizedBox(height: 14),
        for (final alg in KemAlgorithmCatalog.algorithms)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _KemAlgCard(
              alg: alg,
              selected: _data.algorithm.name == alg.name,
              onTap: () => setState(() => _data = _KemStateData(alg)),
            ),
          ),
        const SizedBox(height: 18),
        ElevatedButton.icon(
          onPressed: _busy ? null : _generate,
          icon: const Icon(Icons.key),
          label: const Text('Generar keypair KEM'),
        ),
        const SizedBox(height: 16),
        _infoBox(
          'ML-KEM resuelve el problema Module-LWE sobre retículos. '
          'El emisor encapsula un secreto compartido con la clave '
          'pública del receptor; este lo recupera decapsulando. El '
          'secreto (32 bytes) puede usarse directamente como clave '
          'AES-256-GCM.',
        ),
      ],
    );
  }

  Widget _keypairView(ColorScheme scheme) {
    final kp = _data.keypair!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _keyCard(
          title: 'Clave pública',
          subtitle: '${Formatters.bytes(kp.publicKeySize)} · compártela',
          value: kp.publicKey,
          color: AppTheme.seed,
          icon: Icons.lock_open,
          onCopy: () => _copy(kp.publicKey, 'Clave pública'),
        ),
        const SizedBox(height: 12),
        _keyCard(
          title: 'Clave secreta',
          subtitle:
              '${Formatters.bytes(kp.secretKeySize)} · se queda en el servidor'
              '${kp.expiresAt != null ? ' · caduca ${Formatters.dateTime(kp.expiresAt)}' : ''}',
          value: 'ID ${kp.keypairId}',
          color: const Color(0xFFC77800),
          icon: Icons.lock,
          onCopy: () => _copy(kp.keypairId, 'ID de la clave'),
        ),
        const SizedBox(height: 18),
        ElevatedButton.icon(
          onPressed: _busy ? null : _encapsulate,
          icon: const Icon(Icons.send),
          label: const Text('Encapsular (generar shared secret)'),
        ),
      ],
    );
  }

  Widget _encapsulatedView(ColorScheme scheme) {
    final enc = _data.encapsulation!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _keyCard(
          title: 'Ciphertext',
          subtitle: '${Formatters.bytes(enc.ciphertextSize)} · se envía al receptor',
          value: enc.ciphertext,
          color: const Color(0xFFC77800),
          icon: Icons.cable,
          onCopy: () => _copy(enc.ciphertext, 'Ciphertext'),
        ),
        const SizedBox(height: 12),
        _keyCard(
          title: 'Shared secret (emisor)',
          subtitle: '${Formatters.bytes(enc.sharedSecretSize)} · se usa localmente',
          value: enc.sharedSecret,
          color: const Color(0xFF1B9E4B),
          icon: Icons.key,
          onCopy: () => _copy(enc.sharedSecret, 'Shared secret'),
        ),
        const SizedBox(height: 18),
        ElevatedButton.icon(
          onPressed: _busy ? null : _decapsulate,
          icon: const Icon(Icons.download),
          label: const Text('Decapsular (recuperar shared secret)'),
        ),
      ],
    );
  }

  Widget _verifiedView(ColorScheme scheme) {
    final dec = _data.decapsulation!;
    final match = _secretsMatch;
    final color =
        match ? const Color(0xFF1B9E4B) : const Color(0xFFD33030);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _keyCard(
          title: 'Shared secret (receptor)',
          subtitle:
              '${Formatters.bytes(dec.sharedSecretSize)} · decapsulado',
          value: dec.sharedSecret,
          color: const Color(0xFF1B9E4B),
          icon: Icons.key,
          onCopy: () => _copy(dec.sharedSecret, 'Shared secret'),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withValues(alpha: 0.3)),
          ),
          child: Row(
            children: [
              Icon(match ? Icons.celebration : Icons.warning_amber,
                  color: color, size: 24),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  match
                      ? 'Shared secrets coinciden\nIntercambio de claves post-cuántico exitoso con ${_data.algorithm.name}'
                      : 'Los shared secrets NO coinciden',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: color,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _reset,
                child: const Text('Reiniciar'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _infoBox(String text) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.science, size: 18, color: scheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12.5,
                color: scheme.onSurface.withValues(alpha: 0.6),
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _keyCard({
    required String title,
    required String subtitle,
    required String value,
    required Color color,
    required IconData icon,
    required VoidCallback onCopy,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.brightness == Brightness.dark
            ? const Color(0xFF1A1E2A)
            : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: scheme.onSurface,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: onCopy,
                icon: const Icon(Icons.copy, size: 16),
                label: const Text('Copiar'),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 12,
              color: scheme.onSurface.withValues(alpha: 0.5),
            ),
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              Formatters.shortBase64(value, length: 96),
              style: TextStyle(
                fontSize: 11.5,
                fontFamily: 'monospace',
                color: scheme.onSurface.withValues(alpha: 0.75),
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _KemAlgCard extends StatelessWidget {
  const _KemAlgCard({
    required this.alg,
    required this.selected,
    required this.onTap,
  });

  final KemAlgorithmInfo alg;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDefault = alg.name == KemAlgorithmCatalog.defaultAlgorithm;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: selected
              ? AppTheme.seed.withValues(alpha: 0.08)
              : (scheme.brightness == Brightness.dark
                  ? const Color(0xFF1A1E2A)
                  : Colors.white),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? AppTheme.seed : Colors.transparent,
            width: 1.6,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        alg.name,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: scheme.onSurface,
                        ),
                      ),
                      if (isDefault) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2.5),
                          decoration: BoxDecoration(
                            color: AppTheme.seed.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Text(
                            'Recomendado',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.seed,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${alg.securityLevel ?? ''} · ${alg.description}',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: scheme.onSurface.withValues(alpha: 0.5),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'pk ${alg.publicKeySizeBytes} B · '
                    'ct ${alg.ciphertextSizeBytes} B · '
                    'ss ${alg.sharedSecretSizeBytes} B',
                    style: TextStyle(
                      fontSize: 11,
                      color: scheme.onSurface.withValues(alpha: 0.4),
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              selected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_off,
              color: selected
                  ? AppTheme.seed
                  : scheme.onSurface.withValues(alpha: 0.25),
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}
