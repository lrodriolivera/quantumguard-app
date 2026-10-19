import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/document_model.dart';
import '../../data/providers/providers.dart';

class DocumentsState {
  const DocumentsState({
    this.documents = const [],
    this.stats,
    this.page = 1,
    this.totalPages = 1,
    this.total = 0,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.error,
    this.searchQuery = '',
    this.statusFilter,
  });

  final List<QgDocument> documents;
  final DocumentStats? stats;
  final int page;
  final int totalPages;
  final int total;
  final bool isLoading;
  final bool isLoadingMore;
  final String? error;
  final String searchQuery;
  final String? statusFilter;

  bool get hasMore => page < totalPages;

  List<QgDocument> get visibleDocuments {
    final query = searchQuery.trim().toLowerCase();
    if (query.isEmpty) return documents;
    return documents
        .where((d) => d.filename.toLowerCase().contains(query))
        .toList();
  }

  DocumentsState copyWith({
    List<QgDocument>? documents,
    DocumentStats? stats,
    bool clearStats = false,
    int? page,
    int? totalPages,
    int? total,
    bool? isLoading,
    bool? isLoadingMore,
    String? error,
    bool clearError = false,
    String? searchQuery,
    String? statusFilter,
    bool clearFilter = false,
  }) =>
      DocumentsState(
        documents: documents ?? this.documents,
        stats: clearStats ? null : (stats ?? this.stats),
        page: page ?? this.page,
        totalPages: totalPages ?? this.totalPages,
        total: total ?? this.total,
        isLoading: isLoading ?? this.isLoading,
        isLoadingMore: isLoadingMore ?? this.isLoadingMore,
        error: clearError ? null : (error ?? this.error),
        searchQuery: searchQuery ?? this.searchQuery,
        statusFilter:
            clearFilter ? null : (statusFilter ?? this.statusFilter),
      );
}

class DocumentsController extends Notifier<DocumentsState> {
  @override
  DocumentsState build() => const DocumentsState();

  Future<void> load({bool append = false}) async {
    final page = append ? (state.page + 1) : 1;
    state = state.copyWith(
      isLoading: !append,
      isLoadingMore: append,
      clearError: true,
    );
    try {
      final result = await ref.read(documentRepositoryProvider).list(
            page: page,
            limit: 10,
            status: state.statusFilter,
          );
      state = state.copyWith(
        documents:
            append ? [...state.documents, ...result.documents] : result.documents,
        page: result.pagination.page,
        totalPages: result.pagination.totalPages,
        total: result.pagination.total,
        isLoading: false,
        isLoadingMore: false,
      );
      if (!append) {
        try {
          final stats = await ref.read(documentRepositoryProvider).stats();
          state = state.copyWith(stats: stats);
        } catch (_) {}
      }
    } catch (e) {
      state = state.copyWith(
        error: e.toString(),
        isLoading: false,
        isLoadingMore: false,
      );
    }
  }

  Future<void> loadMore() async {
    if (!state.hasMore || state.isLoadingMore || state.isLoading) return;
    await load(append: true);
  }

  Future<void> refresh() => load();

  void setFilter(String? status) {
    if (state.statusFilter == status) return;
    state = state.copyWith(statusFilter: status, clearFilter: status == null);
    load();
  }

  void setQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  Future<bool> delete(String id) async {
    try {
      await ref.read(documentRepositoryProvider).delete(id);
      state = state.copyWith(
        documents: state.documents.where((d) => d.id != id).toList(),
      );
      return true;
    } catch (_) {
      return false;
    }
  }
}

final documentsProvider =
    NotifierProvider<DocumentsController, DocumentsState>(
  DocumentsController.new,
);
