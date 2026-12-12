import 'dart:math' as math;
import 'dart:ui';

import 'pose_landmark.dart';
import 'target_pose.dart';

/// One arm configuration for the pose rig.
///
/// Angles are in degrees, measured from the body's "down" direction. Positive
/// angles rotate towards the subject's right. [elbow] is relative to the upper
/// arm and [wrist] relative to the forearm.
class ArmSpec {
  final double shoulder;
  final double elbow;
  final double wrist;

  const ArmSpec(this.shoulder, this.elbow, {this.wrist = 0});
}

/// One leg configuration for the pose rig.
class LegSpec {
  /// Thigh angle from straight down. Positive rotates towards the subject's
  /// right.
  final double hip;

  /// Relative knee bend. Positive rotates the shin towards the subject's right.
  final double knee;

  const LegSpec(this.hip, this.knee);
}

/// The raw output of a rig before normalisation.
class PoseRigResult {
  final Map<PoseLandmarkType, Offset> landmarks;
  final double horizontalExtent;
  final double headRadius;

  const PoseRigResult({
    required this.landmarks,
    required this.horizontalExtent,
    required this.headRadius,
  });
}

/// A small 2-D forward-kinematics rig.
///
/// The rig works in a body-local space where the pelvis is at y = 0.47 and the
/// head is near y = 0. Using segment angles (instead of guessed pixel points)
/// keeps every pose anatomically plausible: the upper arm is always the same
/// length, the forearm always attaches at the elbow, and so on.
///
/// Landmark naming follows the subject, not the viewer: the subject's left
/// shoulder/hand lives on the viewer's right when the subject faces the camera.
/// The overlay flips the whole figure for the front camera, exactly like a
/// selfie preview, so left/right instructions stay correct.
class PoseRig {
  final double torsoLean;
  final double headTilt;
  final ArmSpec leftArm;
  final ArmSpec rightArm;
  final LegSpec leftLeg;
  final LegSpec rightLeg;
  final double shoulderWidth;
  final double hipWidth;

  const PoseRig({
    this.torsoLean = 0,
    this.headTilt = 0,
    this.leftArm = const ArmSpec(-6, 6),
    this.rightArm = const ArmSpec(6, -6),
    this.leftLeg = const LegSpec(-3, 2),
    this.rightLeg = const LegSpec(3, -2),
    this.shoulderWidth = 0.22,
    this.hipWidth = 0.15,
  });

  static const double _upperArm = 0.165;
  static const double _forearm = 0.150;
  static const double _hand = 0.040;
  static const double _thigh = 0.245;
  static const double _shin = 0.235;
  static const double _headRadius = 0.060;

