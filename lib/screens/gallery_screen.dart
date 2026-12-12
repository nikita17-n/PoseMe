import 'package:flutter/material.dart';

import '../models/photo_record.dart';
import '../services/gallery_service.dart';
import '../theme/app_theme.dart';
import '../widgets/bear_mascot.dart';
import '../widgets/pose_icons.dart';
import 'photo_preview_screen.dart';

/// The capture library. It shows the app-owned copies, so thumbnails remain
/// available even when the native Photos permission is denied.
class GalleryScreen extends StatefulWidget {
  final GalleryService gallery;
  final VoidCallback? onOpenCamera;

  const GalleryScreen({
    super.key,
    required this.gallery,
    this.onOpenCamera,
  });

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  @override
  void initState() {
    super.initState();
    if (!widget.gallery.loaded) {
      widget.gallery.load();
    }
  }

  Future<void> _open(PhotoRecord record) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PhotoPreviewScreen(
          record: record,
          gallery: widget.gallery,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.almondCream,
      appBar: AppBar(
        title: const Text('Your poses'),
        leading: IconButton(
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const PoseIcon(PoseIconType.back, size: 20),
        ),
      ),
      body: AnimatedBuilder(
        animation: widget.gallery,
        builder: (context, _) {
          final photos = widget.gallery.photos;
          if (!widget.gallery.loaded) {
            return const Center(
              child: CircularProgressIndicator(strokeWidth: 2.4),
            );
          }
          if (photos.isEmpty) {
            return _EmptyGallery(
              onOpenCamera: widget.onOpenCamera,
              error: widget.gallery.lastError,
            );
          }
          final savedCount = photos
              .where((photo) => photo.savedToGallery)
              .length;
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: Row(
                  children: [
                    Text(
                      '${photos.length} capture${photos.length == 1 ? '' : 's'}',
                      style: AppTextStyles.bodyStrong.copyWith(fontSize: 13),
                    ),
                    const Spacer(),
                    const PoseIcon(
                      PoseIconType.save,
                      size: 13,
                      color: AppColors.mutedBrown,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      savedCount == photos.length
                          ? 'also in Photos'
                          : savedCount == 0
                          ? 'saved in PoseMe'
                          : '$savedCount of ${photos.length} in Photos',
                      style: AppTextStyles.caption.copyWith(fontSize: 11),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        crossAxisSpacing: 7,
                        mainAxisSpacing: 7,
                        childAspectRatio: 0.74,
                      ),
                  itemCount: photos.length,
                  itemBuilder: (context, index) {
                    final record = photos[index];
                    return _PhotoTile(
                      record: record,
                      onTap: () => _open(record),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _PhotoTile extends StatelessWidget {
  final PhotoRecord record;
  final VoidCallback onTap;

  const _PhotoTile({required this.record, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Container(color: AppColors.blushPetal),
            if (record.exists)
              Image.file(
                record.file,
                fit: BoxFit.cover,
                filterQuality: FilterQuality.medium,
                errorBuilder: (_, _, _) => const Center(
                  child: PoseIcon(
                    PoseIconType.gallery,
                    size: 22,
                    color: AppColors.dustyRose,
                  ),
                ),
              )
            else
              const Center(
                child: PoseIcon(
                  PoseIconType.gallery,
                  size: 22,
                  color: AppColors.dustyRose,
                ),
              ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.35),
                    ],
                    stops: const [0.6, 1],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 6,
              right: 6,
              bottom: 6,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      record.poseName ?? 'PoseMe',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: AppTextStyles.fontFamily,
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                        color: AppColors.white,
                      ),
                    ),
                  ),
                  if (!record.savedToGallery)
                    const PoseIcon(
                      PoseIconType.cloud,
                      size: 10,
                      color: AppColors.white,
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

class _EmptyGallery extends StatelessWidget {
  final VoidCallback? onOpenCamera;
  final String? error;

  const _EmptyGallery({this.onOpenCamera, this.error});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const BearMascot(size: 168),
            if (error != null) ...[
              const SizedBox(height: 14),
              Text(
                error!,
                textAlign: TextAlign.center,
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.dustyRose,
                ),
              ),
            ],
            const SizedBox(height: 16),
            Text(
              'Your poses will live here',
              textAlign: TextAlign.center,
              style: AppTextStyles.heading.copyWith(fontSize: 21),
            ),
            const SizedBox(height: 8),
            Text(
              'Every capture is saved in full resolution with the pose and '
              'scene you used. The outline never appears in your photo.',
              textAlign: TextAlign.center,
              style: AppTextStyles.body,
            ),
            if (onOpenCamera != null) ...[
              const SizedBox(height: 22),
              GestureDetector(
                onTap: onOpenCamera,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 26,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.dustyRose,
                    borderRadius: BorderRadius.circular(
                      AppDimens.radiusButton,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const PoseIcon(
                        PoseIconType.camera,
                        size: 17,
                        color: AppColors.white,
                      ),
                      const SizedBox(width: 8),
                      Text('Open camera', style: AppTextStyles.button),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
