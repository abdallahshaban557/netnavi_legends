import 'dart:math' as math;
import 'package:flutter_scene/scene.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vector_math/vector_math.dart' as vm;
import 'package:netnavi_legends/models/assistant_models.dart';
import 'package:netnavi_legends/models/navi_models.dart';
import 'package:netnavi_legends/scene/sculpted_geometry.dart';

/// Holds live references to an articulated 3D NetNavi node hierarchy so the
/// game loop can smoothly animate athletic combat stances, damped dashes,
/// elbow/knee flexion, torso twists, buster shots, blade slashes, hit stagger,
/// charging aura, barriers, and studio poses.
class NaviRig {
  NaviRig({
    required this.root,
    required this.bodyPivot,
    required this.torsoPivot,
    required this.headNode,
    required this.leftArmPivot,
    required this.leftElbowPivot,
    required this.rightArmPivot,
    required this.rightElbowPivot,
    required this.leftLegPivot,
    required this.leftKneePivot,
    required this.rightLegPivot,
    required this.rightKneePivot,
    required this.weaponNode,
    required this.backModuleNode,
    required this.barrierNode,
    required this.chargeAuraNode,
    required this.focusRingA,
    required this.focusRingB,
    required this.baseRingNode,
    required this.armorMaterials,
    required this.glowMaterials,
    required this.baseGlowColor,
  });

  final Node root;
  final Node bodyPivot;
  final Node torsoPivot;
  final Node headNode;
  final Node leftArmPivot;
  final Node leftElbowPivot;
  final Node rightArmPivot;
  final Node rightElbowPivot;
  final Node leftLegPivot;
  final Node leftKneePivot;
  final Node rightLegPivot;
  final Node rightKneePivot;
  final Node weaponNode;
  final Node backModuleNode;
  final Node barrierNode;
  final Node chargeAuraNode;
  final Node focusRingA;
  final Node focusRingB;
  final Node baseRingNode;
  final List<PhysicallyBasedMaterial> armorMaterials;
  final List<PhysicallyBasedMaterial> glowMaterials;
  final Color baseGlowColor;

  // Smoothed joint animation state (eliminates robotic single-frame snaps!)
  bool _poseInit = false;
  double _bodyY = 0.0;
  double _bodyPitch = 0.0;
  double _bodyRoll = 0.0;
  double _torsoYaw = 0.0;
  double _torsoPitch = 0.0;
  double _torsoRoll = 0.0;
  double _headYaw = 0.0;
  double _headPitch = 0.0;
  double _rArmYaw = 0.0;
  double _rArmPitch = 0.0;
  double _rArmRoll = 0.0;
  double _rElbow = 0.0;
  double _lArmYaw = 0.0;
  double _lArmPitch = 0.0;
  double _lArmRoll = 0.0;
  double _lElbow = 0.0;
  double _lHipPitch = 0.0;
  double _lHipRoll = 0.0;
  double _lKnee = 0.0;
  double _rHipPitch = 0.0;
  double _rHipRoll = 0.0;
  double _rKnee = 0.0;
  double _defeatProgress = 0.0;

  double _damp(double current, double target, double speed, double dt) {
    if (!_poseInit) return target;
    final t = 1.0 - math.exp(-speed * dt);
    return current + (target - current) * t;
  }

