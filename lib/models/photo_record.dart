import 'dart:io';

/// A photo captured with PoseMe.
///
/// [path] always points at the app's own copy so the recent-photo thumbnail and
/// gallery remain usable even when the native Photos save is denied or fails.
class PhotoRecord {
  final String id;
  final String path;
  final String? assetId;
  final DateTime createdAt;
  final bool savedToGallery;
  final bool temporary;
  final String? error;
  final String? poseName;
  final String? sceneSummary;
  final double? alignmentScore;

  const PhotoRecord({
    required this.id,
    required this.path,
    required this.createdAt,
    required this.savedToGallery,
    this.assetId,
    this.temporary = false,
    this.error,
    this.poseName,
    this.sceneSummary,
    this.alignmentScore,
  });

  File get file => File(path);

  bool get exists => File(path).existsSync();

  PhotoRecord copyWith({
    String? id,
    String? path,
    String? assetId,
    DateTime? createdAt,
    bool? savedToGallery,
    bool? temporary,
    String? error,
    bool clearError = false,
    String? poseName,
    String? sceneSummary,
    double? alignmentScore,
  }) {
    return PhotoRecord(
      id: id ?? this.id,
      path: path ?? this.path,
      assetId: assetId ?? this.assetId,
      createdAt: createdAt ?? this.createdAt,
      savedToGallery: savedToGallery ?? this.savedToGallery,
      temporary: temporary ?? this.temporary,
      error: clearError ? null : (error ?? this.error),
      poseName: poseName ?? this.poseName,
      sceneSummary: sceneSummary ?? this.sceneSummary,
      alignmentScore: alignmentScore ?? this.alignmentScore,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'path': path,
    'assetId': assetId,
    'createdAt': createdAt.toIso8601String(),
    'savedToGallery': savedToGallery,
    'temporary': temporary,
    'error': error,
    'poseName': poseName,
    'sceneSummary': sceneSummary,
    'alignmentScore': alignmentScore,
  };

  factory PhotoRecord.fromJson(Map<String, dynamic> json) => PhotoRecord(
    id: json['id'] as String,
    path: json['path'] as String,
    assetId: json['assetId'] as String?,
    createdAt:
        DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
    savedToGallery: json['savedToGallery'] as bool? ?? false,
    temporary: json['temporary'] as bool? ?? false,
    error: json['error'] as String?,
    poseName: json['poseName'] as String?,
    sceneSummary: json['sceneSummary'] as String?,
    alignmentScore: (json['alignmentScore'] as num?)?.toDouble(),
  );
}
