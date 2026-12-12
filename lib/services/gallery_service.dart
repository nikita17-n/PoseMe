import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:photo_manager/photo_manager.dart';

import '../models/photo_record.dart';

/// Owns the app's durable photo copy and index.
///
/// Captures are always written to the app's documents directory first, so the
/// gallery, preview and share sheet work even when the native Photos save is
/// denied. When permission is available, the same file is also inserted into
/// the system gallery through [PhotoManager].
class GalleryService extends ChangeNotifier {
  final List<PhotoRecord> _photos = [];
  Directory? _root;
  Directory? _capturesDir;
  File? _indexFile;
  bool _loaded = false;
  String? _lastError;

  List<PhotoRecord> get photos => List.unmodifiable(_photos);
  bool get loaded => _loaded;
  String? get lastError => _lastError;
  PhotoRecord? get latest => _photos.isEmpty ? null : _photos.first;

  int get count => _photos.length;

  Future<void> load() async {
    if (_loaded) return;
    try {
      final documents = await getApplicationDocumentsDirectory();
      _root = Directory(p.join(documents.path, 'pose_me'));
      _capturesDir = Directory(p.join(_root!.path, 'captures'));
      await _capturesDir!.create(recursive: true);
      _indexFile = File(p.join(_root!.path, 'captures.json'));

      if (await _indexFile!.exists()) {
        final raw = await _indexFile!.readAsString();
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          for (final item in decoded.whereType<Map>()) {
            final record = PhotoRecord.fromJson(item.cast<String, dynamic>());
            if (record.exists) {
              _photos.add(record);
            }
          }
        }
      }
      _photos.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      _loaded = true;
    } catch (error) {
      _lastError = 'Could not open the local gallery: $error';
      _loaded = true;
    }
    notifyListeners();
  }

  /// Copies a capture into the app library and optionally into the system
  /// gallery. The source file is removed after the copy succeeds.
  Future<PhotoRecord> importCapture(
    File source, {
    required bool mirror,
    required bool saveToGallery,
    String? poseName,
    String? sceneSummary,
    double? alignmentScore,
  }) async {
    await load();
    final dir = _capturesDir;
    if (dir == null) {
      throw StateError('Gallery is not ready');
    }

    final id = DateTime.now().microsecondsSinceEpoch.toString();
    final destination = File(p.join(dir.path, '$id.jpg'));
    try {
      final bytes = await source.readAsBytes();
      final processed = await compute(
        _processJpeg,
        _JpegRequest(bytes: bytes, mirror: mirror),
      );
      await destination.writeAsBytes(processed, flush: true);
    } catch (error) {
      // If the isolate failed for any reason, fall back to a plain copy.
      try {
        await source.copy(destination.path);
      } catch (_) {
        _lastError = 'Could not save the photo: $error';
        rethrow;
      }
    } finally {
      try {
        if (await source.exists()) await source.delete();
      } catch (_) {
        // The camera cache is cleaned up by the OS anyway.
      }
    }

    var record = PhotoRecord(
      id: id,
      path: destination.path,
      createdAt: DateTime.now(),
      savedToGallery: false,
      poseName: poseName,
      sceneSummary: sceneSummary,
      alignmentScore: alignmentScore,
    );

    if (saveToGallery) {
      record = await _saveToSystemGallery(record);
    }

    _photos.insert(0, record);
    await _persist();
    notifyListeners();
    return record;
  }

  Future<PhotoRecord> retryGallerySave(PhotoRecord record) async {
    final updated = await _saveToSystemGallery(record);
    final index = _photos.indexWhere((item) => item.id == record.id);
    if (index >= 0) {
      _photos[index] = updated;
      await _persist();
      notifyListeners();
    }
    return updated;
  }

  Future<PhotoRecord> _saveToSystemGallery(PhotoRecord record) async {
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) {
      return record.copyWith(
        savedToGallery: false,
        error: 'Gallery saving is available on Android and iOS.',
      );
    }
    try {
      final state = await PhotoManager.requestPermissionExtend(
        requestOption: const PermissionRequestOption(
          iosAccessLevel: IosAccessLevel.addOnly,
          androidPermission: AndroidPermission(
            type: RequestType.image,
            mediaLocation: false,
          ),
        ),
      );
      if (!state.hasAccess) {
        return record.copyWith(
          savedToGallery: false,
          error: 'Photo access was not granted. Your photo is safe in PoseMe.',
        );
      }
      final asset = await PhotoManager.editor.saveImageWithPath(
        record.path,
        title: p.basename(record.path),
        relativePath: 'PoseMe',
        creationDate: record.createdAt,
      );
      return record.copyWith(
        savedToGallery: true,
        assetId: asset.id,
        clearError: true,
      );
    } catch (error) {
      return record.copyWith(
        savedToGallery: false,
        error: 'Could not add to Photos: $error',
      );
    }
  }

  Future<void> delete(PhotoRecord record, {bool deleteFromSystem = false}) async {
    _photos.removeWhere((item) => item.id == record.id);
    try {
      final file = File(record.path);
      if (await file.exists()) await file.delete();
    } catch (_) {
      // The index is still updated even if the file was already gone.
    }
    if (deleteFromSystem &&
        record.assetId != null &&
        (Platform.isAndroid || Platform.isIOS)) {
      try {
        final asset = await AssetEntity.fromId(record.assetId!);
        if (asset != null) {
          await PhotoManager.editor.deleteWithIds([asset.id]);
        }
      } catch (_) {
        // Deleting from the system gallery can be blocked by the OS; the
        // app-owned copy is still removed.
      }
    }
    await _persist();
    notifyListeners();
  }

  Future<void> clearLocal() async {
    for (final record in List<PhotoRecord>.from(_photos)) {
      try {
        final file = File(record.path);
        if (await file.exists()) await file.delete();
      } catch (_) {}
    }
    _photos.clear();
    await _persist();
    notifyListeners();
  }

  Future<void> _persist() async {
    final file = _indexFile;
    if (file == null) return;
    try {
      await file.parent.create(recursive: true);
      await file.writeAsString(
        jsonEncode([for (final photo in _photos) photo.toJson()]),
        flush: true,
      );
    } catch (error) {
      _lastError = 'Could not update the gallery index: $error';
    }
  }

  Future<int> localBytes() async {
    var total = 0;
    for (final photo in _photos) {
      try {
        if (await photo.file.exists()) total += await photo.file.length();
      } catch (_) {}
    }
    return total;
  }
}

class _JpegRequest {
  final Uint8List bytes;
  final bool mirror;

  const _JpegRequest({required this.bytes, required this.mirror});
}

/// Runs in a background isolate on mobile.
Uint8List _processJpeg(_JpegRequest request) {
  final decoded = img.decodeImage(request.bytes);
  if (decoded == null) return request.bytes;
  var output = img.bakeOrientation(decoded);
  if (request.mirror) {
    output = img.flipHorizontal(output);
  }
  // Keep files social-share friendly but not enormous.
  const maxEdge = 2400;
  final longEdge = output.width > output.height ? output.width : output.height;
  if (longEdge > maxEdge) {
    final scale = maxEdge / longEdge;
    output = img.copyResize(
      output,
      width: (output.width * scale).round(),
      height: (output.height * scale).round(),
      interpolation: img.Interpolation.average,
    );
  }
  return Uint8List.fromList(img.encodeJpg(output, quality: 92));
}