  PoseRigResult build() {
    final lean = torsoLean * math.pi / 180;
    final up = Offset(math.sin(lean), -math.cos(lean));
    final right = Offset(math.cos(lean), math.sin(lean));
    final down = -up;

    const hipCenter = Offset(0, 0.47);
    final shoulderCenter = hipCenter + up * 0.28;
    final neck = shoulderCenter;
    final headCenter = neck + up * 0.105;

    Offset dir(double degrees) {
      final a = degrees * math.pi / 180;
      return down * math.cos(a) + right * math.sin(a);
    }

    final raw = <PoseLandmarkType, Offset>{
      PoseLandmarkType.leftShoulder:
          shoulderCenter + right * (shoulderWidth / 2),
      PoseLandmarkType.rightShoulder:
          shoulderCenter - right * (shoulderWidth / 2),
      PoseLandmarkType.leftHip: hipCenter + right * (hipWidth / 2),
      PoseLandmarkType.rightHip: hipCenter - right * (hipWidth / 2),
    };

    // Face. The head is a circle; face points only matter for head-axis
    // alignment, so a gentle rotation is enough.
    final headAngle = headTilt * math.pi / 180;
    Offset facePoint(double x, double y) {
      final px = x * math.cos(headAngle) - y * math.sin(headAngle);
      final py = x * math.sin(headAngle) + y * math.cos(headAngle);
      return headCenter + right * px + down * py;
    }

    raw[PoseLandmarkType.nose] = facePoint(0, 0.012);
    raw[PoseLandmarkType.leftEyeInner] = facePoint(0.010, -0.016);
    raw[PoseLandmarkType.leftEye] = facePoint(0.022, -0.018);
    raw[PoseLandmarkType.leftEyeOuter] = facePoint(0.033, -0.016);
    raw[PoseLandmarkType.rightEyeInner] = facePoint(-0.010, -0.016);
    raw[PoseLandmarkType.rightEye] = facePoint(-0.022, -0.018);
    raw[PoseLandmarkType.rightEyeOuter] = facePoint(-0.033, -0.016);
    raw[PoseLandmarkType.leftEar] = facePoint(0.058, 0);
    raw[PoseLandmarkType.rightEar] = facePoint(-0.058, 0);
    raw[PoseLandmarkType.leftMouth] = facePoint(0.018, 0.032);
    raw[PoseLandmarkType.rightMouth] = facePoint(-0.018, 0.032);

    _buildArm(
      raw: raw,
      side: PoseLandmarkType.leftShoulder,
      elbow: PoseLandmarkType.leftElbow,
      wrist: PoseLandmarkType.leftWrist,
      pinky: PoseLandmarkType.leftPinky,
      index: PoseLandmarkType.leftIndex,
      thumb: PoseLandmarkType.leftThumb,
      shoulder: raw[PoseLandmarkType.leftShoulder]!,
      spec: leftArm,
      dir: dir,
    );
    _buildArm(
      raw: raw,
      side: PoseLandmarkType.rightShoulder,
      elbow: PoseLandmarkType.rightElbow,
      wrist: PoseLandmarkType.rightWrist,
      pinky: PoseLandmarkType.rightPinky,
      index: PoseLandmarkType.rightIndex,
      thumb: PoseLandmarkType.rightThumb,
      shoulder: raw[PoseLandmarkType.rightShoulder]!,
      spec: rightArm,
      dir: dir,
    );

    _buildLeg(
      raw: raw,
      knee: PoseLandmarkType.leftKnee,
      ankle: PoseLandmarkType.leftAnkle,
      heel: PoseLandmarkType.leftHeel,
      foot: PoseLandmarkType.leftFootIndex,
      hip: raw[PoseLandmarkType.leftHip]!,
      spec: leftLeg,
      dir: dir,
    );
    _buildLeg(
      raw: raw,
      knee: PoseLandmarkType.rightKnee,
      ankle: PoseLandmarkType.rightAnkle,
      heel: PoseLandmarkType.rightHeel,
      foot: PoseLandmarkType.rightFootIndex,
      hip: raw[PoseLandmarkType.rightHip]!,
      spec: rightLeg,
      dir: dir,
    );

    // Normalise to [0,1] in y, centred on the pelvis in x.
    var minY = double.infinity;
    var maxY = double.negativeInfinity;
    for (final point in raw.values) {
      minY = math.min(minY, point.dy);
      maxY = math.max(maxY, point.dy);
    }
    final headTop = headCenter.dy - _headRadius;
    minY = math.min(minY, headTop);
    final height = maxY - minY;
    if (!height.isFinite || height < 0.2) {
      throw StateError('Rig produced an invalid body height: $height');
    }
    final scale = 1 / height;
    final centerX = hipCenter.dx;

    final normalized = <PoseLandmarkType, Offset>{};
    var minX = double.infinity;
    var maxX = double.negativeInfinity;
    for (final entry in raw.entries) {
      final p = entry.value;
      final mapped = Offset(
        0.5 + (p.dx - centerX) * scale,
        (p.dy - minY) * scale,
      );
      normalized[entry.key] = mapped;
      minX = math.min(minX, mapped.dx);
      maxX = math.max(maxX, mapped.dx);
    }

    return PoseRigResult(
      landmarks: normalized,
      horizontalExtent: math.max(0.28, maxX - minX),
      headRadius: _headRadius * scale,
    );
  }

