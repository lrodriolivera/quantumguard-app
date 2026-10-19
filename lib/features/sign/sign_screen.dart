import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../config/app_config.dart';
import '../../core/security/biometric_auth_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/document_model.dart';
import '../../data/models/signature_algorithm.dart';
import '../../data/models/signature_model.dart';
import '../../data/providers/providers.dart';
import '../auth/auth_controller.dart';
import '../documents/documents_controller.dart';
import '../../widgets/algorithm_card.dart';
import '../../widgets/file_tile.dart';
import '../../widgets/status_pill.dart';

enum _SignStep { pickFile, signing, success }

class _PickedFile {
  const _PickedFile({required this.name, required this.bytes});
  final String name;
  final Uint8List bytes;
}

class SignScreen extends ConsumerStatefulWidget {
  const SignScreen({super.key});

  @override
  ConsumerState<SignScreen> createState() => _SignScreenState();
}

class _SignScreenState extends ConsumerState<SignScreen> {
  _SignStep _step = _SignStep.pickFile;
  _PickedFile? _file;
  String _algorithm = SignatureAlgorithmCatalog.defaultAlgorithm;
  String _country = 'CL';
  bool _hybrid = true;

  static const _countries = {
    'CL': 'Chile',
    'CO': 'Colombia',
    'ES': 'España',
  };
  bool _picking = false;
  String? _signingStage;
  QgDocument? _resultDoc;
  QgSignature? _resultSig;

