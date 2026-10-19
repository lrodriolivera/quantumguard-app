import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/document_model.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/status_pill.dart';
import 'documents_controller.dart';

class DocumentsScreen extends ConsumerWidget {
  const DocumentsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(documentsProvider);
    final controller = ref.read(documentsProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Documentos (${state.total})',
          style: const TextStyle(fontSize: 20),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Firmar nuevo documento',
            onPressed: () => context.go('/sign'),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: Column(
              children: [
                TextField(
                  decoration: InputDecoration(
                    hintText: 'Buscar por nombre…',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    isDense: true,
                    suffixIcon: state.searchQuery.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () =>
                                controller.setQuery(''),
                          ),
                  ),
                  onChanged: controller.setQuery,
                ),
                const SizedBox(height: 12),
                _FilterChips(
                  selected: state.statusFilter,
                  onSelected: controller.setFilter,
                ),
              ],
            ),
          ),
          Expanded(
            child: _buildList(context, ref, state),
          ),
        ],
      ),
    );
  }

  Widget _buildList(
      BuildContext context, WidgetRef ref, DocumentsState state) {
    final hasData = state.documents.isNotEmpty;

    if (!hasData && state.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (!hasData && state.error != null) {
      final scheme = Theme.of(context).colorScheme;
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off, size: 48, color: Colors.redAccent),
              const SizedBox(height: 16),
              const Text(
                'No se pudieron cargar los documentos',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                state.error!,
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: scheme.onSurface.withValues(alpha: 0.6),
                    fontSize: 13),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () =>
                    ref.read(documentsProvider.notifier).refresh(),
                child: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      );
    }

    final docs = state.visibleDocuments;
    if (docs.isEmpty) {
      return EmptyState(
        icon: Icons.folder_outlined,
        title: state.searchQuery.isNotEmpty
            ? 'Sin resultados'
            : 'No hay documentos',
        message: state.searchQuery.isNotEmpty
            ? 'Ningún documento coincide con "${state.searchQuery}"'
            : 'Firma tu primer documento post-cuántico',
        action: state.searchQuery.isEmpty
            ? ElevatedButton(
                onPressed: () => context.go('/sign'),
                child: const Text('Firmar documento'),
              )
            : null,
      );
    }

    final list = NotificationListener<ScrollEndNotification>(
      onNotification: (notification) {
        if (notification.metrics.pixels >=
                notification.metrics.maxScrollExtent - 300 &&
            state.hasMore) {
          ref.read(documentsProvider.notifier).loadMore();
        }
        return false;
      },
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        itemCount: docs.length + (state.hasMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == docs.length) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          final doc = docs[index];
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _DocumentCard(
              doc: doc,
              onOpen: () => context.go('/documents/${doc.id}'),
              onDelete: () => _confirmDelete(ref, context, doc),
            ),
          );
        },
      ),
    );

    if (state.isLoading || state.isLoadingMore) {
      return Column(
        children: [
          const LinearProgressIndicator(minHeight: 3),
          Expanded(child: list),
        ],
      );
    }
    return list;
  }

  Future<void> _confirmDelete(
    WidgetRef ref,
    BuildContext context,
    QgDocument doc,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar documento'),
        content: Text(
          '¿Seguro que quieres eliminar "${doc.filename}"? '
          'Esta acción no se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              minimumSize: const Size(0, 44),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      final ok = await ref.read(documentsProvider.notifier).delete(doc.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(ok
                ? 'Documento eliminado'
                : 'No se pudo eliminar el documento'),
          ),
        );
      }
    }
  }
}

class _FilterChips extends StatelessWidget {
  const _FilterChips({required this.selected, required this.onSelected});

  final String? selected;
  final ValueChanged<String?> onSelected;

  static const _filters = [
    (null, 'Todos'),
    ('signed', 'Firmados'),
    ('uploaded', 'Pendientes'),
    ('verified', 'Verificados'),
  ];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (value, label) in _filters)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(label),
                selected: selected == value,
                onSelected: (_) =>
                    onSelected(selected == value ? null : value),
              ),
            ),
        ],
      ),
    );
  }
}

class _DocumentCard extends StatelessWidget {
  const _DocumentCard({
    required this.doc,
    required this.onOpen,
    required this.onDelete,
  });

  final QgDocument doc;
  final VoidCallback onOpen;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final status = parseDocStatus(doc.status);
    return Card(
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppTheme.seed.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  doc.isPdf ? Icons.picture_as_pdf : Icons.insert_drive_file,
                  color: AppTheme.seed,
                  size: 22,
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
                        fontSize: 14.5,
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
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        StatusPill(status: status),
                        if (doc.signaturesCount > 0) ...[
                          const SizedBox(width: 8),
                          Icon(Icons.science,
                              size: 13,
                              color: scheme.onSurface.withValues(alpha: 0.4)),
                          const SizedBox(width: 3),
                          Text(
                            '${doc.signaturesCount} firma(s)',
                            style: TextStyle(
                              fontSize: 11,
                              color:
                                  scheme.onSurface.withValues(alpha: 0.45),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              PopupMenuButton<String>(
                onSelected: (v) {
                  if (v == 'delete') onDelete();
                },
                icon: Icon(
                  Icons.more_vert,
                  color: scheme.onSurface.withValues(alpha: 0.4),
                ),
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(Icons.delete_outline,
                            color: Colors.red, size: 18),
                        SizedBox(width: 8),
                        Text('Eliminar'),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