  /// Updates the articulated 3D pose for combat or studio presentation.
  void animate({
    required double time,
    double dt = 0.016,
    bool inCombat = false,
    double busterRecoil = 0.0,
    double swordSwing = 0.0,
    double hitFlash = 0.0,
    double chargeRatio = 0.0,
    bool hasBarrier = false,
    bool isReflector = false,
    double moveDash = 0.0,
    double dashDirX = 0.0,
    double dashForward = 0.0,
    double dashLateral = 0.0,
    double landSquash = 0.0,
    double opponentAngleYaw = 0.0,
    bool stunned = false,
    NaviEmote emote = NaviEmote.idle,
    double emoteTimer = 0.0,
    bool defeated = false,
  }) {
    final safeDt = dt.clamp(0.001, 0.05);

    if (defeated) {
      _defeatProgress = (_defeatProgress + safeDt * 2.8).clamp(0.0, 1.0);
      final ease = 1.0 - math.pow(1.0 - _defeatProgress, 3).toDouble();
      bodyPivot.position = vm.Vector3(0, -0.34 * ease, -0.14 * ease);
      bodyPivot.rotation = vm.Quaternion.euler(0.15 * ease, 0.42 * ease, 0.12 * ease);
      bodyPivot.scale = vm.Vector3.all(1.0);
      torsoPivot.rotation = vm.Quaternion.euler(0, 0.58 * ease, 0);
      headNode.rotation = vm.Quaternion.euler(0, 0.45 * ease, 0.15 * ease);
      leftLegPivot.rotation = vm.Quaternion.euler(0, -1.15 * ease, -0.12);
      leftKneePivot.rotation = vm.Quaternion.euler(0, 1.85 * ease, 0);
      rightLegPivot.rotation = vm.Quaternion.euler(0, -0.85 * ease, 0.15);
      rightKneePivot.rotation = vm.Quaternion.euler(0, 1.65 * ease, 0);
      leftArmPivot.rotation = vm.Quaternion.euler(0, 0.25 * ease, -0.35 * ease);
      leftElbowPivot.rotation = vm.Quaternion.euler(0, -0.45 * ease, 0);
      rightArmPivot.rotation = vm.Quaternion.euler(0, 0.35 * ease, 0.40 * ease);
      rightElbowPivot.rotation = vm.Quaternion.euler(0, -0.35 * ease, 0);
      barrierNode.visible = false;
      chargeAuraNode.visible = false;
      return;
    }
    _defeatProgress = 0.0;

    // Smooth parabolic dash hop (only lifts gently when moving between tiles)
    final dashArc = math.sin(moveDash * math.pi);
    final dashHop = dashArc * 0.11;
    final celebrateHop = emote == NaviEmote.celebrate && emoteTimer > 0
        ? math.sin(emoteTimer * 10.0).abs() * 0.16
        : 0.0;

    // Normalize directional dash signals (supports legacy dashDirX + full 2D forward/lateral)
    final fwdDash = dashForward != 0.0 ? dashForward : dashDirX;
    final latDash = dashLateral;

    // ---- TARGET JOINT ANGLES ----
    double targetBodyY;
    double targetBodyPitch;
    double targetBodyRoll;
    double targetTorsoYaw;
    double targetTorsoPitch;
    double targetTorsoRoll;
    double targetHeadYaw;
    double targetHeadPitch;
    double targetRArmYaw;
    double targetRArmPitch;
    double targetRArmRoll;
    double targetRElbow;
    double targetLArmYaw;
    double targetLArmPitch;
    double targetLArmRoll;
    double targetLElbow;
    double targetLHipPitch;
    double targetLHipRoll;
    double targetLKnee;
    double targetRHipPitch;
    double targetRHipRoll;
    double targetRKnee;

    if (inCombat) {
      // Dynamic athletic fighting stance with living breathing rhythm & weight shift!
      final rhythm = math.sin(time * 4.4);
      final slowShift = math.sin(time * 2.2);
      final stanceCrouch = 0.28 + rhythm * 0.035 + landSquash * 0.28;

      // Grounded hip drop compensating for knee bend + landing squash + agile hop
      targetBodyY = -0.055 - landSquash * 0.055 + rhythm * 0.014 + dashHop;

      // Lean body naturally into 2D dash momentum (forward/back pitch + lateral strafe roll)
      targetBodyPitch = (fwdDash * dashArc * 0.24) - hitFlash * 0.20;
      targetBodyRoll = (-latDash * dashArc * 0.26) +
          slowShift * 0.03 +
          (hitFlash > 0 ? math.sin(time * 50) * 0.10 * hitFlash : 0.0);

      // Upper torso: tactical angled boxing stance, tracking opponent + twisting into attacks
      targetTorsoYaw = 0.22 + (opponentAngleYaw * 0.35).clamp(-0.28, 0.28) + slowShift * 0.04;
      targetTorsoPitch = 0.10 + (fwdDash * dashArc * 0.12) - hitFlash * 0.18;
      targetTorsoRoll = -latDash * dashArc * 0.12;

      // Head locked smoothly onto opponent (or dazed sway when stunned)
      targetHeadYaw = stunned
          ? math.sin(time * 8.5) * 0.42
          : (-0.18 + (opponentAngleYaw * 0.55).clamp(-0.42, 0.42));
      targetHeadPitch = stunned
          ? 0.18 + math.sin(time * 6.0) * 0.08
          : (-0.06 + hitFlash * 0.22);

      // Combat ready arms: right weapon poised forward with natural elbow bend, left guard up!
      targetRArmYaw = -0.10;
      targetRArmPitch = -0.58 + rhythm * 0.04;
      targetRArmRoll = 0.18;
      targetRElbow = 0.62 - rhythm * 0.04;

      targetLArmYaw = 0.22;
      targetLArmPitch = -0.52 - rhythm * 0.05;
      targetLArmRoll = -0.22;
      targetLElbow = 0.92 + rhythm * 0.05;

      // Legs: athletic split stance with real bent knees + directional dash stride!
      final strideFwd = fwdDash * dashArc * 0.46;
      final strideLat = latDash * dashArc * 0.26;
      targetLHipPitch = -0.24 - stanceCrouch * 0.45 + strideFwd;
      targetLHipRoll = -0.09 - strideLat * 0.5;
      targetLKnee = stanceCrouch * 1.15 + dashArc * 0.28;

      targetRHipPitch = 0.06 - stanceCrouch * 0.38 - strideFwd;
      targetRHipRoll = 0.09 + strideLat * 0.5;
      targetRKnee = stanceCrouch * 1.05 + dashArc * 0.22;

      // ---- COMBAT ATTACK & REACTION OVERRIDES (blended smoothly!) ----
      if (swordSwing > 0.01) {
        // 3-phase slash: brief wind-up -> explosive diagonal cleave -> follow-through!
        final p = 1.0 - swordSwing; // 0..1
        final swingEase = p < 0.22
            ? -(p / 0.22) * 0.45 // quick athletic wind-up
            : -0.45 + math.sin(((p - 0.22) / 0.78).clamp(0.0, 1.0) * math.pi * 0.5) * 1.95;
        targetTorsoYaw = -0.48 + swingEase * 0.72;
        targetTorsoPitch = 0.18 + math.sin(p * math.pi) * 0.14;
        targetRArmYaw = -0.85 + swingEase * 1.35;
        targetRArmPitch = -1.28 + swingEase * 0.22;
        targetRArmRoll = 0.48 - swingEase * 0.55;
        targetRElbow = 0.22 + (1.0 - math.sin(p * math.pi)) * 0.35;
        // Off-hand pulls back for athletic rotational counterbalance
        targetLArmYaw = 0.35;
        targetLArmPitch = 0.15;
        targetLArmRoll = -0.45;
        targetLElbow = 0.65;
      } else if (busterRecoil > 0.01 || chargeRatio > 0.05) {
        // Extended aiming posture + crisp physical kickback recoil
        final recoilCurve = math.pow(busterRecoil, 1.4).toDouble();
        final aimBlend = math.max(chargeRatio > 0.05 ? 1.0 : 0.0, (busterRecoil * 1.4).clamp(0.0, 1.0));
        targetTorsoYaw = 0.36 * aimBlend + recoilCurve * 0.18;
        targetTorsoPitch = 0.06 - recoilCurve * 0.12;
        targetRArmYaw = -0.14 * aimBlend;
        targetRArmPitch = -1.36 - recoilCurve * 0.24;
        targetRArmRoll = 0.08 + recoilCurve * 0.06;
        targetRElbow = 0.14 + recoilCurve * 0.36;
        // Left arm braces backward during fire/charge
        targetLArmPitch = -0.20 + recoilCurve * 0.22;
        targetLArmRoll = -0.34;
        targetLElbow = 0.78;
      }

      if (hitFlash > 0.08) {
        // Natural staggered flinch when struck
        targetRArmRoll += 0.32 * hitFlash;
        targetLArmRoll -= 0.36 * hitFlash;
        targetRElbow += 0.25 * hitFlash;
        targetLElbow += 0.20 * hitFlash;
        targetLKnee += 0.22 * hitFlash;
        targetRKnee += 0.22 * hitFlash;
      }
    } else {
      // Calm, grounded hero presentation stance (Roster Showcase & Navi Lab 3D)
      final breathe = math.sin(time * 2.4);
      targetBodyY = breathe * 0.012 + dashHop + celebrateHop;
      targetBodyPitch = hitFlash > 0 ? -0.20 * hitFlash : 0.015 * math.sin(time * 1.8);
      targetBodyRoll = (-fwdDash * moveDash * 0.22) +
          (hitFlash > 0 ? math.sin(time * 55) * 0.12 * hitFlash : 0.0);

      targetTorsoYaw = math.sin(time * 1.2) * 0.04;
      targetTorsoPitch = breathe * 0.015;
      targetTorsoRoll = 0.0;

      targetHeadYaw = math.sin(time * 1.1) * 0.08;
      targetHeadPitch = math.sin(time * 1.7) * 0.025;
      if (emote == NaviEmote.scan && emoteTimer > 0) {
        targetHeadYaw = math.sin(time * 6.0) * 0.45;
        targetHeadPitch = -0.08;
      } else if (emote == NaviEmote.wave && emoteTimer > 0) {
        targetHeadYaw = 0.16;
        targetHeadPitch = -0.05;
      }

      // Natural slightly relaxed arms with soft elbow bend (not stiff sticks!)
      targetRArmYaw = -0.05;
      targetRArmPitch = -0.14 + breathe * 0.03;
      targetRArmRoll = 0.12;
      targetRElbow = 0.18;

      targetLArmYaw = 0.05;
      targetLArmPitch = 0.06 - breathe * 0.03;
      targetLArmRoll = -0.13;
      targetLElbow = 0.22;

      if (emote == NaviEmote.wave && emoteTimer > 0) {
        final waveOsc = math.sin(time * 14.0) * 0.35;
        targetLArmYaw = 0.0;
        targetLArmPitch = -0.30;
        targetLArmRoll = -2.45 + waveOsc;
        targetLElbow = 0.45;
      } else if (emote == NaviEmote.celebrate && emoteTimer > 0) {
        targetLArmPitch = -0.25;
        targetLArmRoll = -2.65;
        targetLElbow = 0.25;
        targetRArmPitch = -0.25;
        targetRArmRoll = 2.65;
        targetRElbow = 0.25;
      } else if (emote == NaviEmote.focusSync) {
        targetLArmYaw = 0.35;
        targetLArmPitch = -0.85;
        targetLArmRoll = -0.30;
        targetLElbow = 0.55;
        targetRArmYaw = -0.35;
        targetRArmPitch = -0.85;
        targetRArmRoll = 0.30;
        targetRElbow = 0.55;
      } else if (emote == NaviEmote.charge && emoteTimer > 0) {
        targetRArmYaw = 0.22;
        targetRArmPitch = -1.32;
        targetRArmRoll = 0.12;
        targetRElbow = 0.15;
      }

      // Subtle natural planted stance with slight athletic knee ease
      targetLHipPitch = -0.03;
      targetLHipRoll = -0.05;
      targetLKnee = 0.06;
      targetRHipPitch = 0.03;
      targetRHipRoll = 0.05;
      targetRKnee = 0.06;
    }

    // ---- SMOOTH DAMPED INTERPOLATION ACROSS ALL JOINTS ----
    final bodySpeed = inCombat ? 18.0 : 12.0;
    final limbSpeed = (swordSwing > 0.01 || busterRecoil > 0.15) ? 28.0 : 15.0;

    _bodyY = _damp(_bodyY, targetBodyY, bodySpeed, safeDt);
    _bodyPitch = _damp(_bodyPitch, targetBodyPitch, bodySpeed, safeDt);
    _bodyRoll = _damp(_bodyRoll, targetBodyRoll, bodySpeed, safeDt);
    _torsoYaw = _damp(_torsoYaw, targetTorsoYaw, limbSpeed, safeDt);
    _torsoPitch = _damp(_torsoPitch, targetTorsoPitch, bodySpeed, safeDt);
    _torsoRoll = _damp(_torsoRoll, targetTorsoRoll, bodySpeed, safeDt);
    _headYaw = _damp(_headYaw, targetHeadYaw, 14.0, safeDt);
    _headPitch = _damp(_headPitch, targetHeadPitch, 14.0, safeDt);

    _rArmYaw = _damp(_rArmYaw, targetRArmYaw, limbSpeed, safeDt);
    _rArmPitch = _damp(_rArmPitch, targetRArmPitch, limbSpeed, safeDt);
    _rArmRoll = _damp(_rArmRoll, targetRArmRoll, limbSpeed, safeDt);
    _rElbow = _damp(_rElbow, targetRElbow, limbSpeed, safeDt);

    _lArmYaw = _damp(_lArmYaw, targetLArmYaw, limbSpeed, safeDt);
    _lArmPitch = _damp(_lArmPitch, targetLArmPitch, limbSpeed, safeDt);
    _lArmRoll = _damp(_lArmRoll, targetLArmRoll, limbSpeed, safeDt);
    _lElbow = _damp(_lElbow, targetLElbow, limbSpeed, safeDt);

    _lHipPitch = _damp(_lHipPitch, targetLHipPitch, bodySpeed, safeDt);
    _lHipRoll = _damp(_lHipRoll, targetLHipRoll, bodySpeed, safeDt);
    _lKnee = _damp(_lKnee, targetLKnee, bodySpeed, safeDt);
    _rHipPitch = _damp(_rHipPitch, targetRHipPitch, bodySpeed, safeDt);
    _rHipRoll = _damp(_rHipRoll, targetRHipRoll, bodySpeed, safeDt);
    _rKnee = _damp(_rKnee, targetRKnee, bodySpeed, safeDt);
    _poseInit = true;

    bodyPivot.position = vm.Vector3(0, _bodyY, 0);
    bodyPivot.scale = vm.Vector3.all(1.0);
    bodyPivot.rotation = vm.Quaternion.euler(0, _bodyPitch, _bodyRoll);
    torsoPivot.rotation = vm.Quaternion.euler(_torsoYaw, _torsoPitch, _torsoRoll);
    headNode.rotation = vm.Quaternion.euler(_headYaw, _headPitch, 0);

    rightArmPivot.rotation = vm.Quaternion.euler(_rArmYaw, _rArmPitch, _rArmRoll);
    rightElbowPivot.rotation = vm.Quaternion.euler(0, -_rElbow, 0);

    leftArmPivot.rotation = vm.Quaternion.euler(_lArmYaw, _lArmPitch, _lArmRoll);
    leftElbowPivot.rotation = vm.Quaternion.euler(0, -_lElbow, 0);

    leftLegPivot.rotation = vm.Quaternion.euler(0.05, _lHipPitch, _lHipRoll);
    leftKneePivot.rotation = vm.Quaternion.euler(0, _lKnee, 0);

    rightLegPivot.rotation = vm.Quaternion.euler(-0.05, _rHipPitch, _rHipRoll);
    rightKneePivot.rotation = vm.Quaternion.euler(0, _rKnee, 0);

    // Back module gentle animation
    if (backModuleNode.name == 'back_halo') {
      backModuleNode.rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), time * 1.4);
    } else if (backModuleNode.name == 'back_wings') {
      final wingPulse = 1.0 + math.sin(time * 3.8) * 0.04;
      backModuleNode.scale = vm.Vector3(wingPulse, 1.0, 1.0);
    }

    // Base cyber ring spin
    baseRingNode.rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), time * 1.1);

    // Barrier dome
    barrierNode.visible = hasBarrier || isReflector;
    if (barrierNode.visible) {
      final pulse = 1.0 + math.sin(time * 8.0) * 0.035;
      barrierNode.scale = vm.Vector3.all(pulse);
      barrierNode.rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), time * 2.0);
    }

    // Charge aura
    chargeAuraNode.visible = chargeRatio > 0.08;
    if (chargeAuraNode.visible) {
      final auraScale = 0.55 + chargeRatio * 0.72 + math.sin(time * 22.0) * 0.07;
      chargeAuraNode.scale = vm.Vector3.all(auraScale);
      chargeAuraNode.rotation = vm.Quaternion.euler(time * 3.5, time * 5.0, 0);
    }

    // Focus Sync orbiting data rings
    final showFocus = emote == NaviEmote.focusSync;
    focusRingA.visible = showFocus;
    focusRingB.visible = showFocus;
    if (showFocus) {
      focusRingA.rotation = vm.Quaternion.euler(time * 1.4, 0.45, time * 0.7);
      focusRingB.rotation = vm.Quaternion.euler(-time * 1.8, -0.55, -time * 0.9);
    }

    // Hit flash highlight on armor
    if (hitFlash > 0.05) {
      final flashVec = vm.Vector4(1.4 * hitFlash, 0.35 * hitFlash, 0.35 * hitFlash, 1.0);
      for (final m in armorMaterials) {
        m.emissiveFactor = flashVec;
      }
    } else {
      final zero = vm.Vector4(0, 0, 0, 1);
      for (final m in armorMaterials) {
        m.emissiveFactor = zero;
      }
    }

    // Subtle emissive accent pulse (restrained so sculpted bevels stay crisp)
    final glowBoost = 0.70 + chargeRatio * 0.75 + (emote == NaviEmote.focusSync ? 0.32 : 0.0);
    final hdr = colorToHdrVec4(baseGlowColor, intensity: glowBoost);
    for (final gm in glowMaterials) {
      gm.emissiveFactor = hdr;
    }
  }
}