  Future<void> _pickFile() async {
    setState(() => _picking = true);
    try {
      final result = await FilePicker.pickFile(
        dialogTitle: 'Selecciona el documento a firmar',
        type: FileType.custom,
        allowedExtensions: AppConfig.allowedExtensions,
      );
      if (result == null || !mounted) return;
      final bytes = await result.readAsBytes();
      if (bytes.isEmpty) {
        _snack('No se pudo leer el archivo');
        return;
      }
      if (bytes.length > AppConfig.maxFileSizeBytes) {
        _snack('El archivo excede el límite de 10 MB');
        return;
      }
      setState(() => _file = _PickedFile(name: result.name, bytes: bytes));
    } catch (e) {
      _snack('Error al seleccionar el archivo: $e');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }



  Future<void> _sign() async {
    final file = _file;
    if (file == null) return;
    if (ref.read(authProvider).biometricUnlockEnabled &&
        !await _confirmBiometric()) {
      return;
    }
    setState(() {
      _step = _SignStep.signing;
      _signingStage = 'Subiendo documento…';
    });
    final repo = ref.read(documentRepositoryProvider);
    try {
      final uploaded = await repo.upload(
        fileName: file.name,
        bytes: file.bytes,
      );
      setState(() => _signingStage =
          'Firmando con ${SignatureAlgorithmCatalog.find(_algorithm).displayName}…');
      final result = await repo.sign(
        documentId: uploaded.id,
        algorithm: _algorithm,
        country: _country,
        hybrid: _hybrid,
      );
      if (!mounted) return;
      setState(() {
        _resultDoc = result.document;
        _resultSig = result.signature;
        _step = _SignStep.success;
      });
      ref.read(documentsProvider.notifier).refresh();
    } on DioException catch (e) {
      _snack(ref.read(apiClientProvider).describeError(e));
      _backToPick();
    } catch (e) {
      _snack('Error al firmar: $e');
      _backToPick();
    }
  }

  void _backToPick() {
    setState(() {
      _step = _SignStep.pickFile;
      _signingStage = null;
    });
  }

  void _reset() {
    setState(() {
      _file = null;
      _resultDoc = null;
      _resultSig = null;
      _algorithm = SignatureAlgorithmCatalog.defaultAlgorithm;
      _country = 'CL';
      _hybrid = true;
      _step = _SignStep.pickFile;
    });
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg)));
  }

  /// Requires a fresh biometric challenge before a signing request leaves
  /// the device, when the user turned that gate on in Profile.
  Future<bool> _confirmBiometric() async {
    final status = await ref
        .read(biometricAuthProvider)
        .authenticate('Confirma tu identidad para firmar el documento');
    if (status == BiometricStatus.success) return true;
    _snack(switch (status) {
      BiometricStatus.unavailable =>
        'No se detectó una huella o rostro configurado en el dispositivo',
      BiometricStatus.lockedOut =>
        'Demasiados intentos. Espera un momento e inténtalo de nuevo',
      BiometricStatus.cancelled => 'Firma cancelada: verificación biométrica no completada',
      _ => 'No se pudo verificar la biometría',
    });
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Firmar documento'),
        actions: [
          if (_step == _SignStep.pickFile && _file != null)
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'Empezar de nuevo',
              onPressed: _reset,
            ),
        ],
      ),
      body: switch (_step) {
        _SignStep.pickFile => _pickFileView(),
        _SignStep.signing => _signingView(),
        _SignStep.success => _successView(),
      },
    );
  }

  Widget _pickFileView() {
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
      children: [
        Text(
          '1. Documento',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: scheme.onSurface,
          ),
        ),
        const SizedBox(height: 12),
        if (_file == null)
          _PickFileButton(
            busy: _picking,
            onTap: _pickFile,
          )
        else
          FileTile(
            fileName: _file!.name,
            sizeLabel:
                Formatters.bytes(_file!.bytes.length),
            onRemove: () =>
                setState(() => _file = null),
          ),
        const SizedBox(height: 28),
        Text(
          '2. Algoritmo post-cuántico',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: scheme.onSurface,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Selecciona el nivel de seguridad NIST para tu firma',
          style: TextStyle(
            fontSize: 13,
            color: scheme.onSurface.withValues(alpha: 0.5),
          ),
        ),
        const SizedBox(height: 16),
        const _GroupLabel(
          text: 'ML-DSA — Lattice (FIPS 204)',
        ),
        const SizedBox(height: 8),
        for (final a in SignatureAlgorithmCatalog.mlDsa)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AlgorithmCard(
              algorithm: a,
              selected: _algorithm == a.id,
              onTap: () => setState(() => _algorithm = a.id),
            ),
          ),
        const SizedBox(height: 12),
        const _GroupLabel(
          text: 'SLH-DSA — Hash-based (FIPS 205)',
        ),
        const SizedBox(height: 8),
        for (final a in SignatureAlgorithmCatalog.slhDsa)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AlgorithmCard(
              algorithm: a,
              selected: _algorithm == a.id,
              onTap: () => setState(() => _algorithm = a.id),
            ),
          ),
        const SizedBox(height: 16),
        const _GroupLabel(text: 'País del certificado'),
        const SizedBox(height: 8),
        SegmentedButton<String>(
          segments: [
            for (final c in _countries.entries)
              ButtonSegment(value: c.key, label: Text(c.value)),
          ],
          selected: {_country},
          showSelectedIcon: false,
          onSelectionChanged: (v) => setState(() => _country = v.first),
        ),
        const SizedBox(height: 6),
        Text(
          'Emite: QuantumGuard CA ${_countries[_country]}',
          style: TextStyle(
            fontSize: 12,
            color: scheme.onSurface.withValues(alpha: 0.5),
          ),
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _hybrid,
          onChanged: (v) => setState(() => _hybrid = v),
          title: const Text('Firma híbrida (recomendada)'),
          subtitle: const Text(
            'Añade ECDSA P-256 junto a la firma post-cuántica; '
            'ambas deben verificar.',
          ),
        ),
        const SizedBox(height: 16),
        ElevatedButton(
          onPressed: _file == null ? null : _sign,
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
          ),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.draw, size: 20),
              SizedBox(width: 8),
              Text('Firmar documento'),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Center(
          child: Text(
            'La firma se genera en el servidor con liboqs (Open Quantum Safe)',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11.5,
              color: scheme.onSurface.withValues(alpha: 0.4),
            ),
          ),
        ),
      ],
    );
  }

  Widget _signingView() {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppTheme.seed, AppTheme.accent],
                ),
                borderRadius: BorderRadius.circular(28),
              ),
              child: const Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: 64,
                    height: 64,
                    child: CircularProgressIndicator(
                      strokeWidth: 4,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            Text(
              'Firmando tu documento',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: scheme.onSurface,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              _signingStage ?? 'Procesando…',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: scheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Icon(Icons.science, size: 18, color: scheme.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Aplicando firma post-cuántica con '
                      '${SignatureAlgorithmCatalog.find(_algorithm).displayName}',
                      style: TextStyle(
                        fontSize: 13,
                        color: scheme.onSurface.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _successView() {
    final scheme = Theme.of(context).colorScheme;
    final doc = _resultDoc;
    final sig = _resultSig;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 40),
      children: [
        Center(
          child: Container(
            width: 84,
            height: 84,
            decoration: const BoxDecoration(
              color: Color(0xFF1B9E4B),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.check, size: 44, color: Colors.white),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'Documento firmado',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
            color: scheme.onSurface,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Tu documento está protegido con criptografía post-cuántica',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14,
            color: scheme.onSurface.withValues(alpha: 0.55),
          ),
        ),
        const SizedBox(height: 28),
        if (doc != null && sig != null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Archivo',
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Colors.black54)),
                      Text('Detalle',
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Colors.black54)),
                    ],
                  ),
                  const Divider(),
                  _DetailRow(label: 'Archivo', value: doc.filename),
                  _DetailRow(
                    label: 'Algoritmo',
                    value: sig.displayAlgorithm,
                  ),
                  _DetailRow(
                    label: 'Estándar',
                    value: sig.nistStandard,
                  ),
                  _DetailRow(
                    label: 'Fecha de firma',
                    value: Formatters.dateTime(sig.timestamp),
                  ),
                  _DetailRow(
                    label: 'Válido hasta',
                    value: Formatters.date(sig.validUntil),
                  ),
                  _DetailRow(
                    label: 'Tamaño de firma',
                    value: sig.signatureSizeFormatted ??
                        Formatters.bytes(sig.signatureSize),
                  ),
                  _DetailRow(label: 'Hash SHA-3-256', value: Formatters.hash(sig.documentHash, length: 20)),
                  const Divider(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const QuantumBadge(),
                      const Text(
                        'X.509 (RFC 9881) · CMS (RFC 9882)',
                        style: TextStyle(fontSize: 11.5, color: Colors.black54),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 22),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _reset,
                child: const Text('Firmar otro'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton(
                onPressed: doc == null
                    ? null
                    : () => context.go('/documents/${doc.id}'),
                child: const Text('Ver documento'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _PickFileButton extends StatelessWidget {
  const _PickFileButton({required this.busy, required this.onTap});

  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: busy ? null : onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 34),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: scheme.primary.withValues(alpha: 0.35),
            width: 1.6,
            style: BorderStyle.solid,
          ),
        ),
        child: Column(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: busy
                  ? const CircularProgressIndicator(strokeWidth: 3)
                  : Icon(Icons.cloud_upload_outlined,
                      size: 28, color: scheme.primary),
            ),
            const SizedBox(height: 12),
            Text(
              busy ? 'Seleccionando…' : 'Toca para seleccionar un archivo',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: scheme.onSurface,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'PDF, DOC, DOCX o TXT · máx. 10 MB',
              style: TextStyle(
                fontSize: 12.5,
                color: scheme.onSurface.withValues(alpha: 0.5),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Text(
      text,
      style: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.3,
        color: scheme.onSurface.withValues(alpha: 0.55),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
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