  void _buildArm({
    required Map<PoseLandmarkType, Offset> raw,
    required PoseLandmarkType side,
    required PoseLandmarkType elbow,
    required PoseLandmarkType wrist,
    required PoseLandmarkType pinky,
    required PoseLandmarkType index,
    required PoseLandmarkType thumb,
    required Offset shoulder,
    required ArmSpec spec,
    required Offset Function(double) dir,
  }) {
    final elbowPoint = shoulder + dir(spec.shoulder) * _upperArm;
    final forearmAngle = spec.shoulder + spec.elbow;
    final wristPoint = elbowPoint + dir(forearmAngle) * _forearm;
    final handAngle = forearmAngle + spec.wrist;
    final handPoint = wristPoint + dir(handAngle) * _hand;

    raw[elbow] = elbowPoint;
    raw[wrist] = wristPoint;
    raw[pinky] = wristPoint + dir(handAngle - 14) * (_hand * 0.8);
    raw[index] = handPoint + dir(handAngle + 12) * (_hand * 0.3);
    raw[thumb] = wristPoint + dir(handAngle - 55) * (_hand * 0.7);
    // `side` is passed for readability at call sites; the shoulder is already
    // present in the map.
  }

  void _buildLeg({
    required Map<PoseLandmarkType, Offset> raw,
    required PoseLandmarkType knee,
    required PoseLandmarkType ankle,
    required PoseLandmarkType heel,
    required PoseLandmarkType foot,
    required Offset hip,
    required LegSpec spec,
    required Offset Function(double) dir,
  }) {
    final kneePoint = hip + dir(spec.hip) * _thigh;
    final shinAngle = spec.hip + spec.knee;
    final anklePoint = kneePoint + dir(shinAngle) * _shin;
    raw[knee] = kneePoint;
    raw[ankle] = anklePoint;
    raw[heel] = anklePoint + Offset(0, 0.012);
    // Foot points slightly away from the body and down; this keeps a normal
    // standing silhouette grounded without pretending to know depth.
    final outward = anklePoint.dx >= hip.dx ? 0.034 : -0.034;
    raw[foot] = anklePoint + Offset(outward, 0.032);
  }
}

/// The built-in pose library.
///
/// Every pose is generated by [PoseRig] and validated in
/// `test/pose_library_test.dart`. To add a pose, add a rig + metadata here;
/// the overlay, recommendation engine and alignment engine all pick it up.
class PoseLibrary {
  PoseLibrary._();

  static final TargetPose softStand = _pose(
    id: 'soft_stand',
    name: 'Soft Stand',
    category: 'Versatile',
    mood: 'Calm & natural',
    description:
        'A relaxed, slightly asymmetrical stance that flatters almost any '
        'setting. One hand rests softly by your side.',
    handGuidance: 'Let your hands fall naturally, relaxed and unhurried.',
    legGuidance: 'Keep your weight on one leg with the other knee soft.',
    framingInstruction: 'Leave a little breathing room above your head.',
    instructions: [
      'Stand tall with your feet a hand-width apart.',
      'Relax one shoulder a touch lower than the other.',
      'Let your hands rest naturally, palms facing inwards.',
    ],
    sceneTags: [
      'versatile',
      'portrait',
      'natural',
      'aesthetic',
      'indoor',
      'outdoor',
      'cafe',
      'street',
      'garden',
      'beach',
      'mountain',
      'wall',
      'minimal',
      'lowlight',
      'bright',
      'warm',
      'editorial',
    ],
    heightFraction: 0.72,
    compositionOffset: 0,
    isSeated: false,
    rig: const PoseRig(
      torsoLean: -1.5,
      headTilt: -3,
      leftArm: ArmSpec(-7, 7),
      rightArm: ArmSpec(7, -5),
      leftLeg: LegSpec(-4, 3),
      rightLeg: LegSpec(5, -4),
    ),
  );

