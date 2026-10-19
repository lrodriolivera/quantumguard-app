import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/document_model.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/status_pill.dart';
import '../auth/auth_controller.dart';
import '../documents/documents_controller.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await ref.read(documentsProvider.notifier).refresh();
      if (mounted) setState(() => _loaded = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final docs = ref.watch(documentsProvider);
    final user = auth.user;
    final scheme = Theme.of(context).colorScheme;
    final name = user?.firstName.isNotEmpty == true
        ? user!.firstName
        : (user?.displayName ?? '');

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () async {
          setState(() => _loaded = false);
          await ref.read(documentsProvider.notifier).refresh();
          if (mounted) setState(() => _loaded = true);
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Hola, ${name.isNotEmpty ? name : 'usuario'}',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                            color: scheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Tu centro de firmas post-cuánticas',
                          style: TextStyle(
                            fontSize: 14,
                            color: scheme.onSurface.withValues(alpha: 0.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (user != null)
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: AppTheme.seed.withValues(alpha: 0.12),
                      child: Text(
                        Formatters.initials(user.displayName),
                        style: TextStyle(
                          color: AppTheme.seed,
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            _statsGrid(docs.stats, docs.isLoading && !_loaded),
            const SizedBox(height: 24),
            const SectionHeader(title: 'Acciones rápidas'),
            const SizedBox(height: 12),
            _quickActions(),
            const SizedBox(height: 26),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const SectionHeader(title: 'Documentos recientes'),
                if (docs.documents.isNotEmpty)
                  TextButton(
                    onPressed: () => context.go('/documents'),
                    child: const Text('Ver todos'),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            if (docs.documents.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: docs.error != null
                      ? Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.cloud_off,
                                size: 40, color: scheme.error),
                            const SizedBox(height: 12),
                            Text(
                              docs.error!,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color:
                                    scheme.onSurface.withValues(alpha: 0.6),
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton(
                              onPressed: () =>
                                  ref.read(documentsProvider.notifier).refresh(),
                              child: const Text('Reintentar'),
                            ),
                          ],
                        )
                      : Center(
                          child: Text(
                            docs.isLoading
                                ? 'Cargando documentos…'
                                : 'Aún no tienes documentos. Firma tu primero.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color:
                                  scheme.onSurface.withValues(alpha: 0.55),
                            ),
                          ),
                        ),
                ),
              )
            else
              ...docs.documents.take(5).map(
                    (doc) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _DocRow(
                        doc: doc,
                        onTap: () =>
                            context.go('/documents/${doc.id}'),
                      ),
                    ),
                  ),
          ],
        ),
      ),
    );
  }

  Widget _statsGrid(DocumentStats? stats, bool loading) {
    final s = stats ?? DocumentStats();
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: StatCardLite(
                label: 'Total',
                value: loading ? '—' : '${s.total}',
                icon: Icons.folder_outlined,
                color: AppTheme.seed,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: StatCardLite(
                label: 'Firmados',
                value: loading ? '—' : '${s.signed}',
                icon: Icons.draw,
                color: const Color(0xFF1B9E4B),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: StatCardLite(
                label: 'Pendientes',
                value: loading ? '—' : '${s.pending}',
                icon: Icons.schedule,
                color: const Color(0xFFC77800),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: StatCardLite(
                label: 'Firmas',
                value: loading ? '—' : '${s.totalSignatures}',
                icon: Icons.science,
                color: const Color(0xFF7C3AED),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _quickActions() {
    final actions = [
      (
        label: 'Firmar documento',
        sub: 'ML-DSA / SLH-DSA',
        icon: Icons.draw,
        color: AppTheme.seed,
        path: '/sign',
      ),
      (
        label: 'Verificar firma',
        sub: 'Validación instantánea',
        icon: Icons.verified_user,
        color: const Color(0xFF0E8A7B),
        path: '/verify',
      ),
      (
        label: 'KEM post-cuántico',
        sub: 'Intercambio de claves ML-KEM',
        icon: Icons.key,
        color: const Color(0xFF7C3AED),
        path: '/kem',
      ),
    ];
    return Column(
      children: [
        for (final a in actions)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _QuickAction(
              label: a.label,
              sub: a.sub,
              icon: a.icon,
              color: a.color,
              onTap: () => context.push(a.path),
            ),
          ),
      ],
    );
  }
}

class StatCardLite extends StatelessWidget {
  const StatCardLite({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = scheme.brightness == Brightness.dark;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: color.withValues(alpha: isDark ? 0.18 : 0.1),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, size: 19, color: color),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      color: scheme.onSurface,
                    ),
                  ),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 12,
                      color: scheme.onSurface.withValues(alpha: 0.55),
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
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.label,
    required this.sub,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String label;
  final String sub;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [color, color.withValues(alpha: 0.7)],
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: Colors.white, size: 23),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      sub,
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
    );
  }
}

class _DocRow extends StatelessWidget {
  const _DocRow({required this.doc, required this.onTap});

  final QgDocument doc;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final status = parseDocStatus(doc.status);
    return Card(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppTheme.seed.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  doc.isPdf
                      ? Icons.picture_as_pdf
                      : Icons.insert_drive_file,
                  color: AppTheme.seed,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      doc.filename,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${Formatters.bytes(doc.fileSize)} · '
                      '${Formatters.date(doc.createdAt)}',
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onSurface.withValues(alpha: 0.5),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusPill(status: status),
            ],
          ),
        ),
      ),
    );
  }
}
