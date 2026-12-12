import 'package:flutter/material.dart';

import '../models/pose_library.dart';
import '../models/scene_analysis.dart';
import '../models/target_pose.dart';
import '../services/recommendation_service.dart';
import '../theme/app_theme.dart';
import '../widgets/glass_panel.dart';
import '../widgets/pose_icons.dart';
import '../widgets/pose_silhouette.dart';

/// A full-height pose browser with scene-ranked suggestions, search and
/// category filters. It returns the chosen [TargetPose] to the camera.
class PosePickerSheet extends StatefulWidget {
  final SceneAnalysis scene;
  final String? currentPoseId;

  const PosePickerSheet({
    super.key,
    required this.scene,
    this.currentPoseId,
  });

  static Future<TargetPose?> show(
    BuildContext context, {
    required SceneAnalysis scene,
    String? currentPoseId,
  }) {
    return showModalBottomSheet<TargetPose>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.almondCream,
      builder: (_) => PosePickerSheet(
        scene: scene,
        currentPoseId: currentPoseId,
      ),
    );
  }

  @override
  State<PosePickerSheet> createState() => _PosePickerSheetState();
}

class _PosePickerSheetState extends State<PosePickerSheet> {
  final TextEditingController _search = TextEditingController();
  final RecommendationService _recommendations = const RecommendationService();
  String _category = 'All';
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<PoseRecommendation> get _ranked => _recommendations.recommend(
    scene: widget.scene,
    currentPoseId: widget.currentPoseId,
    limit: PoseLibrary.poses.length,
  );

  List<TargetPose> get _visible {
    var poses = _query.trim().isEmpty
        ? _ranked.map((item) => item.pose).toList(growable: false)
        : PoseLibrary.search(_query);
    if (_category != 'All') {
      poses = poses
          .where((pose) => pose.category == _category)
          .toList(growable: false);
    }
    return poses;
  }

