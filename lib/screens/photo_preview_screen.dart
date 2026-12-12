import 'dart:io';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../models/photo_record.dart';
import '../services/gallery_service.dart';
import '../theme/app_theme.dart';
import '../widgets/glass_panel.dart';
import '../widgets/pose_icons.dart';

/// Full-screen photo viewer for captures made with PoseMe.
class PhotoPreviewScreen extends StatefulWidget {
  final PhotoRecord record;
  final GalleryService gallery;

  const PhotoPreviewScreen({
    super.key,
    required this.record,
    required this.gallery,
  });

  @override
  State<PhotoPreviewScreen> createState() => _PhotoPreviewScreenState();
}

class _PhotoPreviewScreenState extends State<PhotoPreviewScreen> {
  late PhotoRecord _record = widget.record;
  bool _busy = false;

  Future<void> _saveToGallery() async {
    setState(() => _busy = true);
    final updated = await widget.gallery.retryGallerySave(_record);
    if (!mounted) return;
    setState(() {
      _record = updated;
      _busy = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          updated.savedToGallery
              ? 'Saved to your Photos app.'
              : updated.error ?? 'Could not save to Photos.',
        ),
      ),
    );
  }

  Future<void> _share() async {
    if (!_record.exists) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This photo file is no longer available.')),
      );
      return;
    }
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(_record.path)],
          text: 'My PoseMe photo',
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not share this photo: $error')),
      );
    }
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this photo?'),
        content: Text(
          _record.savedToGallery
              ? 'The copy saved in your Photos app will be removed too.'
              : 'This photo will be removed from PoseMe.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _busy = true);
    await widget.gallery.delete(
      _record,
      deleteFromSystem: _record.savedToGallery,
    );
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final file = File(_record.path);
    return Scaffold(
      backgroundColor: AppColors.espressoBrown,
      body: Stack(
        children: [
          Positioned.fill(
            child: _record.exists
                ? Image.file(
                    file,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                    errorBuilder: (_, _, _) => const Center(
                      child: Text(
                        'This photo could not be loaded.',
                        style: TextStyle(color: AppColors.almondCream),
                      ),
                    ),
                  )
                : const Center(
                    child: Text(
                      'This photo file is no longer available.',
                      style: TextStyle(color: AppColors.almondCream),
                    ),
                  ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.45),
                      Colors.transparent,
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.62),
                    ],
                    stops: const [0, 0.22, 0.58, 1],
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  child: Row(
                    children: [
                      _RoundButton(
                        icon: PoseIconType.close,
                        onTap: () => Navigator.of(context).pop(),
                      ),
                      const Spacer(),
                      if (_busy)
                        const Padding(
                          padding: EdgeInsets.all(10),
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.white,
                            ),
                          ),
                        )
                      else
                        _RoundButton(
                          icon: PoseIconType.trash,
                          onTap: _delete,
                        ),
                    ],
                  ),
                ),
                const Spacer(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
                  child: GlassPanel.dark(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                    radius: 24,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _record.poseName ?? 'PoseMe capture',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontFamily: AppTextStyles.fontFamily,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.white,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    [
                                      _formatDate(_record.createdAt),
                                      if (_record.sceneSummary != null)
                                        _record.sceneSummary!,
                                    ].join(' · '),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: AppTextStyles.fontFamily,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w400,
                                      color: AppColors.white.withValues(
                                        alpha: 0.72,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (_record.alignmentScore != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.blushPetal.withValues(
                                    alpha: 0.24,
                                  ),
                                  borderRadius: BorderRadius.circular(99),
                                  border: Border.all(
                                    color: AppColors.white.withValues(
                                      alpha: 0.28,
                                    ),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const PoseIcon(
                                      PoseIconType.check,
                                      size: 12,
                                      color: AppColors.blushPetal,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      '${(_record.alignmentScore! * 100).round()}% aligned',
                                      style: const TextStyle(
                                        fontFamily: AppTextStyles.fontFamily,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.blushPetal,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: _SheetButton(
                                icon: PoseIconType.share,
                                label: 'Share',
                                onTap: _share,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _record.savedToGallery
                                  ? _SheetButton(
                                      icon: PoseIconType.check,
                                      label: 'Saved to Photos',
                                      onTap: null,
                                    )
                                  : _SheetButton(
                                      icon: PoseIconType.save,
                                      label: 'Save to Photos',
                                      onTap: _busy ? null : _saveToGallery,
                                    ),
                            ),
                          ],
                        ),
                        if (!_record.savedToGallery &&
                            _record.error != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            _record.error!,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: AppTextStyles.fontFamily,
                              fontSize: 10.5,
                              color: AppColors.blushPetal.withValues(alpha: 0.9),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }
}

class _RoundButton extends StatelessWidget {
  final PoseIconType icon;
  final VoidCallback onTap;

  const _RoundButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.28),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
        ),
        child: Center(
          child: PoseIcon(icon, size: 19, color: AppColors.white),
        ),
      ),
    );
  }
}

class _SheetButton extends StatelessWidget {
  final PoseIconType icon;
  final String label;
  final VoidCallback? onTap;

  const _SheetButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: enabled
              ? AppColors.white.withValues(alpha: 0.16)
              : AppColors.white.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.white.withValues(alpha: 0.18)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            PoseIcon(
              icon,
              size: 15,
              color: enabled
                  ? AppColors.white
                  : AppColors.white.withValues(alpha: 0.55),
            ),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: AppTextStyles.fontFamily,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: enabled
                      ? AppColors.white
                      : AppColors.white.withValues(alpha: 0.55),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
