import 'dart:math' as math;
import 'package:flutter_scene/scene.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vector_math/vector_math.dart' as vm;
import 'package:netnavi_legends/models/assistant_models.dart';
import 'package:netnavi_legends/models/navi_models.dart';
import 'package:netnavi_legends/scene/sculpted_geometry.dart';

/// Holds live references to an articulated 3D NetNavi node hierarchy so the
/// game loop can smoothly animate fluid martial-arts stances, spring-velocity
/// dashes, natural knee/elbow flexion, torso twists, sword lunges, cannon
/// recoil, hit stagger, charging aura, barriers, and studio poses.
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

  // Smoothed joint state for silky, organic frame-to-frame motion
  bool _poseInit = false;
  double _stridePhase = 0.0;
  double _bodyX = 0.0;
  double _bodyY = 0.0;
  double _bodyZ = 0.0;
  double _bodyYaw = 0.0;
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
  double _lastHitFlash = -1.0;
  double _lastGlowBoost = -1.0;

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
    double localVelForward = 0.0,
    double localVelLateral = 0.0,
    double landSquash = 0.0,
    double opponentAngleYaw = 0.0,
    bool stunned = false,
    NaviEmote emote = NaviEmote.idle,
    double emoteTimer = 0.0,
    bool defeated = false,
  }) {
    final safeDt = dt.clamp(0.001, 0.05);

    if (defeated) {
      _defeatProgress = (_defeatProgress + safeDt * 2.6).clamp(0.0, 1.0);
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

    final celebrateHop = emote == NaviEmote.celebrate && emoteTimer > 0
        ? math.sin(emoteTimer * 10.0).abs() * 0.15
        : 0.0;

    // Continuous velocity magnitude drives organic stride cycles & banking lean
    final moveSpeed = math.sqrt(
      localVelForward * localVelForward + localVelLateral * localVelLateral,
    );
    final moveIntensity = (moveSpeed / 7.5).clamp(0.0, 1.25);
    if (moveIntensity > 0.05) {
      _stridePhase += safeDt * (9.5 + moveIntensity * 7.5);
    }

    double targetBodyX = 0.0;
    double targetBodyY;
    double targetBodyZ = 0.0;
    double targetBodyYaw = 0.0;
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
      // Fluid martial-arts figure-8 weight transfer & breathing cadence
      final rhythm = math.sin(time * 4.2);
      final halfRhythm = math.sin(time * 2.1);
      final cosRhythm = math.cos(time * 2.1);

      // Normalized velocity components in fighter-local space
      final normFwd = (localVelForward / 7.5).clamp(-1.3, 1.3);
      final normLat = (localVelLateral / 7.5).clamp(-1.3, 1.3);

      // Smooth parabolic lift proportional to active velocity (no rigid step!)
      final speedLift = math.sin(moveIntensity.clamp(0.0, 1.0) * math.pi * 0.75) * 0.085;
      final stanceCrouch = 0.26 + rhythm * 0.03 + landSquash * 0.24;

      // Subtle organic weight sway in idle + smooth grounded crouch
      targetBodyX = halfRhythm * 0.022 * (1.0 - moveIntensity.clamp(0.0, 1.0));
      targetBodyY = -0.052 - landSquash * 0.048 + rhythm * 0.016 + speedLift;
      targetBodyZ = cosRhythm * 0.016 * (1.0 - moveIntensity.clamp(0.0, 1.0));

      // Bank & turn whole body fluidly into velocity vector so chained moves curve naturally!
      targetBodyYaw = (normLat * 0.34).clamp(-0.42, 0.42) +
          (opponentAngleYaw * 0.22).clamp(-0.22, 0.22);
      targetBodyPitch = (normFwd * 0.26).clamp(-0.32, 0.36) - hitFlash * 0.24;
      targetBodyRoll = (-normLat * 0.28).clamp(-0.36, 0.36) +
          halfRhythm * 0.032 +
          (hitFlash > 0 ? math.sin(time * 46) * 0.10 * hitFlash : 0.0);

      // Upper torso counter-rotates smoothly in a dynamic fighting guard
      targetTorsoYaw = 0.24 +
          (opponentAngleYaw * 0.38).clamp(-0.30, 0.30) -
          normLat * 0.16 +
          halfRhythm * 0.05;
      targetTorsoPitch = 0.11 + (normFwd * 0.14).clamp(-0.18, 0.20) - hitFlash * 0.18;
      targetTorsoRoll = -normLat * 0.12 - halfRhythm * 0.025;

      // Head tracks rival smoothly across rows
      targetHeadYaw = stunned
          ? math.sin(time * 8.0) * 0.44
          : (-0.20 + (opponentAngleYaw * 0.52).clamp(-0.44, 0.44));
      targetHeadPitch = stunned
          ? 0.16 + math.sin(time * 6.0) * 0.08
          : (-0.06 + hitFlash * 0.22 - normFwd * 0.08);

      // Fluid athletic stride cycle driven by continuous spring velocity!
      final strideWave = math.sin(_stridePhase) * moveIntensity.clamp(0.0, 1.0);
      final strideLiftL = math.max(0.0, math.cos(_stridePhase)) * moveIntensity.clamp(0.0, 1.0);
      final strideLiftR = math.max(0.0, -math.cos(_stridePhase)) * moveIntensity.clamp(0.0, 1.0);

      // Combat-ready arms with subtle opposing swing during dashes
      targetRArmYaw = -0.10 + strideWave * 0.12;
      targetRArmPitch = -0.56 + rhythm * 0.045 - strideWave * 0.24;
      targetRArmRoll = 0.18 + normLat * 0.08;
      targetRElbow = 0.64 - rhythm * 0.045 + moveIntensity * 0.14;

      targetLArmYaw = 0.24 - strideWave * 0.14;
      targetLArmPitch = -0.54 - rhythm * 0.05 + strideWave * 0.34;
      targetLArmRoll = -0.22 + normLat * 0.10;
      targetLElbow = 0.94 + rhythm * 0.05 + moveIntensity * 0.16;

      // Legs: split boxing stance at rest, fluid running stride while moving!
      targetLHipPitch = -0.24 -
          stanceCrouch * 0.42 +
          normFwd * 0.22 +
          strideWave * 0.48 -
          strideLiftL * 0.24;
      targetLHipRoll = -0.09 - normLat * 0.18;
      targetLKnee = stanceCrouch * 1.10 + strideLiftL * 0.58 + moveIntensity * 0.18;

      targetRHipPitch = 0.06 -
          stanceCrouch * 0.36 -
          normFwd * 0.18 -
          strideWave * 0.48 -
          strideLiftR * 0.24;
      targetRHipRoll = 0.09 + normLat * 0.18;
      targetRKnee = stanceCrouch * 1.02 + strideLiftR * 0.58 + moveIntensity * 0.16;

      // ---- FLUID MULTI-PHASE ATTACK & REACTION OVERRIDES ----
      if (swordSwing > 0.01) {
        final p = 1.0 - swordSwing; // 0 -> 1
        // Smooth S-curve anticipation -> explosive cleave -> graceful follow-through
        final swingArc = p < 0.20
            ? -math.sin((p / 0.20) * math.pi * 0.5) * 0.52
            : -0.52 + math.sin(((p - 0.20) / 0.80).clamp(0.0, 1.0) * math.pi * 0.5) * 2.15;
        final lungeFactor = math.sin(p * math.pi);
        targetBodyZ += lungeFactor * 0.16;
        targetBodyPitch += lungeFactor * 0.18;
        targetTorsoYaw = -0.54 + swingArc * 0.78;
        targetTorsoPitch = 0.20 + lungeFactor * 0.14;
        targetRArmYaw = -0.90 + swingArc * 1.42;
        targetRArmPitch = -1.26 + swingArc * 0.22;
        targetRArmRoll = 0.52 - swingArc * 0.58;
        targetRElbow = 0.18 + (1.0 - lungeFactor) * 0.38;
        targetLArmYaw = 0.42;
        targetLArmPitch = 0.18;
        targetLArmRoll = -0.48;
        targetLElbow = 0.62;
        targetLHipPitch -= lungeFactor * 0.28;
        targetLKnee += lungeFactor * 0.25;
      } else if (busterRecoil > 0.01 || chargeRatio > 0.05) {
        final recoilCurve = math.pow(busterRecoil, 1.35).toDouble();
        final aimBlend = math.max(
          chargeRatio > 0.05 ? 1.0 : 0.0,
          (busterRecoil * 1.45).clamp(0.0, 1.0),
        );
        targetBodyZ -= recoilCurve * 0.10;
        targetTorsoYaw = 0.38 * aimBlend + recoilCurve * 0.20;
        targetTorsoPitch = 0.06 - recoilCurve * 0.14;
        targetRArmYaw = -0.14 * aimBlend;
        targetRArmPitch = -1.38 - recoilCurve * 0.24;
        targetRArmRoll = 0.08 + recoilCurve * 0.06;
        targetRElbow = 0.12 + recoilCurve * 0.34;
        targetLArmPitch = -0.22 + recoilCurve * 0.26;
        targetLArmRoll = -0.36;
        targetLElbow = 0.76;
      }

      if (hitFlash > 0.06) {
        targetBodyZ -= hitFlash * 0.12;
        targetRArmRoll += 0.34 * hitFlash;
        targetLArmRoll -= 0.38 * hitFlash;
        targetRElbow += 0.26 * hitFlash;
        targetLElbow += 0.22 * hitFlash;
        targetLKnee += 0.24 * hitFlash;
        targetRKnee += 0.24 * hitFlash;
      }
    } else {
      // Calm, organic heroic studio stance (Character Select & Customize Hangar)
      final breathe = math.sin(time * 2.2);
      final slowSway = math.sin(time * 1.1);
      targetBodyY = breathe * 0.010 + celebrateHop;
      targetBodyPitch = 0.012 * math.sin(time * 1.6);
      targetBodyRoll = slowSway * 0.012;

      targetTorsoYaw = slowSway * 0.045;
      targetTorsoPitch = breathe * 0.014;
      targetTorsoRoll = -slowSway * 0.012;

      targetHeadYaw = math.sin(time * 0.95) * 0.075;
      targetHeadPitch = math.sin(time * 1.5) * 0.022;
      if (emote == NaviEmote.scan && emoteTimer > 0) {
        targetHeadYaw = math.sin(time * 6.0) * 0.45;
        targetHeadPitch = -0.08;
      } else if (emote == NaviEmote.wave && emoteTimer > 0) {
        targetHeadYaw = 0.16;
        targetHeadPitch = -0.05;
      }

      targetRArmYaw = -0.06;
      targetRArmPitch = -0.14 + breathe * 0.028;
      targetRArmRoll = 0.12;
      targetRElbow = 0.22;

      targetLArmYaw = 0.06;
      targetLArmPitch = 0.05 - breathe * 0.028;
      targetLArmRoll = -0.13;
      targetLElbow = 0.26;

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

      targetLHipPitch = -0.04;
      targetLHipRoll = -0.055;
      targetLKnee = 0.08;
      targetRHipPitch = 0.03;
      targetRHipRoll = 0.055;
      targetRKnee = 0.08;
    }

    // ---- SMOOTH DAMPED INTERPOLATION ACROSS ALL JOINTS ----
    final bodySpeed = inCombat ? 16.0 : 10.0;
    final limbSpeed = (swordSwing > 0.01 || busterRecoil > 0.15) ? 26.0 : 14.0;

    _bodyX = _damp(_bodyX, targetBodyX, bodySpeed, safeDt);
    _bodyY = _damp(_bodyY, targetBodyY, bodySpeed, safeDt);
    _bodyZ = _damp(_bodyZ, targetBodyZ, bodySpeed, safeDt);
    _bodyYaw = _damp(_bodyYaw, targetBodyYaw, bodySpeed, safeDt);
    _bodyPitch = _damp(_bodyPitch, targetBodyPitch, bodySpeed, safeDt);
    _bodyRoll = _damp(_bodyRoll, targetBodyRoll, bodySpeed, safeDt);
    _torsoYaw = _damp(_torsoYaw, targetTorsoYaw, limbSpeed, safeDt);
    _torsoPitch = _damp(_torsoPitch, targetTorsoPitch, bodySpeed, safeDt);
    _torsoRoll = _damp(_torsoRoll, targetTorsoRoll, bodySpeed, safeDt);
    _headYaw = _damp(_headYaw, targetHeadYaw, 13.0, safeDt);
    _headPitch = _damp(_headPitch, targetHeadPitch, 13.0, safeDt);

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

    bodyPivot.position = vm.Vector3(_bodyX, _bodyY, _bodyZ);
    bodyPivot.scale = vm.Vector3.all(1.0);
    bodyPivot.rotation = vm.Quaternion.euler(_bodyYaw, _bodyPitch, _bodyRoll);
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

    // Keep underfoot cyber ring stationary
    baseRingNode.rotation = vm.Quaternion.identity();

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

    // Only update PBR emissive uniforms when values actually change
    final flashQuant = hitFlash > 0.05 ? (hitFlash * 20).roundToDouble() / 20.0 : 0.0;
    if (flashQuant != _lastHitFlash) {
      _lastHitFlash = flashQuant;
      final flashVec = flashQuant > 0.0
          ? vm.Vector4(1.4 * flashQuant, 0.35 * flashQuant, 0.35 * flashQuant, 1.0)
          : vm.Vector4(0, 0, 0, 1);
      for (final m in armorMaterials) {
        m.emissiveFactor = flashVec;
      }
    }

    // Subtle emissive accent pulse (restrained so sculpted curves stay crisp)
    final glowBoost = 0.70 + chargeRatio * 0.75 + (emote == NaviEmote.focusSync ? 0.32 : 0.0);
    final glowQuant = (glowBoost * 20).roundToDouble() / 20.0;
    if (glowQuant != _lastGlowBoost) {
      _lastGlowBoost = glowQuant;
      final hdr = colorToHdrVec4(baseGlowColor, intensity: glowQuant);
      for (final gm in glowMaterials) {
        gm.emissiveFactor = hdr;
      }
    }
  }
}