  static final TargetPose handOnHip = _pose(
    id: 'hand_on_hip',
    name: 'Hand on Hip',
    category: 'Editorial',
    mood: 'Confident & chic',
    description:
        'One hand on your hip and a soft weight shift give the frame an easy, '
        'editorial confidence.',
    handGuidance: 'Rest one hand on your hip with the elbow open, not tucked.',
    legGuidance: 'Shift your weight onto the leg opposite the raised elbow.',
    framingInstruction: 'Centre yourself and keep the elbow inside the frame.',
    instructions: [
      'Rest one hand on your hip.',
      'Let that elbow open out to the side.',
      'Shift your weight onto the opposite leg.',
    ],
    sceneTags: [
      'editorial',
      'street',
      'wall',
      'minimal',
      'urban',
      'indoor',
      'portrait',
      'architecture',
      'bright',
      'warm',
    ],
    heightFraction: 0.73,
    compositionOffset: 0.035,
    isSeated: false,
    rig: const PoseRig(
      torsoLean: -2,
      headTilt: -4,
      leftArm: ArmSpec(-22, 56),
      rightArm: ArmSpec(8, -4),
      leftLeg: LegSpec(-4, 4),
      rightLeg: LegSpec(5, -4),
    ),
  );

  static final TargetPose waveHello = _pose(
    id: 'wave_hello',
    name: 'Wave Hello',
    category: 'Playful',
    mood: 'Bright & friendly',
    description:
        'A light, playful wave. Great for travel photos and anything that '
        'should feel spontaneous.',
    handGuidance: 'Lift one hand beside your head and relax the wrist.',
    legGuidance: 'Keep both feet planted, one knee slightly soft.',
    framingInstruction: 'Keep a little space above the raised hand.',
    instructions: [
      'Raise one hand to about head height.',
      'Soften your wrist and let your fingers relax.',
      'Tilt your head gently towards the raised hand.',
    ],
    sceneTags: [
      'garden',
      'beach',
      'playful',
      'outdoor',
      'nature',
      'travel',
      'candid',
      'bright',
      'warm',
      'versatile',
      'street',
    ],
    heightFraction: 0.70,
    compositionOffset: -0.03,
    isSeated: false,
    rig: const PoseRig(
      torsoLean: 3,
      headTilt: 7,
      leftArm: ArmSpec(7, -2),
      rightArm: ArmSpec(158, -12),
      leftLeg: LegSpec(-5, 6),
      rightLeg: LegSpec(4, -3),
    ),
  );

  static final TargetPose sunStretch = _pose(
    id: 'sun_stretch',
    name: 'Sun Stretch',
    category: 'Travel',
    mood: 'Open & airy',
    description:
        'Both arms reaching overhead create a long, open line that works '
        'beautifully against wide skies and landscapes.',
    handGuidance: 'Reach both hands overhead, palms facing each other.',
    legGuidance: 'Step your feet wide and root them into the ground.',
    framingInstruction: 'Step back so both hands stay inside the frame.',
    instructions: [
      'Reach both arms straight overhead.',
      'Step your feet a little wider than your hips.',
      'Lengthen through the spine and soften your gaze.',
    ],
    sceneTags: [
      'mountain',
      'beach',
      'travel',
      'outdoor',
      'nature',
      'landscape',
      'wide',
      'bright',
      'warm',
      'airy',
      'garden',
    ],
    heightFraction: 0.62,
    compositionOffset: 0,
    isSeated: false,
    rig: const PoseRig(
      headTilt: -6,
      leftArm: ArmSpec(-158, 8),
      rightArm: ArmSpec(158, -8),
      leftLeg: LegSpec(-14, 2),
      rightLeg: LegSpec(14, -2),
    ),
  );

  static final TargetPose crossedLegs = _pose(
    id: 'crossed_legs',
    name: 'Crossed & Confident',
    category: 'Street',
    mood: 'Effortless & sharp',
    description:
        'Crossed legs and a hand on the hip make a clean, graphic shape for '
        'urban walls and architecture.',
    handGuidance: 'Hook one hand on your hip and let the other arm relax.',
    legGuidance: 'Cross one foot over the other, keeping both knees soft.',
    framingInstruction:
        'Keep the crossed ankle inside the bottom of the frame.',
    instructions: [
      'Cross one foot over the other at the ankle.',
      'Rest one hand on your hip.',
      'Let your shoulders drop and your chin lift slightly.',
    ],
    sceneTags: [
      'street',
      'urban',
      'architecture',
      'wall',
      'minimal',
      'editorial',
      'outdoor',
      'bright',
      'warm',
    ],
    heightFraction: 0.72,
    compositionOffset: 0.03,
    isSeated: false,
    rig: const PoseRig(
      torsoLean: -3,
      headTilt: 5,
      leftArm: ArmSpec(-20, 55),
      rightArm: ArmSpec(18, -40),
      leftLeg: LegSpec(-18, 48),
      rightLeg: LegSpec(5, -5),
    ),
  );

