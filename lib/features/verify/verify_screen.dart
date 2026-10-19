import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/zip_bundle.dart';
import '../../data/models/signature_model.dart';
import '../../data/providers/providers.dart';

const _countryNames = {'CL': 'Chile', 'CO': 'Colombia', 'ES': 'España'};

class _VerifyInput {
  const _VerifyInput({
    required this.fileName,
    required this.fileBytes,
    required this.signature,
    required this.publicKey,
    required this.algorithm,
    this.source,
    this.isPdf = false,
  });

  final String fileName;
  final Uint8List fileBytes;
  final String signature;
  final String publicKey;
  final String algorithm;
  final String? source;
  final bool isPdf;
}

class VerifyScreen extends ConsumerStatefulWidget {
  const VerifyScreen({super.key});

  @override
  ConsumerState<VerifyScreen> createState() => _VerifyScreenState();
}

class _VerifyScreenState extends ConsumerState<VerifyScreen> {
  _VerifyInput? _input;
  bool _busy = false;
  String? _busyStage;
  VerificationResult? _result;
  Map<String, dynamic>? _certificate;

  Future<void> _pickBundleZip() async {
    setState(() => _busy = true);
    try {
      final file = await FilePicker.pickFile(
        dialogTitle:
            'Selecciona el bundle ZIP firmado (…_quantum_signed.zip)',
        type: FileType.custom,
        allowedExtensions: const ['zip'],
      );
      if (file == null || !mounted) return;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) {
        _snack('No se pudo leer el archivo ZIP');
        return;
      }
      final bundle = SignedBundle.fromZipBytes(bytes);
      final inputs = SignedBundle.verificationInputs(bundle.certificate);
      setState(() {
        _input = _VerifyInput(
          fileName: bundle.originalFileName,
          fileBytes: bundle.originalBytes,
          signature: inputs.signature,
          publicKey: inputs.publicKey,
          algorithm: inputs.algorithm,
          source: 'Bundle ZIP',
        );
        _certificate = bundle.certificate;
        _result = null;
      });
    } on FormatException catch (e) {
      _snack(e.message);
    } catch (e) {
      _snack('Error al leer el ZIP: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickSignedPdf() async {
    final file = await FilePicker.pickFile(
      dialogTitle: 'Selecciona el PDF firmado (…_firmado.pdf)',
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
    );
    if (file == null || !mounted) return;
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) {
      _snack('No se pudo leer el PDF');
      return;
    }
    setState(() {
      _input = _VerifyInput(
        fileName: file.name,
        fileBytes: bytes,
        signature: '',
        publicKey: '',
        algorithm: 'firmas embebidas',
        source: 'PDF firmado',
        isPdf: true,
      );
      _certificate = null;
      _result = null;
    });
  }

  Future<void> _pickManualPair() async {
    final file = await FilePicker.pickFile(
      dialogTitle: 'Selecciona el documento original a verificar',
    );
    if (file == null || !mounted) return;
    final fileBytes = await file.readAsBytes();
    if (fileBytes.isEmpty) {
      _snack('No se pudo leer el documento');
      return;
    }

    final certFile = await FilePicker.pickFile(
      dialogTitle: 'Selecciona el certificado JSON del bundle firmado',
      type: FileType.custom,
      allowedExtensions: const ['json'],
    );
    if (certFile == null || !mounted) return;
    final certBytes = await certFile.readAsBytes();
    if (certBytes.isEmpty) {
      _snack('No se pudo leer el certificado JSON');
      return;
    }
    try {
      final cert = SignedBundle.parseCertificateJson(
          String.fromCharCodes(certBytes));
      final inputs = SignedBundle.verificationInputs(cert);
      setState(() {
        _input = _VerifyInput(
          fileName: file.name,
          fileBytes: fileBytes,
          signature: inputs.signature,
          publicKey: inputs.publicKey,
          algorithm: inputs.algorithm,
          source: 'Manual',
        );
        _certificate = cert;
        _result = null;
      });
    } on FormatException catch (e) {
      _snack(e.message);
    }
  }

