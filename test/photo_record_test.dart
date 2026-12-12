import 'package:flutter_test/flutter_test.dart';
import 'package:poseme/models/photo_record.dart';

void main() {
  group('PhotoRecord', () {
    final created = DateTime.utc(2026, 5, 1, 12, 30);

    test('round-trips through JSON', () {
      final record = PhotoRecord(
        id: 'photo-1',
        path: 'C:/photos/photo-1.jpg',
        assetId: 'asset-9',
        createdAt: created,
        savedToGallery: true,
        poseName: 'Soft Stand',
        sceneSummary: 'Café corner · Warm window light',
        alignmentScore: 0.92,
      );

      final restored = PhotoRecord.fromJson(record.toJson());

      expect(restored.id, record.id);
      expect(restored.path, record.path);
      expect(restored.assetId, record.assetId);
      expect(restored.createdAt, record.createdAt);
      expect(restored.savedToGallery, isTrue);
      expect(restored.poseName, record.poseName);
      expect(restored.sceneSummary, record.sceneSummary);
      expect(restored.alignmentScore, 0.92);
      expect(restored.error, isNull);
    });

    test('fromJson tolerates missing optional fields', () {
      final restored = PhotoRecord.fromJson({
        'id': 'photo-2',
        'path': 'C:/photos/photo-2.jpg',
      });

      expect(restored.id, 'photo-2');
      expect(restored.savedToGallery, isFalse);
      expect(restored.temporary, isFalse);
      expect(restored.assetId, isNull);
      expect(restored.createdAt, isA<DateTime>());
    });

    test('copyWith preserves values and can clear an error', () {
      final record = PhotoRecord(
        id: 'photo-3',
        path: 'C:/photos/photo-3.jpg',
        createdAt: created,
        savedToGallery: false,
        error: 'Could not save',
      );

      final fixed = record.copyWith(savedToGallery: true, clearError: true);

      expect(fixed.id, record.id);
      expect(fixed.path, record.path);
      expect(fixed.createdAt, record.createdAt);
      expect(fixed.savedToGallery, isTrue);
      expect(fixed.error, isNull);
    });
  });
}