  static final TargetPose stepSit = _pose(
    id: 'step_sit',
    name: 'Step Sit',
    category: 'Seated',
    mood: 'Grounded & architectural',
    description:
        'A seated pose for steps and low walls. Knees open, hands resting on '
        'the legs, chin lifted towards the camera.',
    handGuidance: 'Let your hands rest on your thighs or knees.',
    legGuidance: 'Open your knees a little and keep both feet grounded.',
    framingInstruction: 'Frame from the waist up if the steps are shallow.',
    instructions: [
      'Sit forward on the step with both feet flat.',
      'Let your knees open a little and rest your hands on your legs.',
      'Lift your chin and lean your torso slightly forward.',
    ],
    sceneTags: [
      'stairs',
      'seated',
      'urban',
      'architecture',
      'street',
      'editorial',
      'grounded',
      'warm',
      'bright',
    ],
    heightFraction: 0.48,
    compositionOffset: 0.02,
    isSeated: true,
    rig: const PoseRig(
      torsoLean: 4,
      headTilt: 4,
      leftArm: ArmSpec(24, 4),
      rightArm: ArmSpec(-24, -4),
      leftLeg: LegSpec(70, -58),
      rightLeg: LegSpec(-70, 58),
    ),
  );

  static final TargetPose chinRest = _pose(
    id: 'chin_rest',
    name: 'Café Chin Rest',
    category: 'Café',
    mood: 'Soft & candid',
    description:
        'A quiet, thoughtful pose for café corners. One hand comes up to the '
        'chin while the other arm stays relaxed.',
    handGuidance: 'Rest your chin lightly on one hand without squashing it.',
    legGuidance: 'Keep your feet close together and your knees relaxed.',
    framingInstruction: 'Frame at chest height with the table out of shot.',
    instructions: [
      'Bring one hand up to your chin.',
      'Rest your elbow near your waist, not high in the air.',
      'Tilt your head a few degrees towards the hand.',
    ],
    sceneTags: [
      'cafe',
      'indoor',
      'portrait',
      'candid',
      'restaurant',
      'table',
      'soft',
      'warm',
      'lowlight',
      'window',
    ],
    heightFraction: 0.68,
    compositionOffset: 0.045,
    isSeated: false,
    rig: const PoseRig(
      torsoLean: 5,
      headTilt: -10,
      leftArm: ArmSpec(20, -140),
      rightArm: ArmSpec(-6, 62),
      leftLeg: LegSpec(-6, 4),
      rightLeg: LegSpec(4, -4),
    ),
  );

  static final TargetPose peacePop = _pose(
    id: 'peace_pop',
    name: 'Peace & Pop',
    category: 'Playful',
    mood: 'Cute & spontaneous',
    description:
        'A cheeky peace sign with one knee popped inward. Fun, young and full '
        'of movement.',
    handGuidance: 'Make a peace sign and hold it beside your cheek.',
    legGuidance: 'Pop one knee inward and keep the other leg straight.',
    framingInstruction: 'Keep the peace sign clear of your face.',
    instructions: [
      'Hold a peace sign beside your cheek.',
      'Pop one knee inward and rise onto the ball of that foot.',
      'Tilt your head towards the peace sign.',
    ],
    sceneTags: [
      'garden',
      'beach',
      'playful',
      'candid',
      'outdoor',
      'nature',
      'travel',
      'bright',
      'warm',
      'versatile',
    ],
    heightFraction: 0.70,
    compositionOffset: -0.025,
    isSeated: false,
    rig: const PoseRig(
      torsoLean: -3,
      headTilt: 8,
      leftArm: ArmSpec(-8, 30),
      rightArm: ArmSpec(148, -65, wrist: 30),
      leftLeg: LegSpec(-18, 35),
      rightLeg: LegSpec(8, -6),
    ),
  );