  Future<void> _verify() async {
    final input = _input;
    if (input == null || _busy) return;
    setState(() {
      _busy = true;
      _result = null;
      _busyStage = 'Verificando firma con ${input.algorithm}…';
    });
    try {
      final repo = ref.read(documentRepositoryProvider);
      final result = input.isPdf
          ? await repo.verifyPdf(
              fileName: input.fileName, fileBytes: input.fileBytes)
          : await repo.verify(
              fileName: input.fileName,
              fileBytes: input.fileBytes,
              signature: input.signature,
              publicKey: input.publicKey,
              algorithm: input.algorithm,
            );
      if (mounted) setState(() => _result = result);
    } on DioException catch (e) {
      _snack(ref.read(apiClientProvider).describeError(e));
    } catch (e) {
      _snack('Error al verificar: $e');
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _busyStage = null;
        });
      }
    }
  }

  void _reset() {
    setState(() {
      _input = null;
      _result = null;
      _certificate = null;
    });
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Verificar firma'),
        actions: [
          if (_input != null)
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'Verificar otro',
              onPressed: _reset,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
        children: [
          Text(
            'Valida la integridad y autenticidad de un documento '
            'firmado con QuantumGuard',
            style: TextStyle(
              fontSize: 14,
              color: scheme.onSurface.withValues(alpha: 0.55),
            ),
          ),
          const SizedBox(height: 20),
          if (_input == null) ...[
            Card(
              child: InkWell(
                onTap: _busy ? null : _pickBundleZip,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      _iconBox(Icons.archive, AppTheme.seed),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Desde bundle ZIP firmado',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: scheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Recomendado. Selecciona el archivo '
                              '«…_quantum_signed.zip» descargado al firmar. '
                              'La verificación es automática.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: scheme.onSurface.withValues(alpha: 0.5),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right,
                          color: scheme.onSurface.withValues(alpha: 0.3)),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: InkWell(
                onTap: _busy ? null : _pickSignedPdf,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      _iconBox(Icons.picture_as_pdf, const Color(0xFFD33030)),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Desde PDF firmado',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: scheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Selecciona el «…_firmado.pdf»: lleva las '
                              'firmas y el sello de tiempo embebidos.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: scheme.onSurface.withValues(alpha: 0.5),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right,
                          color: scheme.onSurface.withValues(alpha: 0.3)),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: InkWell(
                onTap: _busy ? null : _pickManualPair,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      _iconBox(Icons.data_object, const Color(0xFF7C3AED)),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Manual (archivo + certificado)',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: scheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Selecciona el documento original y el '
                              'certificado JSON extraído del bundle.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: scheme.onSurface.withValues(alpha: 0.5),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right,
                          color: scheme.onSurface.withValues(alpha: 0.3)),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
            _infoCard(scheme),
          ] else
            ..._inputSelectedView(scheme),
        ],
      ),
    );
  }

  Widget _iconBox(IconData icon, Color color) {
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(icon, color: color, size: 23),
    );
  }

  List<Widget> _inputSelectedView(ColorScheme scheme) {
    final input = _input!;
    return [
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.seed.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppTheme.seed.withValues(alpha: 0.25)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.check_circle,
                    size: 18, color: const Color(0xFF1B9E4B)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    input.fileName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${input.fileBytes.length} bytes · ${input.algorithm} · '
              'origen: ${input.source ?? '—'}',
              style: TextStyle(
                fontSize: 12.5,
                color: scheme.onSurface.withValues(alpha: 0.5),
              ),
            ),
            if (_certificate != null) ...[
              const Divider(height: 24),
              _certSummary(scheme),
            ],
          ],
        ),
      ),
      const SizedBox(height: 20),
      if (_busy)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    _busyStage ?? 'Verificando…',
                    style: TextStyle(
                      fontSize: 13.5,
                      color: scheme.onSurface.withValues(alpha: 0.7),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      if (_result != null) ...[
        const SizedBox(height: 16),
        _resultCard(scheme, _result!),
      ],
      const SizedBox(height: 20),
      ElevatedButton.icon(
        onPressed: _busy ? null : _verify,
        icon: const Icon(Icons.verified_user),
        label: Text(_result == null ? 'Verificar firma' : 'Verificar de nuevo'),
      ),
    ];
  }

  Widget _certSummary(ColorScheme scheme) {
    final cert = _certificate!;
    final sig = cert['signature'] as Map<String, dynamic>? ?? {};
    final doc = cert['document'] as Map<String, dynamic>? ?? {};
    final head =
        cert['quantum_signature_certificate'] as Map<String, dynamic>? ?? {};
    return Column(
      children: [
        _miniRow('Certificado', head['issuer'] as String? ?? '—'),
        _miniRow('Estándar', head['standard'] as String? ?? '—'),
        _miniRow('Hash SHA-3-256',
            Formatters.hash(doc['sha3_256_hash'] as String?, length: 20)),
        _miniRow('Firmado', Formatters.dateTime(DateTime.tryParse(
            (sig['signed_at'] as String?) ?? ''))),
      ],
    );
  }

  Widget _miniRow(String label, String value) {
    final scheme = Theme.of(context).colorScheme;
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
                fontSize: 12,
                color: scheme.onSurface.withValues(alpha: 0.45),
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: scheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _resultCard(ColorScheme scheme, VerificationResult v) {
    final valid = v.valid;
    final color = valid ? const Color(0xFF1B9E4B) : const Color(0xFFD33030);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(valid ? Icons.verified : Icons.cancel,
                  color: color, size: 28),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  valid ? 'Firma válida' : 'Firma INVÁLIDA',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
              ),
              if (v.quantumSafe)
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    gradient:
                        const LinearGradient(colors: [
                      AppTheme.seed,
                      AppTheme.accent,
                    ]),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'QUANTUM-SAFE',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (valid && v.signer?.name != null)
            _miniRow('Firmante',
                [v.signer!.name, v.signer!.email].whereType<String>().toSet().join(' · ')),
          if (valid && v.signer?.country != null)
            _miniRow('CA emisora',
                'QuantumGuard CA ${_countryNames[v.signer!.country] ?? v.signer!.country}'),
          if (v.signedAt != null)
            _miniRow(
                v.timeStamped ? 'Firmado (sello RFC 3161)' : 'Firmado',
                Formatters.dateTime(v.signedAt)),
          if (v.signers.isNotEmpty)
            _miniRow(
                v.hybrid ? 'Firma híbrida' : 'Firma',
                v.signers
                    .map((s) => '${s.algorithm}${s.postQuantum ? '' : ' (clásica)'}')
                    .join(' + ')),
          if (v.revoked) _miniRow('Estado', 'REVOCADA'),
          _miniRow('Algoritmo', v.algorithm ?? '—'),
          if (v.nistStandard != null)
            _miniRow('Estándar NIST', v.nistStandard!),
          if (v.securityLevel != null)
            _miniRow('Nivel de seguridad', v.securityLevel!),
          if (v.algorithmType != null)
            _miniRow('Tipo', v.algorithmType!),
          if (v.estimatedSecurityUntil != null)
            _miniRow('Resistencia estimada',
                'hasta ${v.estimatedSecurityUntil}'),
          _miniRow('Hash verificado',
              Formatters.hash(v.documentHash, length: 24)),
          if (v.verificationTimestamp != null)
            _miniRow(
                'Verificado',
                Formatters.dateTime(v.verificationTimestamp)),
          const SizedBox(height: 10),
          Text(
            valid
                ? 'El documento no ha sido alterado y la firma fue emitida por QuantumGuard con un certificado vigente.'
                : v.reason ??
                    'La firma no corresponde al documento. Puede haber sido alterado o los datos de firma no coinciden.',
            style: TextStyle(
              fontSize: 12.5,
              color: scheme.onSurface.withValues(alpha: 0.6),
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoCard(ColorScheme scheme) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, size: 20, color: scheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'La verificación recalcula el hash SHA-3-256 del documento '
              'y valida la firma matemática con la clave pública, usando '
              'los algoritmos NIST FIPS 204/205 resistentes a ataques '
              'cuánticos.',
              style: TextStyle(
                fontSize: 12.5,
                color: scheme.onSurface.withValues(alpha: 0.6),
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
