import '../../core/utils/parsing.dart';

class QgDocument {
  QgDocument({
    required this.id,
    this.userId,
    required this.filename,
    this.fileSize = 0,
    this.fileSizeFormatted,
    this.mimeType,
    this.fileHash,
    this.status = 'uploaded',
    this.isSigned = false,
    this.createdAt,
    this.updatedAt,
    this.signaturesCount = 0,
  });

  final String id;
  final String? userId;
  final String filename;
  final int fileSize;
  final String? fileSizeFormatted;
  final String? mimeType;
  final String? fileHash;
  final String status;
  final bool isSigned;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final int signaturesCount;

  bool get isPdf => mimeType == 'application/pdf';
  String get extension {
    final i = filename.lastIndexOf('.');
    return (i >= 0 && i < filename.length - 1)
        ? filename.substring(i + 1).toLowerCase()
        : '';
  }

  factory QgDocument.fromJson(Map<String, dynamic> json) {
    DateTime? parseDate(String? v) =>
        (v == null || v.isEmpty) ? null : DateTime.tryParse(v);
    return QgDocument(
      id: json['id'] as String? ?? '',
      userId: json['user_id'] as String?,
      filename: json['filename'] as String? ?? '',
      fileSize: intFromJson(json['file_size']) ?? 0,
      fileSizeFormatted: json['file_size_formatted'] as String?,
      mimeType: json['mime_type'] as String?,
      fileHash: json['file_hash'] as String?,
      status: json['status'] as String? ?? 'uploaded',
      isSigned: json['is_signed'] as bool? ?? false,
      createdAt: parseDate(json['created_at'] as String?),
      updatedAt: parseDate(json['updated_at'] as String?),
      signaturesCount: intFromJson(json['signatures_count']) ?? 0,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is QgDocument &&
          other.id == id &&
          other.filename == filename &&
          other.status == status &&
          other.fileSize == fileSize &&
          other.createdAt == createdAt;

  @override
  int get hashCode =>
      Object.hash(id, filename, status, fileSize, createdAt);
}

class DocumentStats {
  DocumentStats({
    this.total = 0,
    this.totalDocuments = 0,
    this.signedDocuments = 0,
    this.unsignedDocuments = 0,
    this.totalSignatures = 0,
    this.signed = 0,
    this.pending = 0,
    this.verified = 0,
  });

  final int total;
  final int totalDocuments;
  final int signedDocuments;
  final int unsignedDocuments;
  final int totalSignatures;
  final int signed;
  final int pending;
  final int verified;

  factory DocumentStats.fromJson(Map<String, dynamic> json) {
    final stats = json['stats'] as Map<String, dynamic>? ?? json;
    final byStatus = stats['byStatus'] as Map<String, dynamic>? ??
        <String, dynamic>{};
    int i(String k) => intFromJson(stats[k]) ?? 0;
    int b(String k) => intFromJson(byStatus[k]) ?? 0;
    return DocumentStats(
      total: i('total'),
      totalDocuments: i('total_documents'),
      signedDocuments: i('signed_documents'),
      unsignedDocuments: i('unsigned_documents'),
      totalSignatures: i('total_signatures'),
      signed: b('signed'),
      pending: b('pending'),
      verified: b('verified'),
    );
  }
}

class Pagination {
  const Pagination({
    required this.total,
    required this.page,
    required this.limit,
    required this.totalPages,
  });

  final int total;
  final int page;
  final int limit;
  final int totalPages;

  factory Pagination.fromJson(Map<String, dynamic> json) {
    int i(String k) => intFromJson(json[k]) ?? 0;
    return Pagination(
      total: i('total'),
      page: i('page'),
      limit: i('limit'),
      totalPages: i('total_pages') > 0 ? i('total_pages') : i('totalPages'),
    );
  }
}