  static final TargetPose overShoulder = _pose(
    id: 'over_shoulder',
    name: 'Over the Shoulder',
    category: 'Editorial',
    mood: 'Quiet & magnetic',
    description:
        'A soft turn of the head gives this simple standing pose a cinematic, '
        'over-the-shoulder feeling.',
    handGuidance: 'Let both arms hang loosely, slightly away from your body.',
    legGuidance: 'Stagger your feet and put your weight on the back leg.',
    framingInstruction:
        'Leave negative space on the side you are looking toward.',
    instructions: [
      'Stagger your feet and shift your weight back.',
      'Turn your head gently over one shoulder.',
      'Keep your shoulders relaxed and your arms loose.',
    ],
    sceneTags: [
      'street',
      'wall',
      'minimal',
      'editorial',
      'urban',
      'portrait',
      'indoor',
      'soft',
      'lowlight',
      'window',
    ],
    heightFraction: 0.72,
    compositionOffset: 0.05,
    isSeated: false,
    rig: const PoseRig(
      torsoLean: -8,
      headTilt: 18,
      leftArm: ArmSpec(-12, 15),
      rightArm: ArmSpec(10, -14),
      leftLeg: LegSpec(-8, 10),
      rightLeg: LegSpec(14, -18),
    ),
  );

  static final TargetPose beachStroll = _pose(
    id: 'beach_stroll',
    name: 'Beach Stroll',
    category: 'Travel',
    mood: 'Airy & carefree',
    description:
        'A mid-stride walking pose with one hand lifted towards your hair. '
        'Made for sand, promenades and golden hour.',
    handGuidance: 'Lift one hand towards your hair, elbow soft.',
    legGuidance: 'Take a long step and keep the back heel lifted.',
    framingInstruction:
        'Step into the frame from one edge to suggest movement.',
    instructions: [
      'Take a long, relaxed step forward.',
      'Lift one hand towards your hair.',
      'Look slightly away from the camera and let the wind do the rest.',
    ],
    sceneTags: [
      'beach',
      'water',
      'outdoor',
      'airy',
      'travel',
      'garden',
      'nature',
      'bright',
      'warm',
      'candid',
    ],
    heightFraction: 0.68,
    compositionOffset: 0.03,
    isSeated: false,
    rig: const PoseRig(
      torsoLean: 2,
      headTilt: -5,
      leftArm: ArmSpec(-14, 18),
      rightArm: ArmSpec(35, -55),
      leftLeg: LegSpec(22, -12),
      rightLeg: LegSpec(-16, 24),
    ),
  );

  static final TargetPose summit = _pose(
    id: 'summit',
    name: 'Summit',
    category: 'Travel',
    mood: 'Wide & triumphant',
    description:
        'Arms open wide against a big landscape. The pose is simple, graphic '
        'and reads beautifully in small thumbnails.',
    handGuidance: 'Open both arms wide at shoulder height, palms forward.',
    legGuidance: 'Plant your feet wider than your hips and root down.',
    framingInstruction: 'Use a wide frame or step back to fit both hands.',
    instructions: [
      'Open both arms out wide at shoulder height.',
      'Step your feet wider than your hips.',
      'Lift your chin and soften your shoulders.',
    ],
    sceneTags: [
      'mountain',
      'landscape',
      'travel',
      'outdoor',
      'nature',
      'wide',
      'beach',
      'bright',
      'airy',
      'editorial',
    ],
    heightFraction: 0.60,
    compositionOffset: 0,
    isSeated: false,
    rig: const PoseRig(
      headTilt: -8,
      leftArm: ArmSpec(-95, 8),
      rightArm: ArmSpec(95, -8),
      leftLeg: LegSpec(-16, 3),
      rightLeg: LegSpec(16, -3),
    ),
  );

