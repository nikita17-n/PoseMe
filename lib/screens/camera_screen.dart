import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:google_mlkit_image_labeling/google_mlkit_image_labeling.dart'
    show InputImage;

import '../models/alignment.dart';
import '../models/live_pose.dart';
import '../models/pose_library.dart';
import '../models/scene_analysis.dart';
import '../models/target_pose.dart';
import '../services/alignment_engine.dart';
import '../services/camera_frame_converter.dart';
import '../services/camera_pose_tracker.dart';
import '../services/frame_stats_service.dart';
import '../services/gallery_service.dart';
import '../services/scene_analysis_service.dart';
import '../services/settings_service.dart';
import '../services/voice_guidance_service.dart';
import '../theme/app_theme.dart';
import '../widgets/bear_mascot.dart';
import '../widgets/glass_panel.dart';
import '../widgets/live_pose_overlay.dart';
import '../widgets/pose_icons.dart';
import '../widgets/pose_silhouette.dart';
import 'gallery_screen.dart';
import 'photo_preview_screen.dart';
import 'pose_picker_sheet.dart';
import 'settings_screen.dart';

/// The camera-first home of PoseMe.
///
/// Everything the user sees in the viewfinder is real: the camera preview,
/// ML Kit pose joints, the alignment instruction and the lighting readout.
/// Only the target outline is synthetic — it is the pose the user is trying to
/// match, drawn from a validated forward-kinematics rig.
class CameraScreen extends StatefulWidget {
  final SettingsService settings;
  final GalleryService gallery;

