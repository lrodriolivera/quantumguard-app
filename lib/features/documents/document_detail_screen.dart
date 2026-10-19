
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/zip_bundle.dart';
import '../../data/models/document_model.dart';
import '../../data/models/signature_model.dart';
import '../../data/providers/providers.dart';
import '../../widgets/status_pill.dart';

class DocumentDetailScreen extends ConsumerStatefulWidget {
  const DocumentDetailScreen({super.key, required this.documentId});

  final String documentId;

  @override
  ConsumerState<DocumentDetailScreen> createState() =>
      _DocumentDetailScreenState();
}

class _DocumentDetailScreenState
    extends ConsumerState<DocumentDetailScreen> {
  QgDocument? _doc;
  List<QgSignature> _sigs = const [];
  bool _loading = true;
  String? _error;
  bool _busy = false;
  VerificationResult? _verification;
  String? _verificationStage;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result =
          await ref.read(documentRepositoryProvider).detail(widget.documentId);
      if (!mounted) return;
      setState(() {
        _doc = result.document;
        _sigs = result.signatures;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = ref.read(apiClientProvider).describeError(e);
      });
    }
  }

  Future<void> _download() async {
    final doc = _doc;
    if (doc == null || _busy) return;
    setState(() => _busy = true);
    try {
      final bytes =
          await ref.read(documentRepositoryProvider).download(doc.id);
      final base = doc.filename.replaceFirst(RegExp(r'\.[^.]+$'), '');
      final name = doc.isSigned
          ? '${base}_quantum_signed.zip'
          : doc.filename;
      final uri = await FilePicker.saveFile(
        fileName: name,
        bytes: bytes,
        mimeType: doc.isSigned ? 'application/zip' : doc.mimeType ?? '',
        dialogTitle: 'Guardar documento',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            uri == null
                ? 'Guardado cancelado'
                : 'Documento guardado${doc.isSigned ? ' (bundle ZIP con certificado)' : ''}',
          ),
        ),
      );
    } catch (e) {
      _snack('Error al descargar: ${ref.read(apiClientProvider).describeError(e)}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verifySignature() async {
    final doc = _doc;
    final sig = _sigs.isEmpty ? null : _sigs.first;
    if (doc == null || sig == null || _busy) return;
    setState(() {
      _busy = true;
      _verification = null;
      _verificationStage = 'Descargando bundle firmado…';
    });
    try {
      final zipBytes =
          await ref.read(documentRepositoryProvider).download(doc.id);
      final bundle = SignedBundle.fromZipBytes(zipBytes);
      setState(() => _verificationStage =
          'Verificando firma ${sig.displayAlgorithm}…');
      final inputs = SignedBundle.verificationInputs(bundle.certificate);
      final result = await ref.read(documentRepositoryProvider).verify(
        fileName: bundle.originalFileName,
        fileBytes: bundle.originalBytes,
        signature: inputs.signature,
        publicKey: inputs.publicKey,
        algorithm: inputs.algorithm,
      );
      if (!mounted) return;
      setState(() => _verification = result);
    } on FormatException catch (e) {
      _snack(e.message);
    } catch (e) {
      _snack('Error al verificar: '
          '${ref.read(apiClientProvider).describeError(e)}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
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
        title: const Text('Detalle del documento'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.error_outline,
                            size: 48, color: scheme.error),
                        const SizedBox(height: 16),
                        Text(_error!,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                color: scheme.onSurface.withValues(alpha: 0.7))),
                        const SizedBox(height: 20),
                        ElevatedButton(
                          onPressed: _load,
                          child: const Text('Reintentar'),
                        ),
                      ],
                    ),
                  ),
                )
              : _content(scheme),
    );
  }

  Widget _content(ColorScheme scheme) {
    final doc = _doc!;
    final sig = _sigs.isEmpty ? null : _sigs.first;
    final status = parseDocStatus(doc.status);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: AppTheme.seed.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: Icon(
                        doc.isPdf
                            ? Icons.picture_as_pdf
                            : Icons.insert_drive_file,
                        color: AppTheme.seed,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            doc.filename,
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              color: scheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              StatusPill(status: status),
                              if (doc.quantumSafe)
                                const Padding(
                                  padding: EdgeInsets.only(left: 8),
                                  child: QuantumBadge(),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const Divider(height: 28),
                _row(scheme, 'Tamaño', doc.fileSizeFormatted ?? Formatters.bytes(doc.fileSize)),
                _row(scheme, 'Tipo', doc.mimeType ?? '—'),
                _row(scheme, 'Subido', Formatters.dateTime(doc.createdAt)),
                _row(scheme, 'Hash SHA-3-256', Formatters.hash(doc.fileHash, length: 24)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (sig != null) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.science, color: AppTheme.seed),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Firma post-cuántica',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: scheme.onSurface,
                          ),
                        ),
                      ),
                      const QuantumBadge(),
                    ],
                  ),
                  const Divider(height: 28),
                  _row(scheme, 'Algoritmo', sig.displayAlgorithm),
                  _row(scheme, 'Estándar', sig.nistStandard),
                  _row(scheme, 'Firmado', Formatters.dateTime(sig.timestamp)),
                  _row(scheme, 'Válido hasta', Formatters.date(sig.validUntil)),
                  _row(scheme, 'Tamaño de firma',
                      sig.signatureSizeFormatted ?? Formatters.bytes(sig.signatureSize)),
                  _row(scheme, 'Hash de firma',
                      Formatters.hash(sig.documentHash, length: 24)),
                  _row(scheme, 'Clave pública',
                      Formatters.shortBase64(sig.publicKey, length: 40)),
                  const Divider(height: 28),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'X.509 (RFC 9881) · CMS PKCS#7 (RFC 9882)',
                        style: TextStyle(fontSize: 11.5, color: Colors.black54),
                      ),
                      if (sig.isValid)
                        const Row(
                          children: [
                            Icon(Icons.check_circle,
                                size: 15, color: Color(0xFF1B9E4B)),
                            SizedBox(width: 4),
                            Text('Válida',
                                style: TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF1B9E4B),
                                    fontWeight: FontWeight.w700)),
                          ],
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
        if (_verificationStage != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Card(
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
                        _verificationStage!,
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
          ),
        if (_verification != null) _verificationCard(scheme, _verification!),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _busy ? null : _download,
                child: _busy && _verificationStage == null
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child:
                            CircularProgressIndicator(strokeWidth: 2))
                    : const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.download, size: 19),
                          SizedBox(width: 8),
                          Text('Descargar'),
                        ],
                      ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: sig != null ? 2 : 1,
              child: ElevatedButton(
                onPressed:
                    (sig == null || _busy) ? null : _verifySignature,
                child: sig == null
                    ? const Text('Sin firma')
                    : _busy && _verificationStage != null
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child:
                                CircularProgressIndicator(strokeWidth: 2))
                        : const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.verified_user, size: 19),
                              SizedBox(width: 8),
                              Text('Verificar firma'),
                            ],
                          ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _verificationCard(ColorScheme scheme, VerificationResult v) {
    final valid = v.valid;
    final color = valid ? const Color(0xFF1B9E4B) : const Color(0xFFD33030);
    return Card(
      color: color.withValues(alpha: 0.07),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(valid ? Icons.verified : Icons.cancel,
                    color: color, size: 26),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    valid
                        ? 'Firma válida'
                        : 'Firma INVÁLIDA',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _row(scheme, 'Algoritmo', v.algorithm ?? '—'),
            if (v.nistStandard != null)
              _row(scheme, 'Estándar NIST', v.nistStandard!),
            if (v.securityLevel != null)
              _row(scheme, 'Nivel de seguridad', v.securityLevel!),
            if (v.estimatedSecurityUntil != null)
              _row(scheme, 'Resistente hasta',
                  '≈ ${v.estimatedSecurityUntil}'),
            _row(scheme, 'Hash verificado',
                Formatters.hash(v.documentHash, length: 24)),
            if (v.verificationTimestamp != null)
              _row(scheme, 'Verificado',
                  Formatters.dateTime(v.verificationTimestamp)),
          ],
        ),
      ),
    );
  }

  Widget _row(ColorScheme scheme, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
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

extension on QgDocument {
  bool get quantumSafe => isSigned;
}