  static final TargetPose wallLean = _pose(
    id: 'wall_lean',
    name: 'Wall Lean',
    category: 'Editorial',
    mood: 'Low-key & cool',
    description:
        'Lean into a clean wall with your arms folded. Minimal effort, maximum '
        'attitude.',
    handGuidance: 'Fold your arms loosely across your waist.',
    legGuidance:
        'Cross one leg over the other and let the wall take your weight.',
    framingInstruction:
        'Keep the wall line vertical and leave space beside you.',
    instructions: [
      'Lean one shoulder gently against a wall.',
      'Fold your arms loosely across your waist.',
      'Cross one leg over the other and look slightly past the lens.',
    ],
    sceneTags: [
      'wall',
      'minimal',
      'indoor',
      'editorial',
      'street',
      'portrait',
      'urban',
      'lowlight',
      'cool',
      'architecture',
    ],
    heightFraction: 0.72,
    compositionOffset: 0.05,
    isSeated: false,
    rig: const PoseRig(
      torsoLean: -10,
      headTilt: 8,
      leftArm: ArmSpec(-8, -95),
      rightArm: ArmSpec(4, -100),
      leftLeg: LegSpec(-20, 46),
      rightLeg: LegSpec(8, -4),
    ),
  );

  static final TargetPose hairTouch = _pose(
    id: 'hair_touch',
    name: 'Soft Hair Touch',
    category: 'Portrait',
    mood: 'Soft & romantic',
    description:
        'A gentle hand in the hair and a tilted head make a timeless portrait '
        'pose that flatters every face shape.',
    handGuidance: 'Rest one hand lightly at your hairline, elbow open.',
    legGuidance: 'Keep your feet close and shift your weight onto one hip.',
    framingInstruction: 'Frame a little closer, from the waist up.',
    instructions: [
      'Bring one hand up to your hairline.',
      'Tilt your head gently away from the hand.',
      'Shift your weight onto one hip and relax the other arm.',
    ],
    sceneTags: [
      'indoor',
      'cafe',
      'portrait',
      'soft',
      'window',
      'warm',
      'lowlight',
      'garden',
      'romantic',
      'versatile',
    ],
    heightFraction: 0.68,
    compositionOffset: -0.035,
    isSeated: false,
    rig: const PoseRig(
      torsoLean: 4,
      headTilt: -12,
      leftArm: ArmSpec(-14, 55),
      rightArm: ArmSpec(-35, 175, wrist: 10),
      leftLeg: LegSpec(-10, 10),
      rightLeg: LegSpec(8, -8),
    ),
  );

  static final TargetPose kneePop = _pose(
    id: 'knee_pop',
    name: 'Knee Pop',
    category: 'Casual',
    mood: 'Easy & modern',
    description:
        'A relaxed casual stance with one knee popped inward. Hands stay low '
        'so the shape reads clean and unposed.',
    handGuidance: 'Let your hands hang low, close to your thighs.',
    legGuidance: 'Pop one knee inward and keep the other leg straight.',
    framingInstruction: 'Centre yourself and leave a little headroom.',
    instructions: [
      'Pop one knee inward and rest on the ball of that foot.',
      'Let both hands hang low beside your thighs.',
      'Drop one shoulder and keep your gaze soft.',
    ],
    sceneTags: [
      'street',
      'casual',
      'urban',
      'candid',
      'outdoor',
      'indoor',
      'versatile',
      'bright',
      'warm',
      'garden',
    ],
    heightFraction: 0.72,
    compositionOffset: 0,
    isSeated: false,
    rig: const PoseRig(
      torsoLean: -3,
      headTilt: 5,
      leftArm: ArmSpec(-5, -22),
      rightArm: ArmSpec(5, 22),
      leftLeg: LegSpec(-16, 46),
      rightLeg: LegSpec(6, -5),
    ),
  );

  static final TargetPose crossLegged = _pose(
    id: 'cross_legged',
    name: 'Cross-Legged Calm',
    category: 'Seated',
    mood: 'Soft & grounded',
    description:
        'Sit on the floor with your legs loosely crossed and your hands resting '
        'near your knees. Calm, editorial and very comfortable.',
    handGuidance:
        'Rest your hands on your knees or let them fall to the floor.',
    legGuidance: 'Cross your ankles loosely and let your knees fall open.',
    framingInstruction:
        'Get low and frame from just above your head to the floor.',
    instructions: [
      'Sit on the floor and cross your ankles loosely.',
      'Let your knees fall open and rest your hands near them.',
      'Lengthen your spine and soften your shoulders.',
    ],
    sceneTags: [
      'indoor',
      'garden',
      'seated',
      'soft',
      'calm',
      'portrait',
      'warm',
      'lowlight',
      'nature',
      'aesthetic',
    ],
    heightFraction: 0.44,
    compositionOffset: 0,
    isSeated: true,
    rig: const PoseRig(
      torsoLean: 3,
      headTilt: 6,
      leftArm: ArmSpec(18, 12),
      rightArm: ArmSpec(-18, -12),
      leftLeg: LegSpec(50, -118),
      rightLeg: LegSpec(-50, 118),
    ),
  );