/// Procedurally constructs a sleek, aerodynamic, organically contoured 3D
/// NetNavi in `flutter_scene` using smooth multi-ring anatomical lofts and
/// curved armor shells (eliminating blocky rectangular plates and harsh seams).
class NaviMeshBuilder {
  static NaviRig build(NetNaviProfile profile) {
    // ---- LAYERED REALISTIC PBR MATERIALS ----
    final primaryMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(profile.primaryColor)
      ..metallicFactor = profile.metallic
      ..roughnessFactor = profile.roughness
      ..clearcoat = (0.58 - profile.roughness * 0.35).clamp(0.18, 0.68)
      ..clearcoatRoughness = (profile.roughness * 0.42).clamp(0.08, 0.32);

    final secondaryMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(profile.secondaryColor)
      ..metallicFactor = (profile.metallic * 0.85).clamp(0.18, 0.92)
      ..roughnessFactor = (profile.roughness + 0.14).clamp(0.22, 0.88)
      ..clearcoat = 0.24
      ..clearcoatRoughness = 0.28;

    final carbonUndersuitMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF151C2B))
      ..metallicFactor = 0.25
      ..roughnessFactor = 0.66;

    final titaniumJointMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF7D8DA6))
      ..metallicFactor = 0.88
      ..roughnessFactor = 0.22
      ..clearcoat = 0.28
      ..clearcoatRoughness = 0.16;

    final faceSkinMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFFEBC5A8))
      ..metallicFactor = 0.0
      ..roughnessFactor = 0.56
      ..specular = 0.35;

    final smokedGlassMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF0A1220))
      ..metallicFactor = 0.18
      ..roughnessFactor = 0.08
      ..clearcoat = 0.92
      ..clearcoatRoughness = 0.05;

    final glowMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(profile.glowColor)
      ..metallicFactor = 0.08
      ..roughnessFactor = 0.18
      ..emissiveFactor = colorToHdrVec4(profile.glowColor, intensity: 0.72);

    final accentCeramicMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFFE8F1FA))
      ..metallicFactor = 0.42
      ..roughnessFactor = 0.20
      ..clearcoat = 0.50
      ..clearcoatRoughness = 0.14;

    final armorMaterials = [primaryMat, secondaryMat];
    final glowMaterials = [glowMat];

    final root = Node(name: 'navi_${profile.id}');
    final bodyPivot = Node(name: 'body_pivot');
    root.add(bodyPivot);

    final baseRingNode = Node(
      name: 'base_ring',
      mesh: Mesh(
        TorusGeometry(radius: 0.42, tubeRadius: 0.015, radialSegments: 32, tubularSegments: 10),
        glowMat,
      ),
    )..position = vm.Vector3(0, 0.018, 0);
    root.add(baseRingNode);

    final torsoScaleX = switch (profile.chassis) {
      ChassisStyle.aegis => 1.16,
      ChassisStyle.phantom => 0.88,
      ChassisStyle.striker => 1.0,
      ChassisStyle.techCore => 1.04,
    };
    final chestDepthScale = switch (profile.chassis) {
      ChassisStyle.aegis => 1.16,
      ChassisStyle.phantom => 0.90,
      ChassisStyle.striker => 1.0,
      ChassisStyle.techCore => 1.06,
    };

    // =========================================================================
    // 1. SLEEK ORGANIC PELVIS, TAPERED WAIST & SCULPTED PECTORAL CUIRASS
    // =========================================================================

    // Smooth anatomical pelvis shell (organic curvature — no boxy slabs!)
    final pelvis = Node(
      name: 'pelvis',
      mesh: Mesh(
        SculptedGeometry.loft(
          [
            LoftRing(y: -0.095, rx: 0.048, rzFront: 0.070, rzBack: 0.068, superellipse: 2.0, frontRidge: 0.014),
            LoftRing(y: -0.045, rx: 0.136 * torsoScaleX, rzFront: 0.102, rzBack: 0.106, superellipse: 2.15, frontRidge: 0.016),
            LoftRing(y: 0.025, rx: 0.162 * torsoScaleX, rzFront: 0.112, rzBack: 0.114, superellipse: 2.25, frontRidge: 0.012),
            LoftRing(y: 0.088, rx: 0.146 * torsoScaleX, rzFront: 0.100, rzBack: 0.104, superellipse: 2.15),
          ],
          segments: 28,
        ),
        secondaryMat,
      ),
    )..position = vm.Vector3(0, 0.82, 0);
    bodyPivot.add(pelvis);

    // Curved flush belt sash & glowing core clasp
    pelvis.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.curvedBand(
            radiusX: 0.160 * torsoScaleX,
            radiusZ: 0.116,
            height: 0.044,
            thickness: 0.016,
            arcRadians: math.pi * 0.95,
            yCurveBow: -0.014,
            segments: 22,
          ),
          titaniumJointMat,
        ),
      )..position = vm.Vector3(0, 0.045, 0.004),
    );
    pelvis.add(
      Node(
        mesh: Mesh(SphereGeometry(radius: 0.030, segments: 14, rings: 10), glowMat),
      )
        ..position = vm.Vector3(0, 0.032, 0.122)
        ..scale = vm.Vector3(1.15, 0.85, 0.55),
    );

    // Articulated upper-body pivot at waist
    final torsoPivot = Node(name: 'torso_pivot')..position = vm.Vector3(0, 0.90, 0);
    bodyPivot.add(torsoPivot);

    // Smooth athletic hourglass abdomen/obliques core
    final waist = Node(
      name: 'waist',
      mesh: Mesh(
        SculptedGeometry.loft(
          [
            LoftRing(y: -0.10, rx: 0.136 * torsoScaleX, rzFront: 0.094, rzBack: 0.098, zOffset: -0.004, superellipse: 2.05),
            LoftRing(y: -0.02, rx: 0.132 * torsoScaleX, rzFront: 0.100, rzBack: 0.095, zOffset: 0.005, superellipse: 2.0),
            LoftRing(y: 0.06, rx: 0.152 * torsoScaleX, rzFront: 0.112, rzBack: 0.104, zOffset: 0.007, superellipse: 2.1),
            LoftRing(y: 0.13, rx: 0.178 * torsoScaleX, rzFront: 0.124, rzBack: 0.114, zOffset: 0.005, superellipse: 2.15),
          ],
          segments: 28,
        ),
        carbonUndersuitMat,
      ),
    )..position = vm.Vector3(0, 0.09, 0);
    torsoPivot.add(waist);

    // Flush curved anatomical rib/ab bands (curved arcs hugging the torso, NOT flat bricks!)
    for (var i = 0; i < 2; i++) {
      final yOff = -0.032 + i * 0.056;
      final rScale = 0.96 + i * 0.08;
      waist.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.curvedBand(
              radiusX: 0.140 * rScale * torsoScaleX,
              radiusZ: 0.108 * rScale,
              height: 0.036,
              thickness: 0.014,
              arcRadians: math.pi * 0.62,
              yCurveBow: -0.008,
              segments: 18,
            ),
            secondaryMat,
          ),
        )..position = vm.Vector3(0, yOff, 0.004),
      );
    }

    // Sleek organically contoured V-tapered pectoral cuirass & ribcage
    final chest = Node(
      name: 'chest',
      mesh: Mesh(
        SculptedGeometry.loft(
          [
            LoftRing(
              y: -0.155,
              rx: 0.162 * torsoScaleX,
              rzFront: 0.115 * chestDepthScale,
              rzBack: 0.108 * chestDepthScale,
              superellipse: 2.1,
            ),
            LoftRing(
              y: -0.065,
              rx: 0.202 * torsoScaleX,
              rzFront: 0.152 * chestDepthScale,
              rzBack: 0.128 * chestDepthScale,
              zOffset: 0.012,
              superellipse: 2.2,
              frontRidge: 0.016,
              backRidge: 0.012,
            ),
            LoftRing(
              y: 0.045,
              rx: 0.244 * torsoScaleX,
              rzFront: 0.172 * chestDepthScale,
              rzBack: 0.145 * chestDepthScale,
              zOffset: 0.016,
              superellipse: 2.25,
              frontRidge: 0.022,
              backRidge: 0.014,
            ),
            LoftRing(
              y: 0.125,
              rx: 0.226 * torsoScaleX,
              rzFront: 0.136 * chestDepthScale,
              rzBack: 0.132 * chestDepthScale,
              zOffset: 0.004,
              superellipse: 2.15,
              frontRidge: 0.010,
            ),
            LoftRing(
              y: 0.182,
              rx: 0.148 * torsoScaleX,
              rzFront: 0.095 * chestDepthScale,
              rzBack: 0.100 * chestDepthScale,
              zOffset: -0.006,
              superellipse: 2.05,
            ),
          ],
          segments: 32,
        ),
        primaryMat,
      ),
    )..position = vm.Vector3(0, 0.31, 0);
    torsoPivot.add(chest);

    // Flush curved collar gorget + upper chest accent band (wraps seamlessly around chest!)
    chest.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.curvedBand(
            radiusX: 0.112 * torsoScaleX,
            radiusZ: 0.102,
            height: 0.058,
            thickness: 0.020,
            arcRadians: math.pi * 1.45,
            topRadiusScale: 0.90,
            yCurveBow: -0.014,
            segments: 24,
          ),
          secondaryMat,
        ),
      )
        ..position = vm.Vector3(0, 0.165, -0.005)
        ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), math.pi),
    );
    chest.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.curvedBand(
            radiusX: 0.244 * torsoScaleX,
            radiusZ: 0.174 * chestDepthScale,
            height: 0.052,
            thickness: 0.014,
            arcRadians: math.pi * 0.72,
            yCurveBow: -0.024,
            segments: 24,
          ),
          secondaryMat,
        ),
      )..position = vm.Vector3(0, 0.090, 0.012),
    );

    // Chassis-specific chest core styling (smooth round/curved forms)
    if (profile.chassis == ChassisStyle.aegis) {
      chest.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.curvedBand(
              radiusX: 0.258 * torsoScaleX,
              radiusZ: 0.184 * chestDepthScale,
              height: 0.088,
              thickness: 0.024,
              arcRadians: math.pi * 0.82,
              yCurveBow: -0.020,
              segments: 24,
            ),
            secondaryMat,
          ),
        )..position = vm.Vector3(0, 0.105, 0.018),
      );
      chest.add(
        Node(
          mesh: Mesh(
            TorusGeometry(radius: 0.082, tubeRadius: 0.018, radialSegments: 24, tubularSegments: 10),
            titaniumJointMat,
          ),
        )
          ..position = vm.Vector3(0, 0.025, 0.182 * chestDepthScale)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi / 2),
      );
      chest.add(
        Node(
          mesh: Mesh(SphereGeometry(radius: 0.064, segments: 20, rings: 14), glowMat),
        )
          ..position = vm.Vector3(0, 0.025, 0.178 * chestDepthScale)
          ..scale = vm.Vector3(1.0, 1.0, 0.45),
      );
    } else if (profile.chassis == ChassisStyle.techCore) {
      chest.add(
        Node(
          mesh: Mesh(
            TorusGeometry(radius: 0.090, tubeRadius: 0.020, radialSegments: 26, tubularSegments: 12),
            titaniumJointMat,
          ),
        )
          ..position = vm.Vector3(0, 0.028, 0.176 * chestDepthScale)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi / 2),
      );
      chest.add(
        Node(
          mesh: Mesh(
            TorusGeometry(radius: 0.065, tubeRadius: 0.009, radialSegments: 22, tubularSegments: 8),
            secondaryMat,
          ),
        )
          ..position = vm.Vector3(0, 0.028, 0.186 * chestDepthScale)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi / 2),
      );
      chest.add(
        Node(
          mesh: Mesh(SphereGeometry(radius: 0.056, segments: 20, rings: 14), glowMat),
        )..position = vm.Vector3(0, 0.028, 0.176 * chestDepthScale),
      );
    } else {
      // Smooth recessed circular/beveled Navi Emblem core
      chest.add(
        Node(
          mesh: Mesh(
            TorusGeometry(radius: 0.074, tubeRadius: 0.015, radialSegments: 24, tubularSegments: 10),
            titaniumJointMat,
          ),
        )
          ..position = vm.Vector3(0, 0.032, 0.176 * chestDepthScale)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi / 2),
      );
      chest.add(
        Node(
          mesh: Mesh(SphereGeometry(radius: 0.060, segments: 20, rings: 14), glowMat),
        )
          ..position = vm.Vector3(0, 0.032, 0.172 * chestDepthScale)
          ..scale = vm.Vector3(1.0, 1.0, 0.42),
      );
    }

    // =========================================================================
    // 2. ANATOMICAL NECK, SCULPTED FACE & AERODYNAMIC HELMET
    // =========================================================================
    final headNode = Node(name: 'head')..position = vm.Vector3(0, 0.62, 0.008);
    torsoPivot.add(headNode);

    headNode.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: -0.155, rx: 0.070, rzFront: 0.066, rzBack: 0.070, zOffset: -0.010),
              LoftRing(y: -0.095, rx: 0.058, rzFront: 0.056, rzBack: 0.062, zOffset: -0.004),
              LoftRing(y: -0.040, rx: 0.060, rzFront: 0.060, rzBack: 0.064, zOffset: 0.0),
            ],
            segments: 22,
          ),
          carbonUndersuitMat,
        ),
      ),
    );

    // High-res sculpted anatomical face with smooth chin, jawline & cheekbones
    headNode.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: -0.102, rx: 0.030, rzFront: 0.056, rzBack: 0.040, zOffset: 0.036, superellipse: 1.95, frontRidge: 0.007),
              LoftRing(y: -0.076, rx: 0.066, rzFront: 0.094, rzBack: 0.070, zOffset: 0.024, superellipse: 2.05, frontRidge: 0.011),
              LoftRing(y: -0.038, rx: 0.095, rzFront: 0.112, rzBack: 0.095, zOffset: 0.014, superellipse: 2.0, frontRidge: 0.009),
              LoftRing(y: 0.004, rx: 0.107, rzFront: 0.118, rzBack: 0.112, zOffset: 0.006, superellipse: 2.0, frontRidge: 0.008),
              LoftRing(y: 0.052, rx: 0.110, rzFront: 0.116, rzBack: 0.118, zOffset: 0.0, superellipse: 2.0),
              LoftRing(y: 0.098, rx: 0.096, rzFront: 0.100, rzBack: 0.108, zOffset: -0.008, superellipse: 2.0),
              LoftRing(y: 0.128, rx: 0.056, rzFront: 0.062, rzBack: 0.068, zOffset: -0.010, superellipse: 2.0),
            ],
            segments: 30,
          ),
          faceSkinMat,
        ),
      ),
    );

    // Smooth aerodynamic helmet dome (no hardEdge ridge!)
    headNode.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: -0.048, rx: 0.116, rzFront: 0.046, rzBack: 0.126, zOffset: -0.036, superellipse: 2.15),
              LoftRing(y: 0.015, rx: 0.132, rzFront: 0.090, rzBack: 0.148, zOffset: -0.025, superellipse: 2.15),
              LoftRing(y: 0.064, rx: 0.135, rzFront: 0.130, rzBack: 0.152, zOffset: -0.010, superellipse: 2.15, frontRidge: 0.014),
              LoftRing(y: 0.112, rx: 0.124, rzFront: 0.120, rzBack: 0.144, zOffset: -0.014, superellipse: 2.1, frontRidge: 0.012, backRidge: 0.010),
              LoftRing(y: 0.148, rx: 0.090, rzFront: 0.094, rzBack: 0.114, zOffset: -0.018, superellipse: 2.05),
              LoftRing(y: 0.172, rx: 0.044, rzFront: 0.050, rzBack: 0.066, zOffset: -0.020, superellipse: 2.0),
            ],
            segments: 32,
          ),
          primaryMat,
        ),
      ),
    );

    // Curved aerodynamic brow visor peak + smooth curved cheek guards
    headNode.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.curvedBand(
            radiusX: 0.135,
            radiusZ: 0.137,
            height: 0.042,
            thickness: 0.018,
            arcRadians: math.pi * 0.78,
            topRadiusScale: 0.94,
            yCurveBow: -0.018,
            segments: 24,
          ),
          primaryMat,
        ),
      )..position = vm.Vector3(0, 0.058, 0.004),
    );
    // Smooth curved lower helmet cheek-guard collar framing the face cleanly
    for (final side in [-1.0, 1.0]) {
      headNode.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.curvedBand(
              radiusX: 0.122,
              radiusZ: 0.126,
              height: 0.072,
              thickness: 0.018,
              arcRadians: math.pi * 0.28,
              topRadiusScale: 1.06,
              segments: 12,
            ),
            primaryMat,
          ),
        )
          ..position = vm.Vector3(0, -0.036, 0.004)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), side * 0.96),
      );

      // Smooth stepped ear-pods
      final earPod = Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: -0.024, rx: 0.062, rz: 0.066, superellipse: 2.1),
              LoftRing(y: 0.006, rx: 0.056, rz: 0.060, superellipse: 2.1),
              LoftRing(y: 0.024, rx: 0.042, rz: 0.044, superellipse: 2.0),
            ],
            segments: 22,
          ),
          secondaryMat,
        ),
      )
        ..position = vm.Vector3(side * 0.134, 0.012, -0.012)
        ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), -side * math.pi / 2);
      headNode.add(earPod);

      earPod.add(
        Node(
          mesh: Mesh(
            TorusGeometry(radius: 0.035, tubeRadius: 0.0065, radialSegments: 20, tubularSegments: 8),
            titaniumJointMat,
          ),
        )..position = vm.Vector3(0, 0.022, 0),
      );
      earPod.add(
        Node(
          mesh: Mesh(SphereGeometry(radius: 0.024, segments: 14, rings: 10), glowMat),
        )
          ..position = vm.Vector3(0, 0.022, 0)
          ..scale = vm.Vector3(1.0, 0.35, 1.0),
      );
    }

    // Curved smoked-glass optics & eyes/visor
    if (profile.helmet == HelmetStyle.cyberVisor ||
        profile.helmet == HelmetStyle.samuraiCrest) {
      headNode.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.curvedBand(
              radiusX: 0.124,
              radiusZ: 0.132,
              height: 0.054,
              thickness: 0.014,
              arcRadians: math.pi * 0.72,
              yCurveBow: -0.010,
              segments: 24,
            ),
            smokedGlassMat,
          ),
        )..position = vm.Vector3(0, 0.012, 0.006),
      );
      headNode.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.curvedBand(
              radiusX: 0.126,
              radiusZ: 0.134,
              height: 0.020,
              thickness: 0.008,
              arcRadians: math.pi * 0.62,
              yCurveBow: -0.008,
              segments: 22,
            ),
            glowMat,
          ),
        )..position = vm.Vector3(0, 0.012, 0.008),
      );
    } else {
      headNode.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.curvedBand(
              radiusX: 0.114,
              radiusZ: 0.122,
              height: 0.038,
              thickness: 0.008,
              arcRadians: math.pi * 0.50,
              yCurveBow: -0.005,
              segments: 18,
            ),
            smokedGlassMat,
          ),
        )..position = vm.Vector3(0, 0.014, 0.005),
      );
      for (final side in [-1.0, 1.0]) {
        headNode.add(
          Node(
            mesh: Mesh(SphereGeometry(radius: 0.022, segments: 14, rings: 10), glowMat),
          )
            ..position = vm.Vector3(side * 0.044, 0.014, 0.118)
            ..rotation = vm.Quaternion.euler(side * 0.28, 0.0, -side * 0.10)
            ..scale = vm.Vector3(1.15, 0.62, 0.35),
        );
      }
    }

    // Custom Sculpted Helmet Crests (swept blades & smooth curves!)
    switch (profile.helmet) {
      case HelmetStyle.aeroFin:
        headNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.sweptBlade(
                length: 0.22,
                rootChord: 0.09,
                tipChord: 0.03,
                thickness: 0.044,
                sweepZ: -0.14,
              ),
              secondaryMat,
            ),
          )
            ..position = vm.Vector3(0, 0.132, 0.06)
            ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), -1.15),
        );
        headNode.add(
          Node(
            mesh: Mesh(SphereGeometry(radius: 0.022, segments: 14, rings: 10), glowMat),
          )
            ..position = vm.Vector3(0, 0.088, 0.126)
            ..scale = vm.Vector3(0.72, 1.05, 0.45),
        );
      case HelmetStyle.samuraiCrest:
        for (final side in [-1.0, 1.0]) {
          headNode.add(
            Node(
              mesh: Mesh(
                SculptedGeometry.sweptBlade(
                  length: 0.22,
                  rootChord: 0.048,
                  tipChord: 0.012,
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
          Node(mesh: Mesh(SphereGeometry(radius: 0.020, segments: 12, rings: 10), glowMat))
            ..position = vm.Vector3(0, 0.092, 0.128),
        );
      case HelmetStyle.cyberVisor:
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
                height: 0.046,
                thickness: 0.015,
                arcRadians: math.pi * 0.62,
                topRadiusScale: 1.08,
                segments: 18,
              ),
              secondaryMat,
            ),
          )..position = vm.Vector3(0, -0.062, 0.018),
        );
      case HelmetStyle.valkyrieCrown:
        for (final side in [-1.0, 1.0]) {
          headNode.add(
            Node(
              mesh: Mesh(
                SculptedGeometry.sweptBlade(
                  length: 0.24,
                  rootChord: 0.082,
                  tipChord: 0.016,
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
                height: 0.036,
                thickness: 0.013,
                arcRadians: math.pi * 0.56,
                yCurveBow: 0.018,
                segments: 18,
              ),
              accentCeramicMat,
            ),
          )..position = vm.Vector3(0, 0.098, 0.008),
        );
      case HelmetStyle.stealthHood:
        headNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.loft(
                const [
                  LoftRing(y: 0.055, rx: 0.152, rzFront: 0.150, rzBack: 0.165, zOffset: -0.008, superellipse: 2.0, frontRidge: 0.022),
                  LoftRing(y: 0.130, rx: 0.142, rzFront: 0.138, rzBack: 0.162, zOffset: -0.015, superellipse: 1.95, frontRidge: 0.018),
                  LoftRing(y: 0.188, rx: 0.082, rzFront: 0.088, rzBack: 0.130, zOffset: -0.030, superellipse: 1.9),
                ],
                segments: 22,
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
                height: 0.070,
                thickness: 0.016,
                arcRadians: math.pi * 0.68,
                topRadiusScale: 1.06,
                yCurveBow: 0.010,
                segments: 18,
              ),
              carbonUndersuitMat,
            ),
          )..position = vm.Vector3(0, -0.052, 0.016),
        );
    }

    // =========================================================================
    // 3. ORGANIC SHOULDERS, SCULPTED ARMS, HANDS & AERODYNAMIC WEAPON RIGS
    // =========================================================================
    final shoulderX = 0.275 * torsoScaleX;
    final pauldronScale = profile.chassis == ChassisStyle.aegis ? 1.22 : 1.0;

    Node buildPauldron(double side) {
      final pNode = Node(name: side < 0 ? 'left_pauldron' : 'right_pauldron');
      // Smooth teardrop curved deltoid shell (organic, zero boxy edges!)
      pNode.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.loft(
              [
                LoftRing(y: -0.088 * pauldronScale, rx: 0.090 * pauldronScale, rzFront: 0.094 * pauldronScale, rzBack: 0.094 * pauldronScale, xOffset: side * 0.016, superellipse: 2.15),
                LoftRing(y: -0.020 * pauldronScale, rx: 0.110 * pauldronScale, rzFront: 0.112 * pauldronScale, rzBack: 0.112 * pauldronScale, xOffset: side * 0.010, superellipse: 2.2),
                LoftRing(y: 0.048 * pauldronScale, rx: 0.098 * pauldronScale, rzFront: 0.100 * pauldronScale, rzBack: 0.100 * pauldronScale, xOffset: -side * 0.008, superellipse: 2.1),
                LoftRing(y: 0.094 * pauldronScale, rx: 0.054 * pauldronScale, rzFront: 0.060 * pauldronScale, rzBack: 0.060 * pauldronScale, xOffset: -side * 0.022, superellipse: 2.0),
              ],
              segments: 26,
            ),
            primaryMat,
          ),
        )..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), -side * 0.22),
      );
      // Curved trim rim along shoulder edge
      pNode.add(
        Node(
          mesh: Mesh(
            TorusGeometry(radius: 0.096 * pauldronScale, tubeRadius: 0.012 * pauldronScale, radialSegments: 22, tubularSegments: 8),
            secondaryMat,
          ),
        )
          ..position = vm.Vector3(side * 0.014 * pauldronScale, -0.065 * pauldronScale, 0)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), -side * 0.22),
      );
      return pNode;
    }

    void attachSculptedUpperArm(Node armPivot, double side) {
      armPivot.add(buildPauldron(side));
      // Smooth anatomical bicep/tricep contour
      armPivot.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.loft(
              const [
                LoftRing(y: -0.275, rx: 0.052, rzFront: 0.054, rzBack: 0.054, superellipse: 2.0),
                LoftRing(y: -0.195, rx: 0.064, rzFront: 0.072, rzBack: 0.066, zOffset: 0.004, superellipse: 2.0),
                LoftRing(y: -0.105, rx: 0.068, rzFront: 0.076, rzBack: 0.070, zOffset: 0.003, superellipse: 2.05),
                LoftRing(y: -0.020, rx: 0.064, rzFront: 0.066, rzBack: 0.066, superellipse: 2.05),
              ],
              segments: 24,
            ),
            carbonUndersuitMat,
          ),
        ),
      );
      // Smooth rounded elbow ball-joint + curved rear elbow cap
      armPivot.add(
        Node(mesh: Mesh(SphereGeometry(radius: 0.052, segments: 16, rings: 12), titaniumJointMat))
          ..position = vm.Vector3(0, -0.275, 0),
      );
    }

    // ---- LEFT ARM ----
    final leftArmPivot = Node(name: 'left_arm')..position = vm.Vector3(-shoulderX, 0.40, 0);
    torsoPivot.add(leftArmPivot);
    attachSculptedUpperArm(leftArmPivot, -1.0);

    final leftElbowPivot = Node(name: 'left_elbow')..position = vm.Vector3(0, -0.275, 0);
    leftArmPivot.add(leftElbowPivot);

    // Smooth aerodynamic tapered forearm vambrace (organic superellipse: 2.15!)
    leftElbowPivot.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: -0.262, rx: 0.056, rzFront: 0.058, rzBack: 0.060, superellipse: 2.1),
              LoftRing(y: -0.190, rx: 0.072, rzFront: 0.076, rzBack: 0.082, superellipse: 2.15, backRidge: 0.014),
              LoftRing(y: -0.085, rx: 0.076, rzFront: 0.080, rzBack: 0.086, superellipse: 2.15, backRidge: 0.016),
              LoftRing(y: -0.015, rx: 0.058, rzFront: 0.062, rzBack: 0.066, superellipse: 2.05),
            ],
            segments: 26,
          ),
          primaryMat,
        ),
      ),
    );
    // Flush glowing wrist ring
    leftElbowPivot.add(
      Node(
        mesh: Mesh(
          TorusGeometry(radius: 0.062, tubeRadius: 0.009, radialSegments: 20, tubularSegments: 8),
          glowMat,
        ),
      )..position = vm.Vector3(0, -0.235, 0),
    );

    if (profile.weapon == WeaponStyle.twinGauntlets) {
      // Smooth contoured power-fist gauntlet
      leftElbowPivot.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.loft(
              const [
                LoftRing(y: -0.385, rx: 0.072, rzFront: 0.080, rzBack: 0.076, superellipse: 2.3),
                LoftRing(y: -0.320, rx: 0.086, rzFront: 0.094, rzBack: 0.088, superellipse: 2.35, frontRidge: 0.014),
                LoftRing(y: -0.250, rx: 0.070, rzFront: 0.074, rzBack: 0.072, superellipse: 2.15),
              ],
              segments: 22,
            ),
            secondaryMat,
          ),
        ),
      );
      leftElbowPivot.add(
        Node(
          mesh: Mesh(
            TorusGeometry(radius: 0.086, tubeRadius: 0.014, radialSegments: 20, tubularSegments: 8),
            glowMat,
          ),
        )..position = vm.Vector3(0, -0.340, 0.008),
      );
    } else {
      // Smooth ergonomic sculpted fist/hand (curved palm + organic curled fingers)
      final leftHand = Node(name: 'left_hand')..position = vm.Vector3(0, -0.295, 0.004);
      leftElbowPivot.add(leftHand);
      leftHand.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.loft(
              const [
                LoftRing(y: -0.075, rx: 0.036, rzFront: 0.044, rzBack: 0.038, zOffset: 0.008, superellipse: 2.1),
                LoftRing(y: -0.025, rx: 0.044, rzFront: 0.050, rzBack: 0.046, superellipse: 2.15),
                LoftRing(y: 0.032, rx: 0.040, rzFront: 0.044, rzBack: 0.044, superellipse: 2.05),
              ],
              segments: 20,
            ),
            secondaryMat,
          ),
        ),
      );
      leftHand.add(
        Node(mesh: Mesh(SphereGeometry(radius: 0.022, segments: 12, rings: 10), titaniumJointMat))
          ..position = vm.Vector3(0.032, -0.015, 0.034)
          ..scale = vm.Vector3(0.7, 1.35, 0.8),
      );
    }

    // ---- RIGHT ARM (Primary Weapon Arm!) ----
    final rightArmPivot = Node(name: 'right_arm')..position = vm.Vector3(shoulderX, 0.40, 0);
    torsoPivot.add(rightArmPivot);
    attachSculptedUpperArm(rightArmPivot, 1.0);

    final rightElbowPivot = Node(name: 'right_elbow')..position = vm.Vector3(0, -0.275, 0);
    rightArmPivot.add(rightElbowPivot);

    final weaponNode = Node(name: 'weapon_rig')..position = vm.Vector3(0, -0.025, 0);
    rightElbowPivot.add(weaponNode);

    switch (profile.weapon) {
      case WeaponStyle.plasmaBuster:
        // Sleek aerodynamic contoured Mega Buster (smooth curves, no blocky slabs!)
        weaponNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.loft(
                const [
                  LoftRing(y: -0.360, rx: 0.078, rzFront: 0.080, rzBack: 0.080, superellipse: 2.2),
                  LoftRing(y: -0.325, rx: 0.096, rzFront: 0.100, rzBack: 0.100, superellipse: 2.15, frontRidge: 0.010),
                  LoftRing(y: -0.195, rx: 0.116, rzFront: 0.122, rzBack: 0.118, superellipse: 2.15, frontRidge: 0.014, backRidge: 0.010),
                  LoftRing(y: -0.075, rx: 0.106, rzFront: 0.112, rzBack: 0.108, superellipse: 2.15),
                  LoftRing(y: 0.0, rx: 0.068, rzFront: 0.072, rzBack: 0.072, superellipse: 2.05),
                ],
                segments: 28,
              ),
              primaryMat,
            ),
          ),
        );
        weaponNode.add(
          Node(
            mesh: Mesh(
              TorusGeometry(radius: 0.116, tubeRadius: 0.012, radialSegments: 24, tubularSegments: 8),
              secondaryMat,
            ),
          )..position = vm.Vector3(0, -0.190, 0),
        );
        weaponNode.add(
          Node(
            mesh: Mesh(
              TorusGeometry(radius: 0.082, tubeRadius: 0.014, radialSegments: 24, tubularSegments: 10),
              titaniumJointMat,
            ),
          )..position = vm.Vector3(0, -0.362, 0),
        );
        weaponNode.add(
          Node(mesh: Mesh(SphereGeometry(radius: 0.056, segments: 18, rings: 12), glowMat))
            ..position = vm.Vector3(0, -0.358, 0),
        );
      case WeaponStyle.beamBlade:
        weaponNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.loft(
                const [
                  LoftRing(y: -0.24, rx: 0.066, rzFront: 0.074, rzBack: 0.072, superellipse: 2.15),
                  LoftRing(y: -0.12, rx: 0.080, rzFront: 0.088, rzBack: 0.084, superellipse: 2.15, frontRidge: 0.012),
                  LoftRing(y: 0.0, rx: 0.062, rzFront: 0.066, rzBack: 0.066, superellipse: 2.05),
                ],
                segments: 24,
              ),
              secondaryMat,
            ),
          ),
        );
        weaponNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.sweptBlade(
                length: 0.64,
                rootChord: 0.115,
                tipChord: 0.022,
                thickness: 0.026,
                sweepZ: 0.05,
              ),
              glowMat,
            ),
          )
            ..position = vm.Vector3(0, -0.24, 0.035)
            ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi),
        );
      case WeaponStyle.twinGauntlets:
        weaponNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.loft(
                const [
                  LoftRing(y: -0.360, rx: 0.072, rzFront: 0.080, rzBack: 0.076, superellipse: 2.3),
                  LoftRing(y: -0.295, rx: 0.086, rzFront: 0.094, rzBack: 0.088, superellipse: 2.35, frontRidge: 0.014),
                  LoftRing(y: -0.140, rx: 0.082, rzFront: 0.086, rzBack: 0.088, superellipse: 2.15),
                  LoftRing(y: 0.0, rx: 0.062, rzFront: 0.066, rzBack: 0.066, superellipse: 2.05),
                ],
                segments: 24,
              ),
              primaryMat,
            ),
          ),
        );
        weaponNode.add(
          Node(
            mesh: Mesh(
              TorusGeometry(radius: 0.086, tubeRadius: 0.014, radialSegments: 22, tubularSegments: 8),
              glowMat,
            ),
          )..position = vm.Vector3(0, -0.315, 0.008),
        );
      case WeaponStyle.railCannon:
        weaponNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.loft(
                const [
                  LoftRing(y: -0.24, rx: 0.074, rzFront: 0.084, rzBack: 0.080, superellipse: 2.3),
                  LoftRing(y: -0.11, rx: 0.086, rzFront: 0.096, rzBack: 0.090, superellipse: 2.3),
                  LoftRing(y: 0.0, rx: 0.064, rzFront: 0.068, rzBack: 0.068, superellipse: 2.1),
                ],
                segments: 22,
              ),
              secondaryMat,
            ),
          ),
        );
        for (final side in [-1.0, 1.0]) {
          weaponNode.add(
            Node(
              mesh: Mesh(
                SculptedGeometry.sweptBlade(
                  length: 0.46,
                  rootChord: 0.064,
                  tipChord: 0.032,
                  thickness: 0.032,
                ),
                primaryMat,
              ),
            )
              ..position = vm.Vector3(side * 0.050, -0.16, 0.02)
              ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi),
          );
        }
        for (var i = 0; i < 3; i++) {
          weaponNode.add(
            Node(
              mesh: Mesh(
                TorusGeometry(radius: 0.064, tubeRadius: 0.010, radialSegments: 20, tubularSegments: 8),
                titaniumJointMat,
              ),
            )..position = vm.Vector3(0, -0.24 - i * 0.11, 0.02),
          );
        }
        weaponNode.add(
          Node(
            mesh: Mesh(
              CylinderGeometry(bottomRadius: 0.016, topRadius: 0.016, height: 0.42, radialSegments: 14),
              glowMat,
            ),
          )..position = vm.Vector3(0, -0.37, 0.02),
        );
    }

    // =========================================================================
    // 4. AERODYNAMIC BACK MODULE
    // =========================================================================
    final backModuleNode = Node(
      name: switch (profile.backModule) {
        BackModuleStyle.dataHalo => 'back_halo',
        BackModuleStyle.holoWings => 'back_wings',
        _ => 'back_module',
      },
    )..position = vm.Vector3(0, 0.34, -0.155 * chestDepthScale);
    torsoPivot.add(backModuleNode);

    switch (profile.backModule) {
      case BackModuleStyle.none:
        backModuleNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.loft(
                const [
                  LoftRing(y: -0.10, rx: 0.075, rzFront: 0.025, rzBack: 0.042, superellipse: 2.1),
                  LoftRing(y: 0.02, rx: 0.095, rzFront: 0.030, rzBack: 0.052, superellipse: 2.15),
                  LoftRing(y: 0.11, rx: 0.068, rzFront: 0.020, rzBack: 0.034, superellipse: 2.0),
                ],
                segments: 20,
              ),
              secondaryMat,
            ),
          ),
        );
      case BackModuleStyle.jetThrusters:
        for (final side in [-1.0, 1.0]) {
          final pod = Node(
            mesh: Mesh(
              SculptedGeometry.loft(
                const [
                  LoftRing(y: -0.17, rx: 0.066, rzFront: 0.070, rzBack: 0.070, superellipse: 2.1),
                  LoftRing(y: -0.10, rx: 0.080, rzFront: 0.088, rzBack: 0.086, superellipse: 2.15),
                  LoftRing(y: 0.06, rx: 0.070, rzFront: 0.080, rzBack: 0.076, superellipse: 2.1, backRidge: 0.014),
                  LoftRing(y: 0.17, rx: 0.040, rzFront: 0.048, rzBack: 0.048, zOffset: 0.012, superellipse: 2.0),
                ],
                segments: 22,
              ),
              secondaryMat,
            ),
          )
            ..position = vm.Vector3(side * 0.148, 0.04, -0.055)
            ..rotation = vm.Quaternion.euler(0, 0.22, -side * 0.16);
          backModuleNode.add(pod);
          pod.add(
            Node(
              mesh: Mesh(
                SculptedGeometry.sweptBlade(
                  length: 0.16,
                  rootChord: 0.075,
                  tipChord: 0.018,
                  thickness: 0.016,
                  sweepZ: -0.05,
                ),
                primaryMat,
              ),
            )
              ..position = vm.Vector3(side * 0.064, 0.04, -0.02)
              ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), -side * 1.15),
          );
          pod.add(
            Node(mesh: Mesh(SphereGeometry(radius: 0.046, segments: 14, rings: 10), glowMat))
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
        for (final side in [-1.0, 1.0]) {
          backModuleNode.add(
            Node(
              mesh: Mesh(
                SculptedGeometry.sweptBlade(
                  length: 0.62,
                  rootChord: 0.17,
                  tipChord: 0.030,
                  thickness: 0.022,
                  sweepZ: -0.14,
                ),
                wingMat,
              ),
            )
              ..position = vm.Vector3(side * 0.08, 0.06, -0.03)
              ..rotation = vm.Quaternion.euler(side * 0.24, -0.12, -side * 1.18),
          );
          backModuleNode.add(
            Node(
              mesh: Mesh(
                SculptedGeometry.sweptBlade(
                  length: 0.42,
                  rootChord: 0.12,
                  tipChord: 0.020,
                  thickness: 0.018,
                  sweepZ: -0.10,
                ),
                wingMat,
              ),
            )
              ..position = vm.Vector3(side * 0.07, -0.04, -0.03)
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
        backModuleNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.curvedBand(
                radiusX: 0.34,
                radiusZ: 0.16,
                height: 0.76,
                thickness: 0.026,
                arcRadians: math.pi * 0.72,
                topRadiusScale: 0.72,
                yCurveBow: -0.04,
                segments: 22,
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
                height: 0.038,
                thickness: 0.014,
                arcRadians: math.pi * 0.68,
                segments: 22,
              ),
              glowMat,
            ),
          )
            ..position = vm.Vector3(0, -0.66, -0.02)
            ..rotation = vm.Quaternion.euler(math.pi, -0.20, 0),
        );
    }

    // =========================================================================
    // 5. SLEEK ORGANIC LEGS, SMOOTH KNEE CAPS & AERODYNAMIC BOOTS
    // =========================================================================
    ({Node hip, Node knee}) buildLeg(String name, double side) {
      final hip = Node(name: name)..position = vm.Vector3(side * 0.116, 0.80, 0);

      // Smooth muscular thigh (organic contour — zero rectangular paddle plates!)
      hip.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.loft(
              const [
                LoftRing(y: -0.360, rx: 0.062, rzFront: 0.066, rzBack: 0.064, superellipse: 2.05),
                LoftRing(y: -0.240, rx: 0.078, rzFront: 0.088, rzBack: 0.080, zOffset: 0.006, superellipse: 2.0),
                LoftRing(y: -0.110, rx: 0.094, rzFront: 0.104, rzBack: 0.092, zOffset: 0.005, superellipse: 2.05),
                LoftRing(y: 0.0, rx: 0.088, rzFront: 0.090, rzBack: 0.088, superellipse: 2.05),
              ],
              segments: 26,
            ),
            carbonUndersuitMat,
          ),
        ),
      );

      // Sleek curved outer thigh armor wrap hugging the quad seamlessly!
      hip.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.curvedBand(
              radiusX: 0.095,
              radiusZ: 0.102,
              height: 0.22,
              thickness: 0.016,
              arcRadians: math.pi * 0.72,
              topRadiusScale: 1.12,
              yCurveBow: 0.016,
              segments: 16,
            ),
            primaryMat,
          ),
        )
          ..position = vm.Vector3(0, -0.165, 0.004)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), side * 0.55),
      );

      // Smooth rounded titanium knee joint + sculpted curved patella armor dome
      hip.add(
        Node(mesh: Mesh(SphereGeometry(radius: 0.062, segments: 18, rings: 12), titaniumJointMat))
          ..position = vm.Vector3(0, -0.365, 0.0),
      );
      hip.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.loft(
              const [
                LoftRing(y: -0.056, rx: 0.036, rzFront: 0.042, rzBack: 0.020, superellipse: 1.9),
                LoftRing(y: 0.0, rx: 0.052, rzFront: 0.056, rzBack: 0.022, superellipse: 2.0, frontRidge: 0.014),
                LoftRing(y: 0.056, rx: 0.038, rzFront: 0.040, rzBack: 0.020, superellipse: 1.9),
              ],
              segments: 18,
            ),
            secondaryMat,
          ),
        )..position = vm.Vector3(0, -0.362, 0.046),
      );

      // Articulated knee pivot parenting the lower leg greave & athletic boot
      final knee = Node(name: '${name}_knee')..position = vm.Vector3(0, -0.365, 0);
      hip.add(knee);

      // Sleek continuous calf & shin greave (smooth superellipse: 2.12, zero stair-steps!)
      knee.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.loft(
              const [
                LoftRing(y: -0.350, rx: 0.068, rzFront: 0.088, rzBack: 0.068, zOffset: 0.012, superellipse: 2.15, frontRidge: 0.014),
                LoftRing(y: -0.255, rx: 0.082, rzFront: 0.094, rzBack: 0.086, zOffset: -0.004, superellipse: 2.12, frontRidge: 0.020),
                LoftRing(y: -0.130, rx: 0.095, rzFront: 0.092, rzBack: 0.116, zOffset: -0.012, superellipse: 2.10, frontRidge: 0.022, backRidge: 0.012),
                LoftRing(y: -0.030, rx: 0.084, rzFront: 0.084, rzBack: 0.090, zOffset: -0.004, superellipse: 2.12, frontRidge: 0.016),
                LoftRing(y: 0.005, rx: 0.066, rzFront: 0.068, rzBack: 0.070, superellipse: 2.05),
              ],
              segments: 28,
            ),
            primaryMat,
          ),
        ),
      );

      // Sleek ankle discs
      for (final ankleSide in [-1.0, 1.0]) {
        knee.add(
          Node(mesh: Mesh(SphereGeometry(radius: 0.028, segments: 14, rings: 10), titaniumJointMat))
            ..position = vm.Vector3(ankleSide * 0.072, -0.335, 0.0)
            ..scale = vm.Vector3(0.45, 1.0, 1.0),
        );
      }

      // Smooth contoured athletic combat boot (rounded aerodynamic toe, curved instep, flush sole!)
      knee.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.loft(
              const [
                LoftRing(y: -0.435, rx: 0.078, rzFront: 0.172, rzBack: 0.102, zOffset: 0.036, superellipse: 2.25),
                LoftRing(y: -0.408, rx: 0.084, rzFront: 0.178, rzBack: 0.106, zOffset: 0.036, superellipse: 2.2),
                LoftRing(y: -0.372, rx: 0.078, rzFront: 0.156, rzBack: 0.096, zOffset: 0.028, superellipse: 2.15, frontRidge: 0.010),
                LoftRing(y: -0.332, rx: 0.066, rzFront: 0.104, rzBack: 0.078, zOffset: 0.012, superellipse: 2.08),
              ],
              segments: 26,
            ),
            secondaryMat,
          ),
        ),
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