  String? _reasonFor(TargetPose pose) {
    for (final recommendation in _ranked) {
      if (recommendation.pose.id == pose.id) return recommendation.reason;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visible;
    final rankedIds = _ranked.take(3).map((item) => item.pose.id).toSet();
    final showSuggestions = _query.trim().isEmpty && _category == 'All';
    return Column(
      children: [
        const SizedBox(height: 10),
        Container(
          width: 42,
          height: 4,
          decoration: BoxDecoration(
            color: AppColors.creamDeep,
            borderRadius: BorderRadius.circular(99),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 12, 0),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Choose your pose', style: AppTextStyles.heading),
                    const SizedBox(height: 2),
                    Text(
                      'Ranked for what the camera can see',
                      style: AppTextStyles.caption,
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: () => Navigator.of(context).pop(),
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.hairline),
                  ),
                  child: const Center(
                    child: PoseIcon(
                      PoseIconType.close,
                      size: 16,
                      color: AppColors.text,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: GlassPanel(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            tint: AppColors.blushPetal.withValues(alpha: 0.5),
            child: Row(
              children: [
                const PoseIcon(
                  PoseIconType.scene,
                  size: 15,
                  color: AppColors.dustyRose,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.scene.summary,
                    style: AppTextStyles.bodyStrong.copyWith(fontSize: 12.5),
                  ),
                ),
                Text(
                  widget.scene.poseMood,
                  style: AppTextStyles.caption.copyWith(
                    fontSize: 11,
                    color: AppColors.roseDeep,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: TextField(
            controller: _search,
            onChanged: (value) => setState(() => _query = value),
            style: AppTextStyles.bodyStrong,
            decoration: InputDecoration(
              hintText: 'Search poses, moods or scenes',
              hintStyle: AppTextStyles.body.copyWith(fontSize: 13),
              prefixIcon: const Padding(
                padding: EdgeInsets.only(left: 14, right: 10),
                child: PoseIcon(
                  PoseIconType.search,
                  size: 18,
                  color: AppColors.mutedBrown,
                ),
              ),
              prefixIconConstraints: const BoxConstraints(),
              filled: true,
              fillColor: AppColors.white,
              contentPadding: const EdgeInsets.symmetric(vertical: 13),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: AppColors.hairline),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: AppColors.hairline),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(
                  color: AppColors.dustyRose,
                  width: 1.4,
                ),
              ),
            ),
          ),
        ),
        SizedBox(
          height: 46,
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
            scrollDirection: Axis.horizontal,
            itemCount: PoseLibrary.categories.length,
            separatorBuilder: (_, _) => const SizedBox(width: 7),
            itemBuilder: (context, index) {
              final category = PoseLibrary.categories[index];
              final selected = category == _category;
              return GestureDetector(
                onTap: () => setState(() => _category = category),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected ? AppColors.espressoBrown : AppColors.white,
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(
                      color: selected
                          ? AppColors.espressoBrown
                          : AppColors.hairline,
                    ),
                  ),
                  child: Text(
                    category,
                    style: TextStyle(
                      fontFamily: AppTextStyles.fontFamily,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: selected ? AppColors.almondCream : AppColors.text,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        Expanded(
          child: visible.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const PoseIcon(
                        PoseIconType.search,
                        size: 34,
                        color: AppColors.creamDeep,
                      ),
                      const SizedBox(height: 12),
                      Text('No poses match that search', style: AppTextStyles.body),
                    ],
                  ),
                )
              : GridView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        childAspectRatio: 0.72,
                      ),
                  itemCount: visible.length,
                  itemBuilder: (context, index) {
                    final pose = visible[index];
                    final suggested =
                        showSuggestions && rankedIds.contains(pose.id);
                    return _PoseTile(
                      pose: pose,
                      selected: pose.id == widget.currentPoseId,
                      suggested: suggested,
                      reason: showSuggestions ? _reasonFor(pose) : null,
                      onTap: () => Navigator.of(context).pop(pose),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _PoseTile extends StatefulWidget {
  final TargetPose pose;
  final bool selected;
  final bool suggested;
  final String? reason;
  final VoidCallback onTap;

  const _PoseTile({
    required this.pose,
    required this.selected,
    required this.suggested,
    required this.onTap,
    this.reason,
  });

  @override
  State<_PoseTile> createState() => _PoseTileState();
}

class _PoseTileState extends State<_PoseTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final pose = widget.pose;
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1,
        duration: const Duration(milliseconds: 130),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: widget.selected ? AppColors.dustyRose : AppColors.hairline,
              width: widget.selected ? 1.6 : 1,
            ),
            boxShadow: const [
              BoxShadow(
                color: AppColors.cardShadow,
                blurRadius: 12,
                offset: Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
                        child: PoseThumbnail(
                          pose: pose,
                          selected: widget.selected,
                        ),
                      ),
                    ),
                    if (widget.suggested)
                      Positioned(
                        top: 8,
                        left: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.dustyRose,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: const Text(
                            'FOR THIS SCENE',
                            style: TextStyle(
                              fontFamily: AppTextStyles.fontFamily,
                              fontSize: 7.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                              color: AppColors.white,
                            ),
                          ),
                        ),
                      ),
                    if (widget.selected)
                      Positioned(
                        top: 8,
                        right: 8,
                        child: Container(
                          width: 22,
                          height: 22,
                          decoration: const BoxDecoration(
                            color: AppColors.dustyRose,
                            shape: BoxShape.circle,
                          ),
                          child: const Center(
                            child: PoseIcon(
                              PoseIconType.check,
                              size: 12,
                              color: AppColors.white,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      pose.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodyStrong.copyWith(fontSize: 13.5),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.reason ?? pose.mood,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption.copyWith(
                        fontSize: 10.5,
                        height: 1.25,
                        color: widget.suggested
                            ? AppColors.roseDeep
                            : AppColors.mutedBrown,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