  static final List<TargetPose> poses = List.unmodifiable([
    softStand,
    handOnHip,
    waveHello,
    sunStretch,
    crossedLegs,
    stepSit,
    chinRest,
    peacePop,
    overShoulder,
    beachStroll,
    summit,
    wallLean,
    hairTouch,
    kneePop,
    crossLegged,
  ]);

  static TargetPose get defaultPose => softStand;

  static List<String> get categories {
    final values = <String>{'All'};
    for (final pose in poses) {
      values.add(pose.category);
    }
    return values.toList(growable: false);
  }

  static TargetPose? byId(String id) {
    for (final pose in poses) {
      if (pose.id == id) return pose;
    }
    return null;
  }

  static List<TargetPose> search(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return poses;
    return poses
        .where(
          (pose) =>
              pose.name.toLowerCase().contains(q) ||
              pose.category.toLowerCase().contains(q) ||
              pose.mood.toLowerCase().contains(q) ||
              pose.sceneTags.any((tag) => tag.contains(q)),
        )
        .toList(growable: false);
  }

  /// Returns a list of problems. Empty means every rig is valid.
  static List<String> validate() {
    final problems = <String>[];
    for (final pose in poses) {
      if (pose.missingRequired.isNotEmpty) {
        problems.add('${pose.id}: missing ${pose.missingRequired.join(', ')}');
      }
      final points = pose.landmarks.values.toList();
      if (points.length < 20) {
        problems.add('${pose.id}: only ${points.length} landmarks');
      }
      for (final point in points) {
        if (!point.dx.isFinite || !point.dy.isFinite) {
          problems.add('${pose.id}: non-finite landmark');
          break;
        }
      }
      if (pose.heightFraction <= 0 || pose.heightFraction > 1) {
        problems.add('${pose.id}: bad height fraction');
      }
      if (pose.horizontalExtent <= 0 || !pose.horizontalExtent.isFinite) {
        problems.add('${pose.id}: bad horizontal extent');
      }
      final leftShoulder = pose.landmarks[PoseLandmarkType.leftShoulder];
      final rightShoulder = pose.landmarks[PoseLandmarkType.rightShoulder];
      final leftHip = pose.landmarks[PoseLandmarkType.leftHip];
      final rightHip = pose.landmarks[PoseLandmarkType.rightHip];
      if (leftShoulder != null &&
          rightShoulder != null &&
          (leftShoulder.dy - rightShoulder.dy).abs() > 0.12) {
        problems.add('${pose.id}: shoulders are too uneven');
      }
      if (leftHip != null && rightHip != null && leftHip.dy > 0.95) {
        problems.add('${pose.id}: hips below the body box');
      }
    }
    return problems;
  }

  static TargetPose _pose({
    required String id,
    required String name,
    required String category,
    required String mood,
    required String description,
    required String handGuidance,
    required String legGuidance,
    required String framingInstruction,
    required List<String> instructions,
    required List<String> sceneTags,
    required double heightFraction,
    required double compositionOffset,
    required bool isSeated,
    required PoseRig rig,
  }) {
    final result = rig.build();
    return TargetPose(
      id: id,
      name: name,
      category: category,
      mood: mood,
      description: description,
      handGuidance: handGuidance,
      legGuidance: legGuidance,
      framingInstruction: framingInstruction,
      instructions: instructions,
      sceneTags: sceneTags,
      landmarks: result.landmarks,
      heightFraction: heightFraction,
      compositionOffset: compositionOffset,
      isSeated: isSeated,
      horizontalExtent: result.horizontalExtent,
      headRadius: result.headRadius,
    );
  }
}