/// Procedurally constructs a realistic, anatomically sculpted 3D NetNavi in
/// `flutter_scene` using custom lofted armor, beveled plates, and layered PBR
/// materials (clearcoat anodized armor, satin trim, matte carbon undersuit,
/// machined titanium joints, and smoked visor glass).
class NaviMeshBuilder {
  static NaviRig build(NetNaviProfile profile) {
    // ---- LAYERED REALISTIC PBR MATERIALS ----
    // Primary anodized/painted armor with automotive clearcoat sheen
    final primaryMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(profile.primaryColor)
      ..metallicFactor = profile.metallic
      ..roughnessFactor = profile.roughness
      ..clearcoat = (0.55 - profile.roughness * 0.35).clamp(0.15, 0.65)
      ..clearcoatRoughness = (profile.roughness * 0.45).clamp(0.08, 0.35);

    // Secondary brushed armor trim
    final secondaryMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(profile.secondaryColor)
      ..metallicFactor = (profile.metallic * 0.85).clamp(0.18, 0.92)
      ..roughnessFactor = (profile.roughness + 0.14).clamp(0.22, 0.88)
      ..clearcoat = 0.20
      ..clearcoatRoughness = 0.32;

    // Matte dark carbon-weave undersuit for realistic material contrast
    final carbonUndersuitMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF151C2B))
      ..metallicFactor = 0.25
      ..roughnessFactor = 0.68;

    // Machined satin titanium/gunmetal for mechanical joints, bezels, & rails
    final titaniumJointMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF7D8DA6))
      ..metallicFactor = 0.88
      ..roughnessFactor = 0.24
      ..clearcoat = 0.25
      ..clearcoatRoughness = 0.18;

    // Natural skin material for sculpted face & jawline
    final faceSkinMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFFEBC5A8))
      ..metallicFactor = 0.0
      ..roughnessFactor = 0.56
      ..specular = 0.35;

    // Glossy smoked visor glass & optical housing
    final smokedGlassMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF0A1220))
      ..metallicFactor = 0.18
      ..roughnessFactor = 0.08
      ..clearcoat = 0.92
      ..clearcoatRoughness = 0.05;

    // Emissive cyber optics & energy cores
    final glowMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(profile.glowColor)
      ..metallicFactor = 0.08
      ..roughnessFactor = 0.20
      ..emissiveFactor = colorToHdrVec4(profile.glowColor, intensity: 0.72);

    // Bright ceramic-titanium accent (crests, blades, trim)
    final accentCeramicMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFFE8F1FA))
      ..metallicFactor = 0.42
      ..roughnessFactor = 0.22
      ..clearcoat = 0.48
      ..clearcoatRoughness = 0.14;

    final armorMaterials = [primaryMat, secondaryMat];
    final glowMaterials = [glowMat];

    final root = Node(name: 'navi_${profile.id}');
    final bodyPivot = Node(name: 'body_pivot');
    root.add(bodyPivot);

    // Subtle underfoot cyber-data ring (flush with pedestal)
    final baseRingNode = Node(
      name: 'base_ring',
      mesh: Mesh(
        TorusGeometry(radius: 0.42, tubeRadius: 0.015, radialSegments: 32, tubularSegments: 10),
        glowMat,
      ),
    )..position = vm.Vector3(0, 0.018, 0);
    root.add(baseRingNode);

    // Chassis proportion tuning
    final torsoScaleX = switch (profile.chassis) {
      ChassisStyle.aegis => 1.18,
      ChassisStyle.phantom => 0.88,
      ChassisStyle.striker => 1.0,
      ChassisStyle.techCore => 1.05,
    };
    final chestDepthScale = switch (profile.chassis) {
      ChassisStyle.aegis => 1.18,
      ChassisStyle.phantom => 0.90,
      ChassisStyle.striker => 1.0,
      ChassisStyle.techCore => 1.06,
    };

    // =========================================================================
    // 1. SCULPTED PELVIS, ABDOMEN & ANATOMICAL V-TAPERED TORSO
    // =========================================================================

    // Sculpted pelvis core with armored V-front & contoured rear
    final pelvis = Node(
      name: 'pelvis',
      mesh: Mesh(
        SculptedGeometry.loft(
          [
            LoftRing(y: -0.09, rx: 0.055, rzFront: 0.075, rzBack: 0.068, superellipse: 2.6, frontRidge: 0.014),
            LoftRing(y: -0.04, rx: 0.145 * torsoScaleX, rzFront: 0.105, rzBack: 0.105, superellipse: 3.0, frontRidge: 0.018),
            LoftRing(y: 0.04, rx: 0.168 * torsoScaleX, rzFront: 0.112, rzBack: 0.112, superellipse: 3.4, frontRidge: 0.012, hardEdge: true),
            LoftRing(y: 0.09, rx: 0.155 * torsoScaleX, rzFront: 0.102, rzBack: 0.104, superellipse: 3.0),
          ],
          segments: 24,
        ),
        secondaryMat,
      ),
    )..position = vm.Vector3(0, 0.82, 0);
    bodyPivot.add(pelvis);

    // Sculpted beveled belt buckle & side hip-armor faulds
    pelvis.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.beveledPlate(
            width: 0.11,
            height: 0.085,
            depth: 0.055,
            topWidthScale: 1.15,
            bevel: 0.012,
            frontCurve: 0.010,
          ),
          titaniumJointMat,
        ),
      )..position = vm.Vector3(0, 0.025, 0.112),
    );
    pelvis.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.beveledPlate(
            width: 0.062,
            height: 0.042,
            depth: 0.025,
            bevel: 0.006,
          ),
          glowMat,
        ),
      )..position = vm.Vector3(0, 0.025, 0.138),
    );
    for (final side in [-1.0, 1.0]) {
      // Angled contoured hip-skirt armor plates
      pelvis.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.055,
              height: 0.16,
              depth: 0.19,
              topWidthScale: 0.82,
              topDepthScale: 0.85,
              bevel: 0.011,
              superellipse: 3.4,
            ),
            primaryMat,
          ),
        )
          ..position = vm.Vector3(side * 0.168 * torsoScaleX, -0.015, 0.005)
          ..rotation = vm.Quaternion.euler(0, 0, side * 0.16),
      );
    }

    // Articulated upper-body pivot at waist so torso twists naturally during attacks & dashes
    final torsoPivot = Node(name: 'torso_pivot')..position = vm.Vector3(0, 0.90, 0);
    bodyPivot.add(torsoPivot);

    // Anatomical tapered carbon-weave abdomen/waist core (replaces straight cylinder!)
    final waist = Node(
      name: 'waist',
      mesh: Mesh(
        SculptedGeometry.loft(
          [
            LoftRing(y: -0.10, rx: 0.140 * torsoScaleX, rzFront: 0.095, rzBack: 0.098, zOffset: -0.004, superellipse: 2.4),
            LoftRing(y: -0.02, rx: 0.136 * torsoScaleX, rzFront: 0.102, rzBack: 0.096, zOffset: 0.004, superellipse: 2.3),
            LoftRing(y: 0.06, rx: 0.155 * torsoScaleX, rzFront: 0.112, rzBack: 0.104, zOffset: 0.006, superellipse: 2.5),
            LoftRing(y: 0.12, rx: 0.178 * torsoScaleX, rzFront: 0.122, rzBack: 0.112, zOffset: 0.004, superellipse: 2.7),
          ],
          segments: 24,
        ),
        carbonUndersuitMat,
      ),
    )..position = vm.Vector3(0, 0.09, 0);
    torsoPivot.add(waist);

    // Layered anatomical abdominal armor segments on front + spine plates on back
    for (var i = 0; i < 3; i++) {
      final yOff = -0.055 + i * 0.052;
      final wScale = 0.85 + i * 0.12;
      waist.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.16 * wScale * torsoScaleX,
              height: 0.044,
              depth: 0.036,
              topWidthScale: 1.08,
              bevel: 0.008,
              frontCurve: 0.010,
            ),
            secondaryMat,
          ),
        )..position = vm.Vector3(0, yOff, 0.098 + i * 0.006),
      );
      // Dorsal spine vertebrae segments
      waist.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.065,
              height: 0.042,
              depth: 0.034,
              bevel: 0.008,
            ),
            titaniumJointMat,
          ),
        )..position = vm.Vector3(0, yOff, -0.098 - i * 0.004),
      );
    }

    // Sculpted V-tapered anatomical chest & ribcage cuirass
    final chest = Node(
      name: 'chest',
      mesh: Mesh(
        SculptedGeometry.loft(
          [
            LoftRing(
              y: -0.15,
              rx: 0.168 * torsoScaleX,
              rzFront: 0.118 * chestDepthScale,
              rzBack: 0.110 * chestDepthScale,
              superellipse: 2.8,
            ),
            LoftRing(
              y: -0.06,
              rx: 0.205 * torsoScaleX,
              rzFront: 0.148 * chestDepthScale,
              rzBack: 0.128 * chestDepthScale,
              zOffset: 0.010,
              superellipse: 3.1,
              frontRidge: 0.018,
              backRidge: 0.012,
            ),
            LoftRing(
              y: 0.05,
              rx: 0.242 * torsoScaleX,
              rzFront: 0.162 * chestDepthScale,
              rzBack: 0.142 * chestDepthScale,
              zOffset: 0.014,
              superellipse: 3.3,
              frontRidge: 0.022,
              backRidge: 0.016,
              hardEdge: true,
            ),
            LoftRing(
              y: 0.13,
              rx: 0.228 * torsoScaleX,
              rzFront: 0.132 * chestDepthScale,
              rzBack: 0.130 * chestDepthScale,
              zOffset: 0.004,
              superellipse: 2.9,
              frontRidge: 0.010,
            ),
            LoftRing(
              y: 0.18,
              rx: 0.155 * torsoScaleX,
              rzFront: 0.098 * chestDepthScale,
              rzBack: 0.102 * chestDepthScale,
              zOffset: -0.006,
              superellipse: 2.4,
            ),
          ],
          segments: 28,
        ),
        primaryMat,
      ),
    )..position = vm.Vector3(0, 0.31, 0);
    torsoPivot.add(chest);

    // Sculpted armored collar gorget wrapping the base of the neck
    chest.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.curvedBand(
            radiusX: 0.115 * torsoScaleX,
            radiusZ: 0.105,
            height: 0.065,
            thickness: 0.024,
            arcRadians: math.pi * 1.45,
            topRadiusScale: 0.90,
            yCurveBow: -0.015,
            segments: 20,
          ),
          secondaryMat,
        ),
      )
        ..position = vm.Vector3(0, 0.165, -0.005)
        ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), math.pi),
    );

    // Mirrored sculpted pectoral armor plates & clavicle ridges
    for (final side in [-1.0, 1.0]) {
      final pecPlate = Node(
        mesh: Mesh(
          SculptedGeometry.beveledPlate(
            width: 0.155 * torsoScaleX,
            height: 0.145,
            depth: 0.052,
            topWidthScale: 1.12,
            topDepthScale: 0.78,
            bevel: 0.012,
            frontCurve: 0.014,
            superellipse: 3.4,
          ),
          profile.chassis == ChassisStyle.aegis ? secondaryMat : primaryMat,
        ),
      )
        ..position = vm.Vector3(side * 0.105 * torsoScaleX, 0.035, 0.132 * chestDepthScale)
        ..rotation = vm.Quaternion.euler(side * 0.24, -0.14, -side * 0.08);
      chest.add(pecPlate);

      // Subtle titanium intake vent accent beneath pectoral
      chest.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.075 * torsoScaleX,
              height: 0.024,
              depth: 0.028,
              bevel: 0.005,
            ),
            titaniumJointMat,
          ),
        )
          ..position = vm.Vector3(side * 0.13 * torsoScaleX, -0.055, 0.125 * chestDepthScale)
          ..rotation = vm.Quaternion.euler(side * 0.32, 0.12, side * 0.15),
      );

      // Shoulder-blade / clavicle bridge trim
      chest.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.072,
              height: 0.048,
              depth: 0.21 * chestDepthScale,
              topWidthScale: 0.75,
              bevel: 0.009,
            ),
            secondaryMat,
          ),
        )
          ..position = vm.Vector3(side * 0.145 * torsoScaleX, 0.142, 0.0)
          ..rotation = vm.Quaternion.euler(0, 0, -side * 0.26),
      );
    }

    // Chassis-specific chest core & armor styling
    if (profile.chassis == ChassisStyle.aegis) {
      // Heavy fortress collar brow & armored core shield
      chest.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.44,
              height: 0.095,
              depth: 0.12,
              topWidthScale: 0.88,
              bevel: 0.014,
              frontCurve: 0.018,
            ),
            secondaryMat,
          ),
        )..position = vm.Vector3(0, 0.145, 0.09),
      );
      chest.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.15,
              height: 0.13,
              depth: 0.042,
              topWidthScale: 1.18,
              bevel: 0.012,
            ),
            titaniumJointMat,
          ),
        )..position = vm.Vector3(0, 0.02, 0.185),
      );
      chest.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.095,
              height: 0.082,
              depth: 0.025,
              topWidthScale: 1.15,
              bevel: 0.008,
            ),
            glowMat,
          ),
        )..position = vm.Vector3(0, 0.02, 0.205),
      );
    } else if (profile.chassis == ChassisStyle.techCore) {
      // Recessed multi-ring overdrive reactor bezel + glowing energy sphere
      chest.add(
        Node(
          mesh: Mesh(
            TorusGeometry(radius: 0.092, tubeRadius: 0.022, radialSegments: 24, tubularSegments: 12),
            titaniumJointMat,
          ),
        )
          ..position = vm.Vector3(0, 0.025, 0.168)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi / 2),
      );
      chest.add(
        Node(
          mesh: Mesh(
            TorusGeometry(radius: 0.068, tubeRadius: 0.010, radialSegments: 20, tubularSegments: 8),
            secondaryMat,
          ),
        )
          ..position = vm.Vector3(0, 0.025, 0.178)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi / 2),
      );
      chest.add(
        Node(
          mesh: Mesh(SphereGeometry(radius: 0.058, segments: 20, rings: 14), glowMat),
        )..position = vm.Vector3(0, 0.025, 0.170),
      );
    } else {
      // Sculpted hexagonal Navi Emblem bezel + recessed glowing core
      chest.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.loft(
              [
                const LoftRing(y: -0.024, rx: 0.088, rz: 0.088, superellipse: 2.2),
                const LoftRing(y: 0.008, rx: 0.084, rz: 0.084, superellipse: 2.2, hardEdge: true),
                const LoftRing(y: 0.022, rx: 0.068, rz: 0.068, superellipse: 2.2),
              ],
              segments: 6,
            ),
            titaniumJointMat,
          ),
        )
          ..position = vm.Vector3(0, 0.028, 0.160 * chestDepthScale)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi / 2),
      );
      chest.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.loft(
              [
                const LoftRing(y: -0.014, rx: 0.058, rz: 0.058, superellipse: 2.0),
                const LoftRing(y: 0.014, rx: 0.048, rz: 0.048, superellipse: 2.0),
              ],
              segments: 6,
            ),
            glowMat,
          ),
        )
          ..position = vm.Vector3(0, 0.028, 0.175 * chestDepthScale)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi / 2),
      );
    }

    // =========================================================================
    // 2. ANATOMICAL NECK, SCULPTED HEAD/JAW & CONTOURED ARMORED HELMET
    // =========================================================================
    final headNode = Node(name: 'head')..position = vm.Vector3(0, 0.62, 0.008);
    torsoPivot.add(headNode);

    // Sculpted anatomical neck + twin titanium tendon struts
    headNode.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            [
              const LoftRing(y: -0.155, rx: 0.072, rzFront: 0.068, rzBack: 0.072, zOffset: -0.010),
              const LoftRing(y: -0.095, rx: 0.060, rzFront: 0.058, rzBack: 0.064, zOffset: -0.004),
              const LoftRing(y: -0.040, rx: 0.062, rzFront: 0.062, rzBack: 0.066, zOffset: 0.0),
            ],
            segments: 18,
          ),
          carbonUndersuitMat,
        ),
      ),
    );
    for (final side in [-1.0, 1.0]) {
      headNode.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.022,
              height: 0.10,
              depth: 0.022,
              bevel: 0.004,
            ),
            titaniumJointMat,
          ),
        )
          ..position = vm.Vector3(side * 0.052, -0.105, 0.022)
          ..rotation = vm.Quaternion.euler(0, 0.12, side * 0.16),
      );
    }

    // Sculpted anatomical head/face with real chin, jawline, cheekbones & brow
    headNode.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            [
              const LoftRing(y: -0.102, rx: 0.032, rzFront: 0.058, rzBack: 0.042, zOffset: 0.036, superellipse: 2.0, frontRidge: 0.008),
              const LoftRing(y: -0.076, rx: 0.068, rzFront: 0.095, rzBack: 0.072, zOffset: 0.024, superellipse: 2.2, frontRidge: 0.012),
              const LoftRing(y: -0.038, rx: 0.096, rzFront: 0.112, rzBack: 0.096, zOffset: 0.014, superellipse: 2.1, frontRidge: 0.010),
              const LoftRing(y: 0.004, rx: 0.108, rzFront: 0.118, rzBack: 0.112, zOffset: 0.006, superellipse: 2.1, frontRidge: 0.008),
              const LoftRing(y: 0.052, rx: 0.110, rzFront: 0.116, rzBack: 0.118, zOffset: 0.0, superellipse: 2.1),
              const LoftRing(y: 0.098, rx: 0.096, rzFront: 0.100, rzBack: 0.108, zOffset: -0.008, superellipse: 2.0),
              const LoftRing(y: 0.128, rx: 0.058, rzFront: 0.064, rzBack: 0.070, zOffset: -0.010, superellipse: 2.0),
            ],
            segments: 24,
          ),
          faceSkinMat,
        ),
      ),
    );

    // Subtle sculpted nose bridge contour (adds dramatic facial 3D depth under key light)
    headNode.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.beveledPlate(
            width: 0.022,
            height: 0.044,
            depth: 0.026,
            topWidthScale: 0.65,
            topDepthScale: 0.55,
            bevel: 0.006,
            superellipse: 2.0,
          ),
          faceSkinMat,
        ),
      )
        ..position = vm.Vector3(0, -0.020, 0.124)
        ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), -0.18),
    );

    // Contoured swept armored helmet cranium & occipital shell
    headNode.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            [
              const LoftRing(y: -0.045, rx: 0.118, rzFront: 0.048, rzBack: 0.128, zOffset: -0.036, superellipse: 2.6),
              const LoftRing(y: 0.015, rx: 0.132, rzFront: 0.090, rzBack: 0.148, zOffset: -0.026, superellipse: 2.7),
              const LoftRing(y: 0.062, rx: 0.136, rzFront: 0.132, rzBack: 0.152, zOffset: -0.010, superellipse: 2.8, frontRidge: 0.016, hardEdge: true),
              const LoftRing(y: 0.110, rx: 0.124, rzFront: 0.122, rzBack: 0.144, zOffset: -0.014, superellipse: 2.5, frontRidge: 0.014, backRidge: 0.012),
              const LoftRing(y: 0.148, rx: 0.092, rzFront: 0.095, rzBack: 0.115, zOffset: -0.018, superellipse: 2.3),
              const LoftRing(y: 0.172, rx: 0.046, rzFront: 0.052, rzBack: 0.068, zOffset: -0.020, superellipse: 2.0),
            ],
            segments: 28,
          ),
          primaryMat,
        ),
      ),
    );

    // Curved aerodynamic brow visor peak + sculpted jawline cheek-guards
    headNode.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.curvedBand(
            radiusX: 0.136,
            radiusZ: 0.138,
            height: 0.046,
            thickness: 0.020,
            arcRadians: math.pi * 0.78,
            topRadiusScale: 0.94,
            yCurveBow: -0.018,
            segments: 20,
          ),
          primaryMat,
        ),
      )..position = vm.Vector3(0, 0.056, 0.004),
    );
    for (final side in [-1.0, 1.0]) {
      // Swept helmet cheek-guard armor framing the jawline
      headNode.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.032,
              height: 0.105,
              depth: 0.105,
              topWidthScale: 0.85,
              topDepthScale: 1.15,
              bevel: 0.007,
              superellipse: 3.0,
            ),
            primaryMat,
          ),
        )
          ..position = vm.Vector3(side * 0.108, -0.038, 0.038)
          ..rotation = vm.Quaternion.euler(side * 0.34, 0.12, -side * 0.18),
      );

      // Machined layered ear-pods (stepped housing + titanium ring + glowing sensor)
      final earPod = Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            [
              const LoftRing(y: -0.026, rx: 0.064, rz: 0.068, superellipse: 2.6),
              const LoftRing(y: 0.006, rx: 0.058, rz: 0.062, superellipse: 2.6, hardEdge: true),
              const LoftRing(y: 0.024, rx: 0.044, rz: 0.046, superellipse: 2.4),
            ],
            segments: 18,
          ),
          secondaryMat,
        ),
      )
        ..position = vm.Vector3(side * 0.136, 0.012, -0.012)
        ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), -side * math.pi / 2);
      headNode.add(earPod);

      earPod.add(
        Node(
          mesh: Mesh(
            TorusGeometry(radius: 0.036, tubeRadius: 0.007, radialSegments: 18, tubularSegments: 8),
            titaniumJointMat,
          ),
        )..position = vm.Vector3(0, 0.022, 0),
      );
      earPod.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.loft(
              const [
                LoftRing(y: -0.006, rx: 0.028, rz: 0.028),
                LoftRing(y: 0.008, rx: 0.022, rz: 0.022),
              ],
              segments: 16,
            ),
            glowMat,
          ),
        )..position = vm.Vector3(0, 0.024, 0),
      );
    }

    // Curved realistic smoked-glass optics & glowing eyes/visor
    if (profile.helmet == HelmetStyle.cyberVisor ||
        profile.helmet == HelmetStyle.samuraiCrest) {
      // Sleek curved wraparound smoked-glass HUD visor
      headNode.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.curvedBand(
              radiusX: 0.124,
              radiusZ: 0.132,
              height: 0.056,
              thickness: 0.014,
              arcRadians: math.pi * 0.72,
              yCurveBow: -0.010,
              segments: 22,
            ),
            smokedGlassMat,
          ),
        )..position = vm.Vector3(0, 0.012, 0.006),
      );
      // Glowing holographic visor light-line tucked cleanly inside the glass arc
      headNode.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.curvedBand(
              radiusX: 0.126,
              radiusZ: 0.134,
              height: 0.022,
              thickness: 0.008,
              arcRadians: math.pi * 0.62,
              yCurveBow: -0.008,
              segments: 20,
            ),
            glowMat,
          ),
        )..position = vm.Vector3(0, 0.012, 0.008),
      );
    } else {
      // Dark recessed optical brow shadow + curved sculpted luminous eyes
      headNode.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.curvedBand(
              radiusX: 0.114,
              radiusZ: 0.122,
              height: 0.040,
              thickness: 0.008,
              arcRadians: math.pi * 0.50,
              yCurveBow: -0.005,
              segments: 16,
            ),
            smokedGlassMat,
          ),
        )..position = vm.Vector3(0, 0.014, 0.005),
      );
      for (final side in [-1.0, 1.0]) {
        headNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.beveledPlate(
                width: 0.044,
                height: 0.026,
                depth: 0.014,
                topWidthScale: 1.12,
                bevel: 0.005,
                superellipse: 2.6,
              ),
              glowMat,
            ),
          )
            ..position = vm.Vector3(side * 0.044, 0.014, 0.120)
            ..rotation = vm.Quaternion.euler(side * 0.30, 0.0, -side * 0.10),
        );
      }
    }

    // Custom Sculpted Helmet Crests
    switch (profile.helmet) {
      case HelmetStyle.aeroFin:
        // Swept aerodynamic central ridge + recessed forehead crystal emitter
        headNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.beveledPlate(
                width: 0.056,
                height: 0.068,
                depth: 0.25,
                topWidthScale: 0.55,
                topDepthScale: 0.85,
                topZOffset: -0.02,
                bevel: 0.010,
                superellipse: 2.6,
              ),
              secondaryMat,
            ),
          )..position = vm.Vector3(0, 0.155, -0.012),
        );
        headNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.beveledPlate(
                width: 0.032,
                height: 0.044,
                depth: 0.028,
                topWidthScale: 0.72,
                bevel: 0.006,
              ),
              glowMat,
            ),
          )
            ..position = vm.Vector3(0, 0.088, 0.128)
            ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), -0.24),
        );
      case HelmetStyle.samuraiCrest:
        // Sharp swept twin V-fin blades + forehead sensor jewel
        for (final side in [-1.0, 1.0]) {
          headNode.add(
            Node(
              mesh: Mesh(
                SculptedGeometry.sweptBlade(
                  length: 0.22,
                  rootChord: 0.048,
                  tipChord: 0.014,
                  thickness: 0.018,
                  sweepZ: -0.06,
                ),
                accentCeramicMat,
              ),
            )
              ..position = vm.Vector3(side * 0.018, 0.095, 0.115)
              ..rotation = vm.Quaternion.euler(side * 0.22, -0.22, -side * 0.68),
          );
        }
        headNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.beveledPlate(
                width: 0.036,
                height: 0.036,
                depth: 0.026,
                bevel: 0.008,
                superellipse: 1.6,
              ),
              glowMat,
            ),
          )..position = vm.Vector3(0, 0.092, 0.130),
        );
      case HelmetStyle.cyberVisor:
        // Swept stealth sensor blade + contoured chin breather guard
        headNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.sweptBlade(
                length: 0.20,
                rootChord: 0.085,
                tipChord: 0.025,
                thickness: 0.032,
                sweepZ: -0.10,
              ),
              secondaryMat,
            ),
          )
            ..position = vm.Vector3(0, 0.125, 0.03)
            ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), -0.75),
        );
        headNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.curvedBand(
                radiusX: 0.108,
                radiusZ: 0.118,
                height: 0.048,
                thickness: 0.016,
                arcRadians: math.pi * 0.62,
                topRadiusScale: 1.08,
                segments: 16,
              ),
              secondaryMat,
            ),
          )..position = vm.Vector3(0, -0.062, 0.018),
        );
      case HelmetStyle.valkyrieCrown:
        // Swept glowing ear-plume blades + sculpted tiara crest
        for (final side in [-1.0, 1.0]) {
          headNode.add(
            Node(
              mesh: Mesh(
                SculptedGeometry.sweptBlade(
                  length: 0.24,
                  rootChord: 0.082,
                  tipChord: 0.018,
                  thickness: 0.018,
                  sweepZ: -0.09,
                ),
                glowMat,
              ),
            )
              ..position = vm.Vector3(side * 0.138, 0.038, -0.012)
              ..rotation = vm.Quaternion.euler(side * 0.18, -0.32, -side * 0.52),
          );
        }
        headNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.curvedBand(
                radiusX: 0.132,
                radiusZ: 0.138,
                height: 0.038,
                thickness: 0.014,
                arcRadians: math.pi * 0.56,
                yCurveBow: 0.018,
                segments: 16,
              ),
              accentCeramicMat,
            ),
          )..position = vm.Vector3(0, 0.098, 0.008),
        );
      case HelmetStyle.stealthHood:
        // Faceted angular shadow-ops cowl + tactical lower face mask
        headNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.loft(
                const [
                  LoftRing(y: 0.06, rx: 0.155, rzFront: 0.155, rzBack: 0.168, zOffset: -0.008, superellipse: 2.2, frontRidge: 0.025),
                  LoftRing(y: 0.13, rx: 0.148, rzFront: 0.142, rzBack: 0.165, zOffset: -0.015, superellipse: 2.0, frontRidge: 0.022, hardEdge: true),
                  LoftRing(y: 0.19, rx: 0.088, rzFront: 0.092, rzBack: 0.135, zOffset: -0.030, superellipse: 1.8),
                ],
                segments: 14,
              ),
              secondaryMat,
            ),
          ),
        );
        headNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.curvedBand(
                radiusX: 0.112,
                radiusZ: 0.124,
                height: 0.072,
                thickness: 0.018,
                arcRadians: math.pi * 0.68,
                topRadiusScale: 1.06,
                yCurveBow: 0.010,
                segments: 16,
              ),
              carbonUndersuitMat,
            ),
          )..position = vm.Vector3(0, -0.052, 0.016),
        );
    }

    // =========================================================================
    // 3. SCULPTED SHOULDERS, ARMS, ARTICULATED HANDS & WEAPON RIGS
    // =========================================================================
    final shoulderX = 0.278 * torsoScaleX;
    final pauldronScale = profile.chassis == ChassisStyle.aegis ? 1.24 : 1.0;

    Node buildPauldron(double side) {
      final pNode = Node(name: side < 0 ? 'left_pauldron' : 'right_pauldron');
      // Sculpted curved deltoid armor shell (NOT a sphere!)
      pNode.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.loft(
              [
                LoftRing(y: -0.085 * pauldronScale, rx: 0.095 * pauldronScale, rzFront: 0.098 * pauldronScale, rzBack: 0.098 * pauldronScale, xOffset: side * 0.018, superellipse: 3.2),
                LoftRing(y: -0.015 * pauldronScale, rx: 0.112 * pauldronScale, rzFront: 0.114 * pauldronScale, rzBack: 0.114 * pauldronScale, xOffset: side * 0.010, superellipse: 3.4, hardEdge: true),
                LoftRing(y: 0.055 * pauldronScale, rx: 0.098 * pauldronScale, rzFront: 0.102 * pauldronScale, rzBack: 0.102 * pauldronScale, xOffset: -side * 0.008, superellipse: 2.8),
                LoftRing(y: 0.095 * pauldronScale, rx: 0.056 * pauldronScale, rzFront: 0.062 * pauldronScale, rzBack: 0.062 * pauldronScale, xOffset: -side * 0.022, superellipse: 2.4),
              ],
              segments: 20,
            ),
            primaryMat,
          ),
        )..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), -side * 0.20),
      );
      // Machined upper pauldron trim ridge
      pNode.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.042 * pauldronScale,
              height: 0.028 * pauldronScale,
              depth: 0.165 * pauldronScale,
              bevel: 0.006,
            ),
            secondaryMat,
          ),
        )
          ..position = vm.Vector3(side * 0.022 * pauldronScale, 0.072 * pauldronScale, 0)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), -side * 0.25),
      );
      return pNode;
    }

    void attachSculptedUpperArm(Node armPivot, double side) {
      armPivot.add(buildPauldron(side));
      // Anatomical contoured bicep/tricep undersuit
      armPivot.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.loft(
              const [
                LoftRing(y: -0.27, rx: 0.054, rzFront: 0.056, rzBack: 0.056, superellipse: 2.2),
                LoftRing(y: -0.19, rx: 0.064, rzFront: 0.072, rzBack: 0.066, zOffset: 0.004, superellipse: 2.1),
                LoftRing(y: -0.10, rx: 0.068, rzFront: 0.076, rzBack: 0.070, zOffset: 0.003, superellipse: 2.2),
                LoftRing(y: -0.02, rx: 0.064, rzFront: 0.066, rzBack: 0.066, superellipse: 2.2),
              ],
              segments: 20,
            ),
            carbonUndersuitMat,
          ),
        ),
      );
      // Outer sculpted bicep armor guard plate
      armPivot.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.036,
              height: 0.145,
              depth: 0.095,
              topWidthScale: 1.12,
              bevel: 0.008,
            ),
            secondaryMat,
          ),
        )..position = vm.Vector3(side * 0.052, -0.145, 0.0),
      );
      // Machined mechanical elbow joint + rear elbow guard
      armPivot.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.loft(
              const [
                LoftRing(y: -0.038, rx: 0.044, rz: 0.044),
                LoftRing(y: 0.038, rx: 0.044, rz: 0.044),
              ],
              segments: 16,
            ),
            titaniumJointMat,
          ),
        )
          ..position = vm.Vector3(0, -0.275, 0)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), math.pi / 2),
      );
      armPivot.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.068,
              height: 0.062,
              depth: 0.036,
              bevel: 0.008,
            ),
            primaryMat,
          ),
        )..position = vm.Vector3(0, -0.275, -0.052),
      );
    }

    // ---- LEFT ARM (Off-hand with articulated elbow, sculpted vambrace & hand) ----
    final leftArmPivot = Node(name: 'left_arm')..position = vm.Vector3(-shoulderX, 0.40, 0);
    torsoPivot.add(leftArmPivot);
    attachSculptedUpperArm(leftArmPivot, -1.0);

    final leftElbowPivot = Node(name: 'left_elbow')..position = vm.Vector3(0, -0.275, 0);
    leftArmPivot.add(leftElbowPivot);

    // Sculpted tapered forearm gauntlet
    leftElbowPivot.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: -0.260, rx: 0.062, rzFront: 0.064, rzBack: 0.068, superellipse: 3.0, hardEdge: true),
              LoftRing(y: -0.185, rx: 0.076, rzFront: 0.080, rzBack: 0.086, superellipse: 3.1, backRidge: 0.016),
              LoftRing(y: -0.080, rx: 0.078, rzFront: 0.082, rzBack: 0.088, superellipse: 3.0, backRidge: 0.018),
              LoftRing(y: -0.020, rx: 0.062, rzFront: 0.066, rzBack: 0.070, superellipse: 2.6),
            ],
            segments: 20,
          ),
          primaryMat,
        ),
      ),
    );
    // Glowing wrist data-link band on forearm
    leftElbowPivot.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.beveledPlate(
            width: 0.022,
            height: 0.095,
            depth: 0.026,
            bevel: 0.004,
          ),
          glowMat,
        ),
      )..position = vm.Vector3(-0.076, -0.145, 0.015),
    );

    if (profile.weapon == WeaponStyle.twinGauntlets) {
      // Heavy armored power-fist gauntlet on left hand
      leftElbowPivot.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.145,
              height: 0.155,
              depth: 0.155,
              topWidthScale: 0.88,
              bevel: 0.016,
              frontCurve: 0.016,
              superellipse: 3.4,
            ),
            secondaryMat,
          ),
        )..position = vm.Vector3(0, -0.315, 0.012),
      );
      leftElbowPivot.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.154,
              height: 0.042,
              depth: 0.162,
              bevel: 0.008,
            ),
            glowMat,
          ),
        )..position = vm.Vector3(0, -0.350, 0.015),
      );
    } else {
      // Sculpted armored hand (palm + knuckle plate + curled fingers + thumb)
      final leftHand = Node(name: 'left_hand')..position = vm.Vector3(0, -0.300, 0.005);
      leftElbowPivot.add(leftHand);
      leftHand.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.066,
              height: 0.088,
              depth: 0.078,
              topWidthScale: 0.88,
              bevel: 0.010,
              superellipse: 2.8,
            ),
            secondaryMat,
          ),
        ),
      );
      // Curled articulated fingers
      leftHand.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.056,
              height: 0.058,
              depth: 0.062,
              bevel: 0.009,
              superellipse: 2.6,
            ),
            carbonUndersuitMat,
          ),
        )
          ..position = vm.Vector3(0.012, -0.055, 0.012)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), 0.22),
      );
      // Armored thumb
      leftHand.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.028,
              height: 0.054,
              depth: 0.032,
              bevel: 0.006,
            ),
            titaniumJointMat,
          ),
        )
          ..position = vm.Vector3(0.036, -0.018, 0.042)
          ..rotation = vm.Quaternion.euler(0.25, -0.35, 0.25),
      );
    }

    // ---- RIGHT ARM (Primary Weapon Arm with articulated elbow!) ----
    final rightArmPivot = Node(name: 'right_arm')..position = vm.Vector3(shoulderX, 0.40, 0);
    torsoPivot.add(rightArmPivot);
    attachSculptedUpperArm(rightArmPivot, 1.0);

    final rightElbowPivot = Node(name: 'right_elbow')..position = vm.Vector3(0, -0.275, 0);
    rightArmPivot.add(rightElbowPivot);

    final weaponNode = Node(name: 'weapon_rig')..position = vm.Vector3(0, -0.025, 0);
    rightElbowPivot.add(weaponNode);

    switch (profile.weapon) {
      case WeaponStyle.plasmaBuster:
        // Sculpted ergonomic Mega Buster shroud (tapered, ribbed, beveled—NOT a plain cylinder!)
        weaponNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.loft(
                const [
                  LoftRing(y: -0.365, rx: 0.082, rzFront: 0.085, rzBack: 0.085, superellipse: 3.4, hardEdge: true),
                  LoftRing(y: -0.335, rx: 0.098, rzFront: 0.102, rzBack: 0.102, superellipse: 3.2, frontRidge: 0.012),
                  LoftRing(y: -0.200, rx: 0.118, rzFront: 0.124, rzBack: 0.120, superellipse: 3.0, frontRidge: 0.016, backRidge: 0.012),
                  LoftRing(y: -0.075, rx: 0.112, rzFront: 0.118, rzBack: 0.114, superellipse: 3.0, frontRidge: 0.014, hardEdge: true),
                  LoftRing(y: -0.005, rx: 0.076, rzFront: 0.080, rzBack: 0.080, superellipse: 2.6),
                ],
                segments: 22,
              ),
              primaryMat,
            ),
          ),
        );
        // Sculpted side cooling vents & dorsal fin on cannon
        for (final side in [-1.0, 1.0]) {
          weaponNode.add(
            Node(
              mesh: Mesh(
                SculptedGeometry.beveledPlate(
                  width: 0.026,
                  height: 0.21,
                  depth: 0.068,
                  topDepthScale: 0.78,
                  bevel: 0.006,
                ),
                secondaryMat,
              ),
            )..position = vm.Vector3(side * 0.112, -0.175, 0.0),
          );
        }
        // Machined titanium muzzle collar + glowing plasma emitter bore
        weaponNode.add(
          Node(
            mesh: Mesh(
              TorusGeometry(radius: 0.084, tubeRadius: 0.016, radialSegments: 22, tubularSegments: 10),
              titaniumJointMat,
            ),
          )..position = vm.Vector3(0, -0.368, 0),
        );
        weaponNode.add(
          Node(
            mesh: Mesh(SphereGeometry(radius: 0.058, segments: 16, rings: 12), glowMat),
          )..position = vm.Vector3(0, -0.365, 0),
        );
      case WeaponStyle.beamBlade:
        // Contoured emitter vambrace + angled claws + sharp diamond-foil plasma saber!
        weaponNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.loft(
                const [
                  LoftRing(y: -0.24, rx: 0.068, rzFront: 0.076, rzBack: 0.074, superellipse: 3.2, hardEdge: true),
                  LoftRing(y: -0.12, rx: 0.082, rzFront: 0.090, rzBack: 0.086, superellipse: 3.1, frontRidge: 0.014),
                  LoftRing(y: 0.0, rx: 0.066, rzFront: 0.070, rzBack: 0.070, superellipse: 2.6),
                ],
                segments: 20,
              ),
              secondaryMat,
            ),
          ),
        );
        // Emitter guard claws
        for (final side in [-1.0, 1.0]) {
          weaponNode.add(
            Node(
              mesh: Mesh(
                SculptedGeometry.beveledPlate(
                  width: 0.022,
                  height: 0.10,
                  depth: 0.048,
                  topDepthScale: 0.65,
                  bevel: 0.005,
                ),
                titaniumJointMat,
              ),
            )..position = vm.Vector3(side * 0.052, -0.255, 0.032),
          );
        }
        // Razor-sharp diamond-cross-section tapered energy blade
        weaponNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.sweptBlade(
                length: 0.64,
                rootChord: 0.115,
                tipChord: 0.024,
                thickness: 0.028,
                sweepZ: 0.05,
              ),
              glowMat,
            ),
          )
            ..position = vm.Vector3(0, -0.24, 0.035)
            ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi),
        );
      case WeaponStyle.twinGauntlets:
        // Sculpted reinforced forearm + heavy armored power-fist
        weaponNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.loft(
                const [
                  LoftRing(y: -0.23, rx: 0.072, rzFront: 0.076, rzBack: 0.078, superellipse: 3.2),
                  LoftRing(y: -0.11, rx: 0.084, rzFront: 0.088, rzBack: 0.090, superellipse: 3.1, backRidge: 0.016),
                  LoftRing(y: 0.0, rx: 0.066, rzFront: 0.070, rzBack: 0.070, superellipse: 2.6),
                ],
                segments: 20,
              ),
              primaryMat,
            ),
          ),
        );
        weaponNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.beveledPlate(
                width: 0.145,
                height: 0.155,
                depth: 0.155,
                topWidthScale: 0.88,
                bevel: 0.016,
                frontCurve: 0.016,
                superellipse: 3.4,
              ),
              secondaryMat,
            ),
          )..position = vm.Vector3(0, -0.29, 0.012),
        );
        weaponNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.beveledPlate(
                width: 0.154,
                height: 0.042,
                depth: 0.162,
                bevel: 0.008,
              ),
              glowMat,
            ),
          )..position = vm.Vector3(0, -0.325, 0.015),
        );
      case WeaponStyle.railCannon:
        // Sculpted electromagnetic sniper receiver + twin chamfered accelerator rails
        weaponNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.beveledPlate(
                width: 0.145,
                height: 0.25,
                depth: 0.155,
                topWidthScale: 0.86,
                bevel: 0.014,
                frontCurve: 0.012,
                superellipse: 3.4,
              ),
              secondaryMat,
            ),
          )..position = vm.Vector3(0, -0.125, 0.01),
        );
        for (final side in [-1.0, 1.0]) {
          weaponNode.add(
            Node(
              mesh: Mesh(
                SculptedGeometry.beveledPlate(
                  width: 0.036,
                  height: 0.46,
                  depth: 0.062,
                  topDepthScale: 0.72,
                  bevel: 0.006,
                ),
                primaryMat,
              ),
            )..position = vm.Vector3(side * 0.052, -0.37, 0.022),
          );
        }
        // Machined electromagnetic accelerator coil collars
        for (var i = 0; i < 3; i++) {
          weaponNode.add(
            Node(
              mesh: Mesh(
                SculptedGeometry.beveledPlate(
                  width: 0.132,
                  height: 0.026,
                  depth: 0.072,
                  bevel: 0.005,
                ),
                titaniumJointMat,
              ),
            )..position = vm.Vector3(0, -0.24 - i * 0.11, 0.022),
          );
        }
        // Central glowing plasma acceleration rail
        weaponNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.beveledPlate(
                width: 0.028,
                height: 0.43,
                depth: 0.028,
                bevel: 0.005,
              ),
              glowMat,
            ),
          )..position = vm.Vector3(0, -0.365, 0.022),
        );
    }

    // =========================================================================
    // 4. SCULPTED BACK MODULE
    // =========================================================================
    final backModuleNode = Node(
      name: switch (profile.backModule) {
        BackModuleStyle.dataHalo => 'back_halo',
        BackModuleStyle.holoWings => 'back_wings',
        _ => 'back_module',
      },
    )..position = vm.Vector3(0, 0.34, -0.165 * chestDepthScale);
    torsoPivot.add(backModuleNode);

    switch (profile.backModule) {
      case BackModuleStyle.none:
        // Sleek sculpted dorsal power pack with recessed titanium vents
        backModuleNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.beveledPlate(
                width: 0.19,
                height: 0.22,
                depth: 0.075,
                topWidthScale: 1.15,
                topDepthScale: 0.78,
                bevel: 0.012,
                superellipse: 3.2,
              ),
              secondaryMat,
            ),
          ),
        );
        backModuleNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.beveledPlate(
                width: 0.052,
                height: 0.12,
                depth: 0.024,
                bevel: 0.005,
              ),
              titaniumJointMat,
            ),
          )..position = vm.Vector3(0, 0.01, -0.036),
        );
      case BackModuleStyle.jetThrusters:
        // Sculpted twin aerodynamic thruster nacelles + vectored nozzles
        backModuleNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.beveledPlate(
                width: 0.22,
                height: 0.14,
                depth: 0.065,
                bevel: 0.010,
              ),
              titaniumJointMat,
            ),
          ),
        );
        for (final side in [-1.0, 1.0]) {
          final pod = Node(
            mesh: Mesh(
              SculptedGeometry.loft(
                const [
                  LoftRing(y: -0.17, rx: 0.068, rzFront: 0.072, rzBack: 0.072, superellipse: 3.0, hardEdge: true),
                  LoftRing(y: -0.11, rx: 0.082, rzFront: 0.090, rzBack: 0.088, superellipse: 3.2),
                  LoftRing(y: 0.06, rx: 0.072, rzFront: 0.082, rzBack: 0.078, superellipse: 3.0, backRidge: 0.016),
                  LoftRing(y: 0.17, rx: 0.044, rzFront: 0.052, rzBack: 0.052, zOffset: 0.012, superellipse: 2.4),
                ],
                segments: 18,
              ),
              secondaryMat,
            ),
          )
            ..position = vm.Vector3(side * 0.155, 0.04, -0.055)
            ..rotation = vm.Quaternion.euler(0, 0.22, -side * 0.16);
          backModuleNode.add(pod);

          // Stabilizer fin on each thruster pod
          pod.add(
            Node(
              mesh: Mesh(
                SculptedGeometry.sweptBlade(
                  length: 0.16,
                  rootChord: 0.075,
                  tipChord: 0.020,
                  thickness: 0.016,
                  sweepZ: -0.05,
                ),
                primaryMat,
              ),
            )
              ..position = vm.Vector3(side * 0.068, 0.04, -0.02)
              ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), -side * 1.15),
          );
          pod.add(
            Node(mesh: Mesh(SphereGeometry(radius: 0.048, segments: 14, rings: 10), glowMat))
              ..position = vm.Vector3(0, -0.17, 0),
          );
        }
      case BackModuleStyle.holoWings:
        final wingMat = PhysicallyBasedMaterial()
          ..baseColorFactor = colorToLinearVec4(profile.glowColor, alphaOverride: 0.48)
          ..emissiveFactor = colorToHdrVec4(profile.glowColor, intensity: 0.65)
          ..alphaMode = AlphaMode.blend
          ..metallicFactor = 0.0
          ..roughnessFactor = 0.18;
        glowMaterials.add(wingMat);
        // Sculpted wing pylon core
        backModuleNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.beveledPlate(
                width: 0.18,
                height: 0.16,
                depth: 0.075,
                bevel: 0.010,
              ),
              titaniumJointMat,
            ),
          ),
        );
        for (final side in [-1.0, 1.0]) {
          // Swept upper primary wing foil
          backModuleNode.add(
            Node(
              mesh: Mesh(
                SculptedGeometry.sweptBlade(
                  length: 0.62,
                  rootChord: 0.17,
                  tipChord: 0.032,
                  thickness: 0.024,
                  sweepZ: -0.14,
                ),
                wingMat,
              ),
            )
              ..position = vm.Vector3(side * 0.09, 0.06, -0.03)
              ..rotation = vm.Quaternion.euler(side * 0.24, -0.12, -side * 1.18),
          );
          // Swept lower secondary wing feather
          backModuleNode.add(
            Node(
              mesh: Mesh(
                SculptedGeometry.sweptBlade(
                  length: 0.42,
                  rootChord: 0.12,
                  tipChord: 0.022,
                  thickness: 0.020,
                  sweepZ: -0.10,
                ),
                wingMat,
              ),
            )
              ..position = vm.Vector3(side * 0.08, -0.04, -0.03)
              ..rotation = vm.Quaternion.euler(side * 0.18, -0.08, -side * 1.48),
          );
        }
      case BackModuleStyle.dataHalo:
        backModuleNode.position = vm.Vector3(0, 0.44, -0.22);
        backModuleNode.add(
          Node(
            mesh: Mesh(
              TorusGeometry(radius: 0.36, tubeRadius: 0.018, radialSegments: 32, tubularSegments: 12),
              titaniumJointMat,
            ),
          )..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi / 2),
        );
        backModuleNode.add(
          Node(
            mesh: Mesh(
              TorusGeometry(radius: 0.32, tubeRadius: 0.012, radialSegments: 28, tubularSegments: 10),
              glowMat,
            ),
          )..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi / 2),
        );
        for (var i = 0; i < 4; i++) {
          final a = i * math.pi / 2;
          backModuleNode.add(
            Node(mesh: Mesh(IcosphereGeometry(radius: 0.046, subdivisions: 0), accentCeramicMat))
              ..position = vm.Vector3(math.cos(a) * 0.36, math.sin(a) * 0.36, 0),
          );
        }
      case BackModuleStyle.shieldCape:
        // Curved multi-panel armored mantle draping cleanly behind the shoulders
        backModuleNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.curvedBand(
                radiusX: 0.34,
                radiusZ: 0.16,
                height: 0.76,
                thickness: 0.028,
                arcRadians: math.pi * 0.72,
                topRadiusScale: 0.72,
                yCurveBow: -0.04,
                segments: 18,
              ),
              secondaryMat,
            ),
          )
            ..position = vm.Vector3(0, -0.32, 0.05)
            ..rotation = vm.Quaternion.euler(math.pi, -0.20, 0),
        );
        backModuleNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.curvedBand(
                radiusX: 0.345,
                radiusZ: 0.165,
                height: 0.042,
                thickness: 0.016,
                arcRadians: math.pi * 0.68,
                segments: 18,
              ),
              glowMat,
            ),
          )
            ..position = vm.Vector3(0, -0.66, -0.02)
            ..rotation = vm.Quaternion.euler(math.pi, -0.20, 0),
        );
    }

    // =========================================================================
    // 5. SCULPTED ANATOMICAL LEGS, ARTICULATED KNEES & ERGONOMIC COMBAT BOOTS
    // =========================================================================
    ({Node hip, Node knee}) buildLeg(String name, double side) {
      final hip = Node(name: name)..position = vm.Vector3(side * 0.118, 0.80, 0);

      // Sculpted muscular thigh (fuller upper quadriceps & hamstring tapering cleanly to knee)
      hip.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.loft(
              const [
                LoftRing(y: -0.355, rx: 0.064, rzFront: 0.068, rzBack: 0.066, superellipse: 2.3),
                LoftRing(y: -0.240, rx: 0.078, rzFront: 0.088, rzBack: 0.082, zOffset: 0.006, superellipse: 2.2),
                LoftRing(y: -0.110, rx: 0.092, rzFront: 0.102, rzBack: 0.094, zOffset: 0.005, superellipse: 2.2),
                LoftRing(y: 0.0, rx: 0.086, rzFront: 0.088, rzBack: 0.086, superellipse: 2.2),
              ],
              segments: 22,
            ),
            carbonUndersuitMat,
          ),
        ),
      );

      // Sculpted armored thigh plate curving over the outer/front quad
      hip.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.095,
              height: 0.24,
              depth: 0.115,
              topWidthScale: 1.18,
              topDepthScale: 1.12,
              bevel: 0.012,
              frontCurve: 0.014,
              superellipse: 3.0,
            ),
            primaryMat,
          ),
        )
          ..position = vm.Vector3(side * 0.032, -0.165, 0.032)
          ..rotation = vm.Quaternion.euler(side * 0.35, 0.04, side * 0.06),
      );

      // Articulated mechanical knee joint + sculpted angular knee guard
      hip.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.loft(
              const [
                LoftRing(y: -0.052, rx: 0.050, rz: 0.050),
                LoftRing(y: 0.052, rx: 0.050, rz: 0.050),
              ],
              segments: 16,
            ),
            titaniumJointMat,
          ),
        )
          ..position = vm.Vector3(0, -0.365, -0.005)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), math.pi / 2),
      );
      hip.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.098,
              height: 0.115,
              depth: 0.058,
              topWidthScale: 1.12,
              bevel: 0.012,
              frontCurve: 0.018,
              superellipse: 2.8,
            ),
            secondaryMat,
          ),
        )..position = vm.Vector3(0, -0.365, 0.068),
      );
      hip.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.056,
              height: 0.022,
              depth: 0.020,
              bevel: 0.004,
            ),
            glowMat,
          ),
        )..position = vm.Vector3(0, -0.355, 0.100),
      );

      // Articulated knee pivot parenting the lower leg greave & boot!
      final knee = Node(name: '${name}_knee')..position = vm.Vector3(0, -0.365, 0);
      hip.add(knee);

      // Sculpted anatomical calf & armored shin greave (pronounced shin keel + curved calf muscle!)
      knee.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.loft(
              const [
                LoftRing(y: -0.345, rx: 0.072, rzFront: 0.092, rzBack: 0.072, zOffset: 0.010, superellipse: 3.1, frontRidge: 0.016, hardEdge: true),
                LoftRing(y: -0.255, rx: 0.084, rzFront: 0.095, rzBack: 0.088, zOffset: -0.004, superellipse: 2.9, frontRidge: 0.022),
                LoftRing(y: -0.125, rx: 0.096, rzFront: 0.092, rzBack: 0.118, zOffset: -0.012, superellipse: 2.7, frontRidge: 0.024, backRidge: 0.014),
                LoftRing(y: -0.025, rx: 0.086, rzFront: 0.084, rzBack: 0.092, zOffset: -0.004, superellipse: 2.8, frontRidge: 0.018, hardEdge: true),
                LoftRing(y: 0.0, rx: 0.068, rzFront: 0.068, rzBack: 0.072, superellipse: 2.4),
              ],
              segments: 24,
            ),
            primaryMat,
          ),
        ),
      );

      // Machined titanium ankle stabilizer discs on both sides of the ankle
      for (final ankleSide in [-1.0, 1.0]) {
        knee.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.loft(
                const [
                  LoftRing(y: -0.012, rx: 0.036, rz: 0.036),
                  LoftRing(y: 0.012, rx: 0.028, rz: 0.028),
                ],
                segments: 14,
              ),
              titaniumJointMat,
            ),
          )
            ..position = vm.Vector3(ankleSide * 0.076, -0.330, 0.0)
            ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), -ankleSide * math.pi / 2),
        );
      }

      // Sculpted ergonomic combat boot (contoured instep, tapered toe box, heel counter + tread sole)
      knee.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.loft(
              const [
                LoftRing(y: -0.413, rx: 0.084, rzFront: 0.175, rzBack: 0.105, zOffset: 0.035, superellipse: 3.4, hardEdge: true),
                LoftRing(y: -0.377, rx: 0.080, rzFront: 0.162, rzBack: 0.098, zOffset: 0.030, superellipse: 3.1, frontRidge: 0.012),
                LoftRing(y: -0.335, rx: 0.068, rzFront: 0.110, rzBack: 0.082, zOffset: 0.012, superellipse: 2.6),
              ],
              segments: 22,
            ),
            secondaryMat,
          ),
        ),
      );
      // Dark carbon treaded boot sole planted cleanly at y = -0.435 (world y = 0.0!)
      knee.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.loft(
              const [
                LoftRing(y: -0.435, rx: 0.084, rzFront: 0.178, rzBack: 0.106, zOffset: 0.035, superellipse: 3.6),
                LoftRing(y: -0.411, rx: 0.086, rzFront: 0.180, rzBack: 0.108, zOffset: 0.035, superellipse: 3.6),
              ],
              segments: 20,
            ),
            carbonUndersuitMat,
          ),
        ),
      );
      // Armored instep bridge plate over the top of the boot
      knee.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.102,
              height: 0.036,
              depth: 0.115,
              topWidthScale: 0.85,
              bevel: 0.008,
              frontCurve: 0.012,
            ),
            primaryMat,
          ),
        )
          ..position = vm.Vector3(0, -0.363, 0.102)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), 0.28),
      );

      return (hip: hip, knee: knee);
    }

    final leftLeg = buildLeg('left_leg', -1.0);
    final rightLeg = buildLeg('right_leg', 1.0);
    bodyPivot.add(leftLeg.hip);
    bodyPivot.add(rightLeg.hip);

    // =========================================================================
    // 6. TRANSPARENT BARRIER DOME, CHARGE AURA & FOCUS RINGS
    // =========================================================================
    final barrierMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF00F0FF), alphaOverride: 0.20)
      ..emissiveFactor = colorToHdrVec4(const Color(0xFF00E5FF), intensity: 0.60)
      ..alphaMode = AlphaMode.blend
      ..metallicFactor = 0.0
      ..roughnessFactor = 0.12;

    final barrierNode = Node(
      name: 'barrier_dome',
      mesh: Mesh(IcosphereGeometry(radius: 0.98, subdivisions: 2), barrierMat),
    )
      ..position = vm.Vector3(0, 0.92, 0)
      ..visible = false;
    root.add(barrierNode);

    final auraMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(profile.glowColor, alphaOverride: 0.40)
      ..emissiveFactor = colorToHdrVec4(profile.glowColor, intensity: 0.90)
      ..alphaMode = AlphaMode.blend
      ..metallicFactor = 0.0
      ..roughnessFactor = 0.15;

    final chargeAuraNode = Node(name: 'charge_aura')
      ..position = vm.Vector3(0, 0.90, 0)
      ..visible = false;
    chargeAuraNode.add(
      Node(mesh: Mesh(TorusGeometry(radius: 0.58, tubeRadius: 0.025, radialSegments: 28, tubularSegments: 10), auraMat)),
    );
    chargeAuraNode.add(
      Node(mesh: Mesh(TorusGeometry(radius: 0.44, tubeRadius: 0.022, radialSegments: 24, tubularSegments: 8), auraMat))
        ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi / 2),
    );
    root.add(chargeAuraNode);

    final focusRingA = Node(
      name: 'focus_ring_a',
      mesh: Mesh(TorusGeometry(radius: 0.86, tubeRadius: 0.018, radialSegments: 32, tubularSegments: 10), glowMat),
    )
      ..position = vm.Vector3(0, 0.96, 0)
      ..visible = false;
    final focusRingB = Node(
      name: 'focus_ring_b',
      mesh: Mesh(TorusGeometry(radius: 0.72, tubeRadius: 0.015, radialSegments: 28, tubularSegments: 10), auraMat),
    )
      ..position = vm.Vector3(0, 0.96, 0)
      ..visible = false;
    root.add(focusRingA);
    root.add(focusRingB);

    return NaviRig(
      root: root,
      bodyPivot: bodyPivot,
      torsoPivot: torsoPivot,
      headNode: headNode,
      leftArmPivot: leftArmPivot,
      leftElbowPivot: leftElbowPivot,
      rightArmPivot: rightArmPivot,
      rightElbowPivot: rightElbowPivot,
      leftLegPivot: leftLeg.hip,
      leftKneePivot: leftLeg.knee,
      rightLegPivot: rightLeg.hip,
      rightKneePivot: rightLeg.knee,
      weaponNode: weaponNode,
      backModuleNode: backModuleNode,
      barrierNode: barrierNode,
      chargeAuraNode: chargeAuraNode,
      focusRingA: focusRingA,
      focusRingB: focusRingB,
      baseRingNode: baseRingNode,
      armorMaterials: armorMaterials,
      glowMaterials: glowMaterials,
      baseGlowColor: profile.glowColor,
    );
  }
}