  const CameraScreen({
    super.key,
    required this.settings,
    required this.gallery,
  });

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen>
    with WidgetsBindingObserver {
  final CameraPoseTracker _tracker = CameraPoseTracker();
  final SceneLabeler _sceneLabeler = SceneLabeler();
  final CloudSceneService _cloud = CloudSceneService();
  final AlignmentEngine _alignmentEngine = const AlignmentEngine();
  final VoiceGuidanceService _voice = VoiceGuidanceService();

  CameraController? _controller;
  List<CameraDescription> _cameras = const [];
  CameraDescription? _camera;

  bool _initializing = true;
  bool _disposed = false;
  bool _frameBusy = false;
  bool _sceneBusy = false;
  bool _capturing = false;
  bool _refiningScene = false;
  String? _error;

  Size _viewSize = Size.zero;
  FrameStats _stats = FrameStats.neutral();
  SceneAnalysis? _scene;
  LivePose? _livePose;
  AlignmentResult _alignment = AlignmentResult.empty();
  TargetPose _pose = PoseLibrary.defaultPose;

  DateTime _lastStatsAt = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastSceneTryAt = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime? _readySince;
  SceneKind? _announcedScene;

  FlashMode _flashMode = FlashMode.off;
  double _zoom = 1;
  double _minZoom = 1;
  double _maxZoom = 1;
  double _exposure = 0;
  double _minExposure = 0;
  double _maxExposure = 0;
  Offset? _focusPoint;
  Timer? _focusTimer;
  int? _countdown;
  bool _shutterFlash = false;

  AlignmentStage _lastStage = AlignmentStage.noPerson;
  String _lastInstruction = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.settings.addListener(_onSettingsChanged);
    widget.gallery.addListener(_onGalleryChanged);
    _voice.setEnabled(widget.settings.voiceGuidance);
    final lastId = widget.settings.lastPoseId;
    if (lastId != null) {
      _pose = PoseLibrary.byId(lastId) ?? PoseLibrary.defaultPose;
    }
    if (!widget.gallery.loaded) {
      widget.gallery.load();
    }
    unawaited(_initialize());
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    widget.settings.removeListener(_onSettingsChanged);
    widget.gallery.removeListener(_onGalleryChanged);
    _focusTimer?.cancel();
    unawaited(_shutdown());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (_controller == null && !_initializing && !_disposed) {
        unawaited(_initialize());
      }
    } else if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      unawaited(_releaseCamera());
    }
  }

  void _onSettingsChanged() {
    _voice.setEnabled(widget.settings.voiceGuidance);
    if (mounted) setState(() {});
  }

  void _onGalleryChanged() {
    if (mounted) setState(() {});
  }

  // ----------------------------- camera lifecycle -------------------------

  Future<void> _initialize() async {
    if (_initializing && _controller != null) return;
    setState(() {
      _initializing = true;
      _error = null;
    });
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        throw CameraException('noCamera', 'No camera is available.');
      }
      _cameras = cameras;
      final preferFront = widget.settings.preferFrontCamera;
      final desired = cameras.firstWhere(
        (camera) =>
            camera.lensDirection ==
            (preferFront
                ? CameraLensDirection.front
                : CameraLensDirection.back),
        orElse: () => cameras.first,
      );
      await _startCamera(desired);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _error = _friendlyCameraError(error);
      });
    }
  }

  Future<void> _startCamera(CameraDescription description) async {
    final previous = _controller;
    _controller = null;
    if (previous != null) {
      try {
        if (previous.value.isStreamingImages) {
          await previous.stopImageStream();
        }
      } catch (_) {}
      try {
        await previous.dispose();
      } catch (_) {}
    }

    final controller = CameraController(
      description,
      ResolutionPreset.high,
      enableAudio: false,
      imageFormatGroup: Platform.isIOS
          ? ImageFormatGroup.bgra8888
          : ImageFormatGroup.yuv420,
    );

    try {
      await controller.initialize();
      _camera = description;
      _controller = controller;
      _tracker.reset();
      _zoom = 1;
      _exposure = 0;

      try {
        _minZoom = await controller.getMinZoomLevel();
        _maxZoom = await controller.getMaxZoomLevel();
        _zoom = _zoom.clamp(_minZoom, math.max(_minZoom, _maxZoom));
        await controller.setZoomLevel(_zoom);
      } catch (_) {
        _minZoom = 1;
        _maxZoom = 1;
      }
      try {
        final range = await Future.wait([
          controller.getMinExposureOffset(),
          controller.getMaxExposureOffset(),
        ]);
        _minExposure = range[0];
        _maxExposure = range[1];
      } catch (_) {
        _minExposure = 0;
        _maxExposure = 0;
      }
      try {
        await controller.setFlashMode(_flashMode);
      } catch (_) {
        _flashMode = FlashMode.off;
      }

      if (controller.supportsImageStreaming()) {
        await controller.startImageStream(_onFrame);
      }

      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _initializing = false;
        _error = null;
      });
      final scene = _scene;
      if (scene != null) {
        unawaited(_voice.announceScene(scene.summary));
      } else {
        unawaited(_voice.announcePose(_pose.name));
      }
    } on CameraException catch (error) {
      try {
        await controller.dispose();
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _controller = null;
        _initializing = false;
        _error = error.description ?? error.code;
      });
    } catch (error) {
      try {
        await controller.dispose();
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _controller = null;
        _initializing = false;
        _error = 'Could not start the camera: $error';
      });
    }
  }

  Future<void> _releaseCamera() async {
    final controller = _controller;
    _controller = null;
    _livePose = null;
    if (controller != null) {
      try {
        if (controller.value.isStreamingImages) {
          await controller.stopImageStream();
        }
      } catch (_) {}
      try {
        await controller.dispose();
      } catch (_) {}
    }
    if (mounted) {
      setState(() {
        _initializing = false;
      });
    }
  }

  Future<void> _shutdown() async {
    await _pauseStream();
    final controller = _controller;
    _controller = null;
    try {
      await controller?.dispose();
    } catch (_) {}
    await _tracker.dispose();
    await _sceneLabeler.dispose();
    await _voice.dispose();
  }

  Future<void> _pauseStream() async {
    final controller = _controller;
    if (controller == null) return;
    try {
      if (controller.value.isStreamingImages) {
        await controller.stopImageStream();
      }
    } catch (_) {}
  }

  Future<void> _resumeStream() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    try {
      if (!controller.value.isStreamingImages &&
          controller.supportsImageStreaming()) {
        await controller.startImageStream(_onFrame);
      }
    } catch (_) {}
  }

  String _friendlyCameraError(Object error) {
    if (error is CameraException) {
      switch (error.code) {
        case 'CameraAccessDenied':
        case 'CameraAccessDeniedWithoutPrompt':
        case 'CameraAccessRestricted':
          return 'Camera access is required to use PoseMe. Enable it in '
              'Settings and try again.';
        case 'noCamera':
          return 'This device does not have a usable camera.';
      }
      return error.description ?? error.code;
    }
    return 'The camera could not start: $error';
  }

  // -------------------------------- frames --------------------------------

  void _onFrame(CameraImage image) {
    if (_disposed || _controller == null) return;
    final now = DateTime.now();

    if (now.difference(_lastStatsAt) > const Duration(milliseconds: 350)) {
      _lastStatsAt = now;
      final stats = FrameStatsService.fromCameraImage(image);
      _stats = stats;
      final scene = _scene;
      if (scene != null && scene.lighting != stats.lightingLabel) {
        _scene = SceneAnalysisService.withStats(scene, stats);
        if (mounted) setState(() {});
      }
    }

    if (_frameBusy) return;
    _frameBusy = true;
    unawaited(_processFrame(image, now));
  }

  Future<void> _processFrame(CameraImage image, DateTime now) async {
    final camera = _camera;
    final controller = _controller;
    try {
      if (camera == null ||
          controller == null ||
          !controller.value.isInitialized ||
          _viewSize.isEmpty) {
        return;
      }

      InputImage? sceneInput;
      if (!_sceneBusy &&
          now.difference(_lastSceneTryAt) > const Duration(seconds: 2, milliseconds: 400)) {
        _lastSceneTryAt = now;
        sceneInput = CameraFrameConverter.toInputImage(
          image: image,
          camera: camera,
          deviceOrientation: controller.value.deviceOrientation,
        );
      }

      final live = await _tracker.processFrame(
        image: image,
        camera: camera,
        deviceOrientation: controller.value.deviceOrientation,
        viewSize: _viewSize,
      );
      if (!mounted || _disposed) return;

      final frame = _buildTargetFrame(_viewSize);
      final result = _alignmentEngine.evaluate(
        live: live,
        target: frame,
        previous: _alignment,
        sensitivity: widget.settings.sensitivity,
      );
      _livePose = live;
      _alignment = result;
      _handleGuidance(result);
      if (mounted) setState(() {});

      if (sceneInput != null) {
        unawaited(_analyzeScene(sceneInput));
      }
    } finally {
      _frameBusy = false;
    }
  }

  Future<void> _analyzeScene(InputImage input) async {
    _sceneBusy = true;
    try {
      final labels = await _sceneLabeler.labelsFor(input);
      if (!mounted || _disposed) return;
      final analysis = labels == null
          ? SceneAnalysisService.lightingOnly(_stats)
          : SceneAnalysisService.fromLabels(labels: labels, stats: _stats);
      final changedKind = _announcedScene != analysis.kind;
      setState(() {
        _scene = analysis;
      });
      if (changedKind) {
        _announcedScene = analysis.kind;
        if (widget.settings.voiceGuidance) {
          unawaited(_voice.announceScene(analysis.summary));
        }
      }
    } finally {
      _sceneBusy = false;
    }
  }

  // ------------------------------- alignment -------------------------------

  TargetFrame _buildTargetFrame(Size size) {
    var heightFraction = _pose.heightFraction;
    if (size.width <= 0 || size.height <= 0) {
      return TargetFrame(
        pose: _pose,
        placement: PosePlacement(
          centerX: 0.5,
          footY: 0.95,
          heightFraction: heightFraction,
        ),
        viewSize: Size(1, 1),
        mirror: false,
      );
    }
    final widthFraction =
        heightFraction * (size.height / size.width) * _pose.horizontalExtent;
    if (widthFraction > 0.86) {
      heightFraction *= 0.86 / widthFraction;
    }
    final sceneCenter = _scene?.preferredCenterX ?? 0.5;
    final centerX = (sceneCenter + _pose.compositionOffset).clamp(0.3, 0.7);
    return TargetFrame(
      pose: _pose,
      placement: PosePlacement(
        centerX: centerX,
        footY: _pose.isSeated ? 0.93 : 0.95,
        heightFraction: heightFraction.clamp(0.2, 0.98),
      ),
      viewSize: size,
      mirror: _camera?.lensDirection == CameraLensDirection.front,
    );
  }

  void _handleGuidance(AlignmentResult result) {
    if (result.hasBody && result.stage == AlignmentStage.ready) {
      if (_lastStage != AlignmentStage.ready) {
        if (widget.settings.haptics) {
          HapticFeedback.mediumImpact();
        }
        if (widget.settings.voiceGuidance) {
          unawaited(
            _voice.announce('You are aligned. Hold that.', urgent: true),
          );
        }
      }
    } else if (result.instruction != _lastInstruction &&
        result.stage != AlignmentStage.noPerson) {
      if (widget.settings.voiceGuidance) {
        unawaited(_voice.announce(result.instruction));
      }
    }
    _lastStage = result.stage;
    _lastInstruction = result.instruction;

    final canAuto =
        widget.settings.autoCapture &&
        result.stage == AlignmentStage.ready &&
        result.hasBody &&
        !_capturing &&
        !_refiningScene &&
        _countdown == null;
    if (canAuto) {
      _readySince ??= DateTime.now();
      if (DateTime.now().difference(_readySince!) >
          const Duration(milliseconds: 1050)) {
        _readySince = null;
        unawaited(_capturePhoto());
      }
    } else {
      _readySince = null;
    }
  }

  // -------------------------------- capture --------------------------------

  Future<void> _onShutter() async {
    if (_capturing || _refiningScene || _countdown != null) return;
    final seconds = widget.settings.timerSeconds;
    if (seconds > 0) {
      for (var value = seconds; value > 0; value--) {
        if (!mounted || _capturing) return;
        setState(() => _countdown = value);
        if (widget.settings.voiceGuidance) {
          unawaited(_voice.countdown(value));
        } else if (widget.settings.haptics) {
          HapticFeedback.selectionClick();
        }
        await Future<void>.delayed(const Duration(seconds: 1));
      }
      if (!mounted) return;
      setState(() => _countdown = null);
    }
    await _capturePhoto();
  }

  Future<void> _capturePhoto() async {
    if (_capturing || _refiningScene) return;
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;

    setState(() {
      _capturing = true;
      _readySince = null;
    });
    if (widget.settings.haptics) {
      HapticFeedback.mediumImpact();
    }

    final front = _camera?.lensDirection == CameraLensDirection.front;
    var hadStream = false;
    try {
      hadStream = controller.value.isStreamingImages;
      if (hadStream) {
        await controller.stopImageStream();
      }
      final file = await controller.takePicture();
      if (mounted) {
        setState(() => _shutterFlash = true);
        await Future<void>.delayed(const Duration(milliseconds: 110));
        if (mounted) setState(() => _shutterFlash = false);
      }

      final record = await widget.gallery.importCapture(
        File(file.path),
        mirror: front && widget.settings.mirrorFrontCamera,
        saveToGallery: widget.settings.saveToGallery,
        poseName: _pose.name,
        sceneSummary: _scene?.summary,
        alignmentScore: _alignment.hasBody ? _alignment.score : null,
      );
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) =>
              PhotoPreviewScreen(record: record, gallery: widget.gallery),
        ),
      );
      if (mounted) setState(() {});
    } catch (error) {
      if (mounted) {
        _toast('Could not take the photo. $_captureHint(error)');
      }
    } finally {
      await _resumeStream();
      if (mounted) {
        setState(() {
          _capturing = false;
          _shutterFlash = false;
          _countdown = null;
        });
      }
    }
  }

  String _captureHint(Object error) {
    if (error is CameraException) {
      return error.description ?? error.code;
    }
    return error.toString();
  }

  // ------------------------------ interactions -----------------------------

  Future<void> _cycleFlash() async {
    final controller = _controller;
    if (controller == null) return;
    final next = switch (_flashMode) {
      FlashMode.off => FlashMode.auto,
      FlashMode.auto => FlashMode.always,
      _ => FlashMode.off,
    };
    try {
      await controller.setFlashMode(next);
      if (!mounted) return;
      setState(() => _flashMode = next);
      _toast(
        next == FlashMode.off
            ? 'Flash off'
            : next == FlashMode.auto
            ? 'Flash on auto'
            : 'Flash on',
      );
    } catch (_) {
      _toast('Flash is not available on this camera.');
    }
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2 || _initializing || _capturing) return;
    final current = _camera?.lensDirection;
    final nextLens = current == CameraLensDirection.front
        ? CameraLensDirection.back
        : CameraLensDirection.front;
    final next = _cameras.firstWhere(
      (camera) => camera.lensDirection == nextLens,
      orElse: () => _cameras.first,
    );
    if (next == _camera) {
      _toast('No other camera is available.');
      return;
    }
    setState(() {
      _initializing = true;
      _error = null;
    });
    await _startCamera(next);
    await widget.settings.setPreferFrontCamera(
      next.lensDirection == CameraLensDirection.front,
    );
    if (widget.settings.voiceGuidance) {
      unawaited(_voice.announcePose(_pose.name));
    }
  }

  void _cycleTimer() {
    final current = widget.settings.timerSeconds;
    final next = switch (current) {
      0 => 3,
      3 => 5,
      5 => 10,
      _ => 0,
    };
    widget.settings.setTimerSeconds(next);
    _toast(next == 0 ? 'Timer off' : 'Timer ${next}s');
  }

  Future<void> _focusAt(Offset local) async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (_viewSize.isEmpty) return;
    final point = Offset(
      (local.dx / _viewSize.width).clamp(0.0, 1.0),
      (local.dy / _viewSize.height).clamp(0.0, 1.0),
    );
    setState(() => _focusPoint = local);
    _focusTimer?.cancel();
    _focusTimer = Timer(const Duration(milliseconds: 950), () {
      if (mounted) setState(() => _focusPoint = null);
    });
    try {
      if (controller.value.focusPointSupported) {
        await controller.setFocusPoint(point);
      }
      if (controller.value.exposurePointSupported) {
        await controller.setExposurePoint(point);
      }
    } catch (_) {}
  }

  double _scaleStartZoom = 1;

  Future<void> _setZoom(double value) async {
    final controller = _controller;
    if (controller == null) return;
    final clamped = value
        .clamp(_minZoom, math.max(_minZoom, _maxZoom))
        .toDouble();
    setState(() => _zoom = clamped);
    try {
      await controller.setZoomLevel(clamped);
    } catch (_) {}
  }

  Future<void> _selectPose(TargetPose pose) async {
    setState(() {
      _pose = pose;
      _readySince = null;
    });
    await widget.settings.setLastPoseId(pose.id);
    if (widget.settings.voiceGuidance) {
      unawaited(_voice.announcePose(pose.name));
    }
  }

  Future<void> _openPosePicker() async {
    final scene =
        _scene ?? SceneAnalysisService.lightingOnly(_stats);
    final pose = await PosePickerSheet.show(
      context,
      scene: scene,
      currentPoseId: _pose.id,
    );
    if (pose != null) {
      await _selectPose(pose);
    }
  }

  Future<void> _openGallery() async {
    await _pauseStream();
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => GalleryScreen(
          gallery: widget.gallery,
          onOpenCamera: () => Navigator.of(context).maybePop(),
        ),
      ),
    );
    if (!mounted) return;
    await _resumeStream();
    if (mounted) setState(() {});
  }

  Future<void> _openSettings() async {
    await _pauseStream();
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SettingsScreen(settings: widget.settings),
      ),
    );
    if (!mounted) return;
    await _resumeStream();
    if (mounted) setState(() {});
  }

  Future<void> _showSceneSheet() async {
    final scene =
        _scene ?? SceneAnalysisService.lightingOnly(_stats);
    final cloudConfigured = _cloud.configured;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.almondCream,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppColors.blushPetal,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Center(
                        child: PoseIcon(
                          PoseIconType.scene,
                          size: 21,
                          color: AppColors.dustyRose,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(scene.kind.label, style: AppTextStyles.title),
                          const SizedBox(height: 2),
                          Text(
                            '${scene.mood} · ${scene.lighting}',
                            style: AppTextStyles.caption,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  'What the camera can see',
                  style: AppTextStyles.label.copyWith(
                    fontSize: 10,
                    color: AppColors.mutedBrown,
                  ),
                ),
                const SizedBox(height: 8),
                if (scene.labels.isEmpty)
                  Text(
                    'The labeler is still reading this scene. Lighting is '
                    'measured directly from the preview.',
                    style: AppTextStyles.body.copyWith(fontSize: 13),
                  )
                else
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final label in scene.labels.take(10))
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.white,
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(color: AppColors.hairline),
                          ),
                          child: Text(
                            label,
                            style: AppTextStyles.caption.copyWith(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                if (scene.hazardDetected) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.blushPetal.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const PoseIcon(
                          PoseIconType.info,
                          size: 15,
                          color: AppColors.dustyRose,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'This looks like a road or traffic area. Please '
                            'stay somewhere safe and grounded.',
                            style: AppTextStyles.caption.copyWith(
                              fontSize: 11,
                              color: AppColors.espressoBrown,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _SheetAction(
                        icon: PoseIconType.refresh,
                        label: 'Rescan',
                        onTap: () {
                          Navigator.of(context).pop();
                          setState(() {
                            _scene = null;
                            _announcedScene = null;
                          });
                          _lastSceneTryAt = DateTime.fromMillisecondsSinceEpoch(
                            0,
                          );
                          _toast('Reading the scene again…');
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _SheetAction(
                        icon: PoseIconType.pose,
                        label: 'Change pose',
                        onTap: () {
                          Navigator.of(context).pop();
                          unawaited(_openPosePicker());
                        },
                      ),
                    ),
                  ],
                ),
                if (cloudConfigured) ...[
                  const SizedBox(height: 8),
                  _SheetAction(
                    icon: PoseIconType.cloud,
                    label: _refiningScene
                        ? 'Refining scene…'
                        : 'Refine scene with cloud',
                    onTap: _refiningScene
                        ? null
                        : () {
                            Navigator.of(context).pop();
                            unawaited(_refineSceneWithCloud());
                          },
                  ),
                ],
                const SizedBox(height: 10),
                Text(
                  scene.fromCloud
                      ? 'Labels refined by the configured PoseMe service.'
                      : scene.onDevice
                      ? 'Labels are recognised on this device. Nothing was '
                            'uploaded.'
                      : 'Lighting-only estimate.',
                  style: AppTextStyles.caption.copyWith(fontSize: 10.5),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _refineSceneWithCloud() async {
    if (_refiningScene || _capturing) return;
    if (!_cloud.configured) {
      _toast(
        'Cloud scene refinement is not configured in this build.',
      );
      return;
    }
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;

    setState(() => _refiningScene = true);
    var hadStream = false;
    try {
      hadStream = controller.value.isStreamingImages;
      if (hadStream) await controller.stopImageStream();
      final file = await controller.takePicture();
      final bytes = await file.readAsBytes();
      try {
        final temp = File(file.path);
        if (await temp.exists()) await temp.delete();
      } catch (_) {}
      final analysis = await _cloud.analyzeJpeg(jpeg: bytes, stats: _stats);
      if (!mounted) return;
      if (analysis == null) {
        _toast('The scene service did not return a result.');
      } else {
        setState(() => _scene = analysis);
        _announcedScene = analysis.kind;
        if (widget.settings.voiceGuidance) {
          unawaited(_voice.announceScene(analysis.summary));
        }
        _toast('Scene refined.');
      }
    } catch (error) {
      if (mounted) {
        _toast('Could not refine the scene: $error');
      }
    } finally {
      if (hadStream) {
        try {
          if (controller.value.isInitialized) {
            await controller.startImageStream(_onFrame);
          }
        } catch (_) {}
      }
      if (mounted) setState(() => _refiningScene = false);
    }
  }

  void _showExposureSheet() {
    if (_maxExposure <= _minExposure) {
      _toast('Exposure adjustment is not available on this camera.');
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.almondCream,
      showDragHandle: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 0, 22, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const PoseIcon(
                          PoseIconType.exposure,
                          size: 20,
                          color: AppColors.dustyRose,
                        ),
                        const SizedBox(width: 10),
                        Text('Exposure', style: AppTextStyles.title),
                        const Spacer(),
                        Text(
                          _exposure.toStringAsFixed(1),
                          style: AppTextStyles.bodyStrong.copyWith(
                            color: AppColors.dustyRose,
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      min: _minExposure,
                      max: _maxExposure,
                      value: _exposure.clamp(_minExposure, _maxExposure),
                      onChanged: (value) {
                        setSheetState(() => _exposure = value);
                        setState(() {});
                        unawaited(_setExposure(value));
                      },
                    ),
                    Row(
                      children: [
                        Text('Darker', style: AppTextStyles.caption),
                        const Spacer(),
                        TextButton(
                          onPressed: () {
                            setSheetState(() => _exposure = 0);
                            setState(() {});
                            unawaited(_setExposure(0));
                          },
                          child: const Text('Reset'),
                        ),
                        const Spacer(),
                        Text('Brighter', style: AppTextStyles.caption),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _setExposure(double value) async {
    try {
      await _controller?.setExposureOffset(value);
    } catch (_) {}
  }

  void _toast(String message) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(milliseconds: 1800),
        ),
      );
  }

  // --------------------------------- build ---------------------------------

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.espressoBrown,
        body: LayoutBuilder(
          builder: (context, constraints) {
            _viewSize = Size(constraints.maxWidth, constraints.maxHeight);
            return Stack(
              children: [
                Positioned.fill(child: _buildPreview()),
                if (_error == null && _controller != null)
                  Positioned.fill(child: _buildCameraLayers()),
                if (_error != null) _buildError(),
                if (_initializing && _error == null) _buildInitializing(),
                if (_error == null && _controller != null)
                  Positioned.fill(child: _buildChrome()),
                if (_countdown != null)
                  Positioned.fill(child: _CountdownOverlay(value: _countdown!)),
                if (_shutterFlash)
                  const Positioned.fill(
                    child: ColoredBox(color: Colors.white),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildPreview() {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return const ColoredBox(color: AppColors.espressoBrown);
    }
    final preview = controller.value.previewSize;
    final width = preview?.height ?? _viewSize.width;
    final height = preview?.width ?? _viewSize.height;
    return ClipRect(
      child: SizedBox.expand(
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: width,
            height: height,
            child: CameraPreview(controller),
          ),
        ),
      ),
    );
  }

  Widget _buildCameraLayers() {
    final frame = _buildTargetFrame(_viewSize);
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTapUp: (details) => unawaited(_focusAt(details.localPosition)),
      onScaleStart: (_) => _scaleStartZoom = _zoom,
      onScaleUpdate: (details) {
        if (details.pointerCount > 1) {
          final target = _scaleStartZoom * details.scale;
          if ((target - _zoom).abs() > 0.02) {
            unawaited(_setZoom(target));
          }
        }
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (widget.settings.showSilhouette)
            PoseSilhouette(
              frame: frame,
              opacity: widget.settings.outlineOpacity,
              highlight: _alignment.highlight,
            ),
          if (widget.settings.showSkeleton)
            LivePoseOverlay(
              pose: _livePose,
              highlight: _alignment.highlight,
            ),
          if (widget.settings.showGrid)
            const IgnorePointer(child: CustomPaint(painter: _GridPainter())),
          if (_focusPoint != null)
            Positioned(
              left: _focusPoint!.dx - 26,
              top: _focusPoint!.dy - 26,
              child: IgnorePointer(
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: AppColors.blushPetal,
                      width: 1.6,
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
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
                      Colors.black.withValues(alpha: 0.32),
                      Colors.transparent,
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.55),
                    ],
                    stops: const [0, 0.18, 0.55, 1],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChrome() {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
        child: Column(
          children: [
            _buildTopBar(),
            const Spacer(),
            if (_zoom > 1.05)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: GlassPill(
                  tint: AppColors.glassDark,
                  child: Text(
                    '${_zoom.toStringAsFixed(1)}×',
                    style: const TextStyle(
                      fontFamily: AppTextStyles.fontFamily,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.white,
                    ),
                  ),
                ),
              ),
            _buildPoseRow(),
            const SizedBox(height: 8),
            _buildInstructionCard(),
            const SizedBox(height: 12),
            _buildCaptureRow(),
            const SizedBox(height: 10),
            _buildControlRow(),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    final latest = widget.gallery.photos.isEmpty
        ? null
        : widget.gallery.photos.first;
    return Row(
      children: [
        GestureDetector(
          onTap: () => unawaited(_openGallery()),
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.glassDark,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.glassBorder),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (latest != null && latest.exists)
                  Image.file(
                    latest.file,
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.medium,
                    errorBuilder: (_, _, _) => const Center(
                      child: PoseIcon(
                        PoseIconType.gallery,
                        size: 19,
                        color: AppColors.white,
                      ),
                    ),
                  )
                else
                  const Center(
                    child: PoseIcon(
                      PoseIconType.gallery,
                      size: 19,
                      color: AppColors.white,
                    ),
                  ),
                if (widget.gallery.photos.isNotEmpty)
                  Positioned(
                    right: 3,
                    bottom: 3,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.dustyRose,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        '${widget.gallery.photos.length}',
                        style: const TextStyle(
                          fontFamily: AppTextStyles.fontFamily,
                          fontSize: 8,
                          fontWeight: FontWeight.w700,
                          color: AppColors.white,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(child: _buildScenePill()),
        const SizedBox(width: 8),
        _GlassCircleButton(
          icon: _flashMode == FlashMode.off
              ? PoseIconType.flashOff
              : PoseIconType.flash,
          active: _flashMode != FlashMode.off,
          onTap: () => unawaited(_cycleFlash()),
        ),
        const SizedBox(width: 8),
        _GlassCircleButton(
          icon: PoseIconType.settings,
          onTap: () => unawaited(_openSettings()),
        ),
      ],
    );
  }

  Widget _buildScenePill() {
    final scene = _scene;
    return Center(
      child: GlassPill(
        tint: AppColors.glassDark,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        onTap: () => unawaited(_showSceneSheet()),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const PoseIcon(
              PoseIconType.scene,
              size: 13,
              color: AppColors.blushPetal,
            ),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                scene?.summary ?? 'Reading the scene…',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: AppTextStyles.fontFamily,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.white,
                ),
              ),
            ),
            const SizedBox(width: 4),
            const PoseIcon(
              PoseIconType.chevronDown,
              size: 11,
              color: AppColors.white,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPoseRow() {
    return Row(
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: GlassPill(
              tint: AppColors.glassDark,
              padding: const EdgeInsets.fromLTRB(12, 8, 9, 8),
              onTap: () => unawaited(_openPosePicker()),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const PoseIcon(
                    PoseIconType.pose,
                    size: 14,
                    color: AppColors.blushPetal,
                  ),
                  const SizedBox(width: 7),
                  Flexible(
                    child: Text(
                      _pose.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: AppTextStyles.fontFamily,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 5),
                  const PoseIcon(
                    PoseIconType.chevronDown,
                    size: 12,
                    color: AppColors.white,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        GlassPill(
          tint: AppColors.glassDark,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const PoseIcon(
                PoseIconType.sparkle,
                size: 12,
                color: AppColors.blushPetal,
              ),
              const SizedBox(width: 5),
              Text(
                _alignment.hasBody ? _alignment.stage.shortLabel : 'Find you',
                style: const TextStyle(
                  fontFamily: AppTextStyles.fontFamily,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.white,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildInstructionCard() {
    final alignment = _alignment;
    final stageColor = switch (alignment.stage) {
      AlignmentStage.ready => AppColors.blushPetal,
      AlignmentStage.lookingGood => AppColors.dustyRose,
      AlignmentStage.almostThere => const Color(0xFFF4B8A8),
      AlignmentStage.adjusting => AppColors.white,
      AlignmentStage.noPerson => AppColors.white.withValues(alpha: 0.7),
    };
    return GlassPanel.dark(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      radius: 22,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.black.withValues(alpha: 0.42),
          Colors.black.withValues(alpha: 0.26),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: stageColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 7),
              Text(
                alignment.stage.label,
                style: TextStyle(
                  fontFamily: AppTextStyles.fontFamily,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  color: stageColor,
                ),
              ),
              const Spacer(),
              Text(
                'ALIGNMENT',
                style: TextStyle(
                  fontFamily: AppTextStyles.fontFamily,
                  fontSize: 8.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.4,
                  color: AppColors.white.withValues(alpha: 0.54),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              alignment.instruction,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: AppTextStyles.fontFamily,
                fontSize: 15,
                fontWeight: FontWeight.w700,
                height: 1.25,
                color: AppColors.white,
              ),
            ),
          ),
          if (alignment.secondaryHint != null) ...[
            const SizedBox(height: 2),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                alignment.secondaryHint!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: AppTextStyles.fontFamily,
                  fontSize: 11,
                  fontWeight: FontWeight.w400,
                  color: AppColors.white.withValues(alpha: 0.7),
                ),
              ),
            ),
          ],
          const SizedBox(height: 9),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: alignment.hasBody ? alignment.score.clamp(0.0, 1.0) : 0,
              minHeight: 3.5,
              backgroundColor: Colors.white.withValues(alpha: 0.16),
              valueColor: AlwaysStoppedAnimation<Color>(
                alignment.stage == AlignmentStage.ready
                    ? AppColors.blushPetal
                    : AppColors.dustyRose,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCaptureRow() {
    return Row(
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: _GlassCircleButton(
              icon: PoseIconType.gallery,
              size: 48,
              onTap: () => unawaited(_openGallery()),
            ),
          ),
        ),
        _ShutterButton(
          score: _alignment.hasBody ? _alignment.score : 0,
          ready: _alignment.stage == AlignmentStage.ready,
          busy: _capturing,
          onTap: () => unawaited(_onShutter()),
        ),
        Expanded(
          child: Align(
            alignment: Alignment.centerRight,
            child: _GlassCircleButton(
              icon: PoseIconType.flip,
              size: 48,
              onTap: () => unawaited(_switchCamera()),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildControlRow() {
    final settings = widget.settings;
    return Row(
      children: [
        Expanded(
          child: _CameraControl(
            icon: settings.voiceGuidance
                ? PoseIconType.voice
                : PoseIconType.voice,
            label: settings.voiceGuidance ? 'Voice' : 'Muted',
            active: settings.voiceGuidance,
            onTap: () {
              settings.setVoiceGuidance(!settings.voiceGuidance);
              if (settings.voiceGuidance) {
                unawaited(_voice.announcePose(_pose.name));
              }
            },
          ),
        ),
        Expanded(
          child: _CameraControl(
            icon: PoseIconType.auto,
            label: 'Auto',
            active: settings.autoCapture,
            onTap: () {
              settings.setAutoCapture(!settings.autoCapture);
              _toast(
                settings.autoCapture
                    ? 'Auto-capture on — hold the pose'
                    : 'Auto-capture off',
              );
            },
          ),
        ),
        Expanded(
          child: _CameraControl(
            icon: PoseIconType.outline,
            label: 'Outline',
            active: settings.showSilhouette,
            onTap: () => settings.setShowSilhouette(!settings.showSilhouette),
          ),
        ),
        Expanded(
          child: _CameraControl(
            icon: PoseIconType.grid,
            label: 'Grid',
            active: settings.showGrid,
            onTap: () => settings.setShowGrid(!settings.showGrid),
          ),
        ),
        Expanded(
          child: _CameraControl(
            icon: PoseIconType.timer,
            label: settings.timerSeconds == 0
                ? 'Timer'
                : '${settings.timerSeconds}s',
            active: settings.timerSeconds > 0,
            onTap: _cycleTimer,
          ),
        ),
        Expanded(
          child: _CameraControl(
            icon: PoseIconType.exposure,
            label: 'Light',
            active: _exposure.abs() > 0.01,
            onTap: _showExposureSheet,
          ),
        ),
      ],
    );
  }

  Widget _buildInitializing() {
    return ColoredBox(
      color: AppColors.almondCream,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const BearMascot(size: 142),
            const SizedBox(height: 14),
            Text(
              'Waking up the camera',
              style: AppTextStyles.title.copyWith(fontSize: 16),
            ),
            const SizedBox(height: 14),
            const SizedBox(
              width: 26,
              height: 26,
              child: CircularProgressIndicator(strokeWidth: 2.2),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildError() {
    return ColoredBox(
      color: AppColors.almondCream,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 30),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const BearMascot(size: 150),
                const SizedBox(height: 12),
                Text(
                  'The camera needs a moment',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.heading.copyWith(fontSize: 22),
                ),
                const SizedBox(height: 8),
                Text(
                  _error ?? 'Unknown camera error.',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.body,
                ),
                const SizedBox(height: 20),
                GestureDetector(
                  onTap: () => unawaited(_initialize()),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 28,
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
                          PoseIconType.refresh,
                          size: 17,
                          color: AppColors.white,
                        ),
                        const SizedBox(width: 8),
                        Text('Try again', style: AppTextStyles.button),
                      ],
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => unawaited(openAppSettings()),
                  child: const Text('Open device settings'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// --------------------------------- widgets ---------------------------------

class _GlassCircleButton extends StatelessWidget {
  final PoseIconType icon;
  final VoidCallback onTap;
  final bool active;
  final double size;

  const _GlassCircleButton({
    required this.icon,
    required this.onTap,
    this.active = false,
    this.size = 42,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: active ? AppColors.dustyRose : AppColors.glassDark,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.glassBorder),
          boxShadow: const [
            BoxShadow(
              color: AppColors.cardShadow,
              blurRadius: 12,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Center(
          child: PoseIcon(
            icon,
            size: size * 0.44,
            color: AppColors.white,
          ),
        ),
      ),
    );
  }
}

class _CameraControl extends StatelessWidget {
  final PoseIconType icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _CameraControl({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: active ? AppColors.dustyRose : AppColors.glassDark,
              shape: BoxShape.circle,
              border: Border.all(
                color: active
                    ? AppColors.blushPetal.withValues(alpha: 0.8)
                    : AppColors.glassBorder,
              ),
            ),
            child: Center(
              child: PoseIcon(icon, size: 17, color: AppColors.white),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: AppTextStyles.fontFamily,
              fontSize: 9,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.1,
              color: active
                  ? AppColors.blushPetal
                  : AppColors.white.withValues(alpha: 0.66),
            ),
          ),
        ],
      ),
    );
  }
}

class _ShutterButton extends StatelessWidget {
  final double score;
  final bool ready;
  final bool busy;
  final VoidCallback onTap;

  const _ShutterButton({
    required this.score,
    required this.ready,
    required this.busy,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: busy ? null : onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        width: 84,
        height: 84,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.black.withValues(alpha: 0.18),
          border: Border.all(
            color: ready
                ? AppColors.blushPetal
                : AppColors.white.withValues(alpha: 0.45),
            width: ready ? 3 : 2,
          ),
          boxShadow: ready
              ? [
                  BoxShadow(
                    color: AppColors.blushPetal.withValues(alpha: 0.55),
                    blurRadius: 22,
                    spreadRadius: 2,
                  ),
                ]
              : const [
                  BoxShadow(
                    color: AppColors.cardShadow,
                    blurRadius: 14,
                    offset: Offset(0, 5),
                  ),
                ],
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              width: 74,
              height: 74,
              child: CircularProgressIndicator(
                value: score.clamp(0.0, 1.0),
                strokeWidth: 3,
                backgroundColor: Colors.white.withValues(alpha: 0.18),
                valueColor: AlwaysStoppedAnimation<Color>(
                  ready ? AppColors.blushPetal : AppColors.dustyRose,
                ),
              ),
            ),
            Container(
              width: 62,
              height: 62,
              decoration: const BoxDecoration(
                color: AppColors.white,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: busy
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: AppColors.dustyRose,
                        ),
                      )
                    : PoseIcon(
                        ready
                            ? PoseIconType.check
                            : PoseIconType.camera,
                        size: 25,
                        color: AppColors.dustyRose,
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CountdownOverlay extends StatelessWidget {
  final int value;

  const _CountdownOverlay({required this.value});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ColoredBox(
        color: Colors.black.withValues(alpha: 0.28),
        child: Center(
          child: Container(
            width: 150,
            height: 150,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.glassDark,
              border: Border.all(color: AppColors.blushPetal, width: 2),
            ),
            child: Center(
              child: Text(
                '$value',
                style: AppTextStyles.display.copyWith(
                  fontSize: 74,
                  color: AppColors.white,
                  height: 1,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SheetAction extends StatelessWidget {
  final PoseIconType icon;
  final String label;
  final VoidCallback? onTap;

  const _SheetAction({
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
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: enabled ? AppColors.white : AppColors.creamDeep,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.hairline),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            PoseIcon(
              icon,
              size: 15,
              color: enabled ? AppColors.dustyRose : AppColors.mutedBrown,
            ),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.bodyStrong.copyWith(
                  fontSize: 11.5,
                  color: enabled ? AppColors.text : AppColors.mutedBrown,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  const _GridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.22)
      ..strokeWidth = 0.9;
    for (var i = 1; i <= 2; i++) {
      final x = size.width * i / 3;
      final y = size.height * i / 3;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
    final centre = Paint()
      ..color = Colors.white.withValues(alpha: 0.14)
      ..strokeWidth = 0.8;
    canvas.drawLine(
      Offset(size.width / 2 - 9, size.height / 2),
      Offset(size.width / 2 + 9, size.height / 2),
      centre,
    );
    canvas.drawLine(
      Offset(size.width / 2, size.height / 2 - 9),
      Offset(size.width / 2, size.height / 2 + 9),
      centre,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
