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
    required this.chargeGatherMotes,
    required this.chargeFullShellNode,
    required this.muzzleChargeNode,
    required this.muzzleOrbNode,
    required this.muzzleRingNode,
    required this.chargeRingMat,
    required this.chargeGatherMat,
    required this.muzzleCoreMat,
    required this.chargeFullShellMat,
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
  final List<Node> chargeGatherMotes;
  final Node chargeFullShellNode;
  final Node muzzleChargeNode;
  final Node muzzleOrbNode;
  final Node muzzleRingNode;
  final PhysicallyBasedMaterial chargeRingMat;
  final PhysicallyBasedMaterial chargeGatherMat;
  final PhysicallyBasedMaterial muzzleCoreMat;
  final PhysicallyBasedMaterial chargeFullShellMat;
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
  int _lastChargeVisualKey = -1;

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
      chargeFullShellNode.visible = false;
      muzzleChargeNode.visible = false;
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

    // 2-Stage Buster Charge VFX:
    // Stage 1 (0% -> 99%): Radial cyan energy streaks sucking STRAIGHT INTO the Buster muzzle (absorbing!)
    // Stage 2 (100% FULL): Clean, tight white-gold plasma core at muzzle + compact golden base ring & armor glow!
    final isCharging = chargeRatio > 0.04;
    final isFullCharge = chargeRatio >= 0.99;
    chargeAuraNode.visible = false;
    muzzleChargeNode.visible = isCharging;
    chargeFullShellNode.visible = false;
    muzzleRingNode.visible = false;

    if (isCharging) {
      if (isFullCharge) {
        final fullPulse = 0.5 + 0.5 * math.sin(time * 16.0);
        // Hide inward absorption streaks once 100% full
        for (final streak in chargeGatherMotes) {
          streak.visible = false;
        }

        // Crisp blazing white-gold plasma core right at the buster tip (no ring halos!)
        final orbScale = 0.96 + fullPulse * 0.16;
        muzzleOrbNode.scale = vm.Vector3.all(orbScale);

        final fullKey = 1000 + (fullPulse * 8).round();
        if (fullKey != _lastChargeVisualKey) {
          _lastChargeVisualKey = fullKey;
          const hotWhite = Color(0xFFFFF59D);
          muzzleCoreMat
            ..baseColorFactor = colorToLinearVec4(hotWhite, alphaOverride: 0.98)
            ..emissiveFactor = colorToHdrVec4(hotWhite, intensity: 2.4 + fullPulse * 0.7);
        }
      } else {
        // Stage 1: Radial light-streaks pulled straight INWARD into the Buster barrel (true absorption!)
        final gatherPulse = 0.5 + 0.5 * math.sin(time * (10.0 + chargeRatio * 10.0));
        muzzleRingNode.visible = false;

        final count = chargeGatherMotes.length;
        final speed = 1.65 + chargeRatio * 1.15;
        const goldenAngle = 2.399963229728653;
        for (var i = 0; i < count; i++) {
          final streak = chargeGatherMotes[i];
          streak.visible = true;
          final phase = (time * speed + i / count) % 1.0; // 0 (outer) -> 1 (sucked into muzzle!)
          // Accelerating straight-line suction (no circular orbiting!)
          final inward = 1.0 - phase * phase;
          final dist = 0.05 + inward * 0.82;

          // Fixed evenly-spaced 3D radial direction per streak (Fibonacci sphere)
          final dy = 1.0 - 2.0 * ((i + 0.5) / count);
          final ringR = math.sqrt((1.0 - dy * dy).clamp(0.0, 1.0));
          final phi = i * goldenAngle;
          final dx = math.cos(phi) * ringR;
          final dz = math.sin(phi) * ringR;

          streak.position = vm.Vector3(dx * dist, dy * dist, dz * dist);

          // Align capsule's +Y axis directly along radial vector toward muzzle
          final axisLen = math.sqrt(dx * dx + dz * dz);
          if (axisLen > 1e-4) {
            final angle = math.atan2(axisLen, dy);
            streak.rotation = vm.Quaternion.axisAngle(
              vm.Vector3(dz / axisLen, 0.0, -dx / axisLen),
              angle,
            );
          } else {
            streak.rotation = dy >= 0
                ? vm.Quaternion.identity()
                : vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi);
          }

          // Fade/grow in smoothly, stretch longer as it accelerates inward, vanish as it enters the muzzle
          final envelope = math.sin(phase * math.pi);
          final thickness = (0.45 + chargeRatio * 0.55) * envelope;
          final stretch = (0.55 + phase * 1.15) * envelope;
          streak.scale = vm.Vector3(
            thickness.clamp(0.05, 1.2),
            stretch.clamp(0.05, 1.8),
            thickness.clamp(0.05, 1.2),
          );
        }

        // Growing cyan energy orb right inside the buster tip as it absorbs energy
        final orbScale = 0.18 + chargeRatio * 0.62 + gatherPulse * 0.05;
        muzzleOrbNode.scale = vm.Vector3.all(orbScale);

        final gatherKey = (chargeRatio * 16).round();
        if (gatherKey != _lastChargeVisualKey) {
          _lastChargeVisualKey = gatherKey;
          const cyan = Color(0xFF00E5FF);
          const iceCyan = Color(0xFFB2FEFF);
          chargeGatherMat
            ..baseColorFactor = colorToLinearVec4(iceCyan, alphaOverride: 0.72 + chargeRatio * 0.22)
            ..emissiveFactor = colorToHdrVec4(cyan, intensity: 1.0 + chargeRatio * 1.0);
          muzzleCoreMat
            ..baseColorFactor = colorToLinearVec4(iceCyan, alphaOverride: 0.80 + chargeRatio * 0.18)
            ..emissiveFactor = colorToHdrVec4(cyan, intensity: 0.85 + chargeRatio * 1.15);
        }
      }
    } else {
      _lastChargeVisualKey = -1;
    }

    // Keep halo rings disabled across all moves & poses
    focusRingA.visible = false;
    focusRingB.visible = false;

    // Armor emissive: red hit flash takes priority; at 100% full charge, pulse warm gold-white armor sheen!
    final double armorKey;
    final vm.Vector4 armorEmissive;
    if (hitFlash > 0.05) {
      final q = (hitFlash * 20).roundToDouble() / 20.0;
      armorKey = q;
      armorEmissive = vm.Vector4(1.4 * q, 0.35 * q, 0.35 * q, 1.0);
    } else if (isFullCharge) {
      final sheen = 0.24 + 0.16 * (0.5 + 0.5 * math.sin(time * 16.0));
      final q = (sheen * 20).roundToDouble() / 20.0;
      armorKey = 10.0 + q;
      armorEmissive = vm.Vector4(1.15 * q, 0.92 * q, 0.35 * q, 1.0);
    } else {
      armorKey = 0.0;
      armorEmissive = vm.Vector4(0, 0, 0, 1);
    }
    if (armorKey != _lastHitFlash) {
      _lastHitFlash = armorKey;
      for (final m in armorMaterials) {
        m.emissiveFactor = armorEmissive;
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
    // 1. HEROIC V-TAPER TORSO, SCULPTED PELVIS, TRAPS & LAYERED PECTORAL ARMOR
    // =========================================================================

    // Anatomical pelvic undersuit core with sculpted hip contour & glutes
    final pelvis = Node(
      name: 'pelvis',
      mesh: Mesh(
        SculptedGeometry.loft(
          [
            LoftRing(y: -0.105, rx: 0.044, rzFront: 0.068, rzBack: 0.068, superellipse: 2.1, frontRidge: 0.012),
            LoftRing(y: -0.048, rx: 0.132 * torsoScaleX, rzFront: 0.094, rzBack: 0.114, superellipse: 2.2, frontRidge: 0.014, backBilateral: 0.018, backCleft: 0.014),
            LoftRing(y: 0.022, rx: 0.156 * torsoScaleX, rzFront: 0.104, rzBack: 0.118, superellipse: 2.35, frontRidge: 0.010, backBilateral: 0.016, backCleft: 0.012, tiltZ: -0.012),
            LoftRing(y: 0.088, rx: 0.138 * torsoScaleX, rzFront: 0.096, rzBack: 0.100, superellipse: 2.25, tiltZ: -0.010),
          ],
          segments: 28,
        ),
        carbonUndersuitMat,
      ),
    )..position = vm.Vector3(0, 0.83, 0);
    bodyPivot.add(pelvis);

    // Sculpted codpiece / front pelvic armor plate
    pelvis.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.armorShell(
            radiusX: 0.145 * torsoScaleX,
            radiusZ: 0.112,
            height: 0.165,
            thickness: 0.016,
            arcBottom: math.pi * 0.24,
            arcMid: math.pi * 0.44,
            arcTop: math.pi * 0.56,
            bulgeMid: 0.014,
            yBowBottom: -0.024,
            yBowTop: -0.014,
            centerRidge: 0.016,
          ),
          secondaryMat,
        ),
      )..position = vm.Vector3(0, -0.008, 0.006),
    );

    // Angled V-belt utility sash + glowing core buckle + side hip armor tassets
    pelvis.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.armorShell(
            radiusX: 0.158 * torsoScaleX,
            radiusZ: 0.116,
            height: 0.052,
            thickness: 0.016,
            arcBottom: math.pi * 1.15,
            arcMid: math.pi * 1.18,
            arcTop: math.pi * 1.15,
            bulgeMid: 0.006,
            yBowBottom: -0.020,
            yBowTop: -0.020,
            centerRidge: 0.010,
          ),
          titaniumJointMat,
        ),
      )..position = vm.Vector3(0, 0.056, 0.004),
    );
    pelvis.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.beveledPlate(
            width: 0.064,
            height: 0.044,
            depth: 0.024,
            topWidthScale: 1.18,
            bevel: 0.008,
            frontCurve: 0.008,
          ),
          glowMat,
        ),
      )..position = vm.Vector3(0, 0.038, 0.118),
    );
    // Angled left/right hip flank armor plates (breaks up the hip-to-thigh silhouette!)
    for (final side in [-1.0, 1.0]) {
      pelvis.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.armorShell(
              radiusX: 0.166 * torsoScaleX,
              radiusZ: 0.122,
              height: 0.125,
              thickness: 0.015,
              arcBottom: math.pi * 0.26,
              arcMid: math.pi * 0.34,
              arcTop: math.pi * 0.32,
              bulgeMid: 0.010,
              yBowBottom: -0.014,
              yBowTop: 0.010,
              centerRidge: 0.008,
            ),
            primaryMat,
          ),
        )
          ..position = vm.Vector3(0, 0.012, 0)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), side * math.pi * 0.50),
      );
    }

    // Articulated upper-body pivot at waist
    final torsoPivot = Node(name: 'torso_pivot')..position = vm.Vector3(0, 0.91, 0);
    bodyPivot.add(torsoPivot);

    // Sculpted athletic V-taper abdomen & obliques (with linea alba & spinal furrow!)
    final waist = Node(
      name: 'waist',
      mesh: Mesh(
        SculptedGeometry.loft(
          [
            LoftRing(y: -0.095, rx: 0.132 * torsoScaleX, rzFront: 0.092, rzBack: 0.096, superellipse: 2.15, frontCleft: 0.008, frontBilateral: 0.010, backCleft: 0.010),
            LoftRing(y: -0.018, rx: 0.124 * torsoScaleX, rzFront: 0.098, rzBack: 0.092, zOffset: 0.004, superellipse: 2.2, frontCleft: 0.010, frontBilateral: 0.014, backCleft: 0.012),
            LoftRing(y: 0.062, rx: 0.146 * torsoScaleX, rzFront: 0.110, rzBack: 0.102, zOffset: 0.006, superellipse: 2.25, frontCleft: 0.010, frontBilateral: 0.015, backCleft: 0.012),
            LoftRing(y: 0.135, rx: 0.178 * torsoScaleX, rzFront: 0.124, rzBack: 0.114, zOffset: 0.004, superellipse: 2.3, frontCleft: 0.008, backCleft: 0.014),
          ],
          segments: 28,
        ),
        carbonUndersuitMat,
      ),
    )..position = vm.Vector3(0, 0.09, 0);
    torsoPivot.add(waist);

    // 3 segmented overlapping sculpted abdominal armor plates (with dark seam gaps!)
    for (var i = 0; i < 3; i++) {
      final yOff = -0.048 + i * 0.048;
      final rScale = 0.95 + i * 0.075;
      waist.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.armorShell(
              radiusX: 0.134 * rScale * torsoScaleX,
              radiusZ: 0.106 * rScale,
              height: 0.038,
              thickness: 0.014,
              arcBottom: math.pi * 0.44,
              arcMid: math.pi * 0.54,
              arcTop: math.pi * 0.56,
              bulgeMid: 0.008,
              yBowBottom: -0.012,
              yBowTop: -0.008,
              centerRidge: 0.006,
            ),
            secondaryMat,
          ),
        )..position = vm.Vector3(0, yOff, 0.006),
      );
    }

    // Anatomical V-tapered upper torso undersuit (broad lats, sternum groove, spinal channel, sculpted traps!)
    final chest = Node(
      name: 'chest',
      mesh: Mesh(
        SculptedGeometry.loft(
          [
            LoftRing(
              y: -0.155,
              rx: 0.158 * torsoScaleX,
              rzFront: 0.112 * chestDepthScale,
              rzBack: 0.106 * chestDepthScale,
              superellipse: 2.25,
              frontCleft: 0.010,
              backCleft: 0.014,
            ),
            LoftRing(
              y: -0.055,
              rx: 0.214 * torsoScaleX,
              rzFront: 0.146 * chestDepthScale,
              rzBack: 0.128 * chestDepthScale,
              zOffset: 0.010,
              superellipse: 2.35,
              frontCleft: 0.016,
              frontBilateral: 0.022,
              backCleft: 0.018,
              backBilateral: 0.020,
            ),
            LoftRing(
              y: 0.055,
              rx: 0.256 * torsoScaleX,
              rzFront: 0.162 * chestDepthScale,
              rzBack: 0.142 * chestDepthScale,
              zOffset: 0.012,
              superellipse: 2.4,
              frontCleft: 0.020,
              frontBilateral: 0.028,
              backCleft: 0.020,
              backBilateral: 0.026,
            ),
            LoftRing(
              y: 0.135,
              rx: 0.232 * torsoScaleX,
              rzFront: 0.122 * chestDepthScale,
              rzBack: 0.128 * chestDepthScale,
              zOffset: 0.002,
              superellipse: 2.2,
              frontCleft: 0.012,
              backCleft: 0.014,
              tiltZ: -0.024,
            ),
            // Sculpted trapezius shoulder-to-neck bridge!
            LoftRing(
              y: 0.205,
              rx: 0.126 * torsoScaleX,
              rzFront: 0.082 * chestDepthScale,
              rzBack: 0.096 * chestDepthScale,
              zOffset: -0.010,
              superellipse: 2.05,
              tiltZ: -0.018,
            ),
          ],
          segments: 32,
        ),
        carbonUndersuitMat,
      ),
    )..position = vm.Vector3(0, 0.31, 0);
    torsoPivot.add(chest);

    // Distinct LEFT & RIGHT sculpted pectoral armor shells framing a central sternum channel!
    for (final side in [-1.0, 1.0]) {
      chest.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.armorShell(
              radiusX: 0.264 * torsoScaleX,
              radiusZ: 0.184 * chestDepthScale,
              height: 0.215,
              thickness: 0.022,
              arcBottom: math.pi * 0.28,
              arcMid: math.pi * 0.36,
              arcTop: math.pi * 0.32,
              bulgeMid: 0.022,
              bottomScale: 0.88,
              topScale: 0.94,
              yBowBottom: -0.018,
              yBowTop: 0.014,
              centerRidge: 0.016,
              arcSegments: 14,
              heightSegments: 6,
            ),
            primaryMat,
          ),
        )
          ..position = vm.Vector3(0, 0.032, 0.010)
          ..rotation = vm.Quaternion.euler(side * 0.44, -0.05, -side * 0.06),
      );

      // Angled clavicle / shoulder-yoke armor strap sweeping up over the trapezius
      chest.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.086 * torsoScaleX,
              height: 0.042,
              depth: 0.185 * chestDepthScale,
              topWidthScale: 0.78,
              bevel: 0.010,
              frontCurve: 0.008,
            ),
            secondaryMat,
          ),
        )
          ..position = vm.Vector3(side * 0.145 * torsoScaleX, 0.155, -0.004)
          ..rotation = vm.Quaternion.euler(side * 0.18, 0.12, -side * 0.28),
      );

      // Sculpted lower-ribcage / lat flank armor shell (adds layered cyber-suit depth!)
      chest.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.armorShell(
              radiusX: 0.215 * torsoScaleX,
              radiusZ: 0.148 * chestDepthScale,
              height: 0.125,
              thickness: 0.016,
              arcBottom: math.pi * 0.28,
              arcMid: math.pi * 0.34,
              arcTop: math.pi * 0.30,
              bulgeMid: 0.012,
              yBowBottom: -0.012,
              yBowTop: 0.010,
              centerRidge: 0.008,
            ),
            secondaryMat,
          ),
        )
          ..position = vm.Vector3(0, -0.095, 0.004)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), side * 1.18),
      );

      // Rear sculpted dorsal scapular wing armor plate (looks realistic from every orbit angle!)
      chest.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.armorShell(
              radiusX: 0.252 * torsoScaleX,
              radiusZ: 0.156 * chestDepthScale,
              height: 0.235,
              thickness: 0.020,
              arcBottom: math.pi * 0.22,
              arcMid: math.pi * 0.32,
              arcTop: math.pi * 0.28,
              bulgeMid: 0.018,
              bottomScale: 0.85,
              topScale: 0.94,
              yBowBottom: -0.016,
              yBowTop: 0.018,
              centerRidge: 0.014,
            ),
            primaryMat,
          ),
        )
          ..position = vm.Vector3(0, 0.038, -0.006)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), math.pi - side * 0.42),
      );
    }

    // Armored mechanical rear spine vertebrae ridge down the dorsal channel
    for (var i = 0; i < 4; i++) {
      chest.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.044,
              height: 0.036,
              depth: 0.030,
              topWidthScale: 0.82,
              bevel: 0.006,
            ),
            titaniumJointMat,
          ),
        )..position = vm.Vector3(0, -0.10 + i * 0.068, -0.135 * chestDepthScale - i * 0.004),
      );
    }

    // Swept tactical collar gorget framing the neck cleanly
    chest.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.armorShell(
            radiusX: 0.118 * torsoScaleX,
            radiusZ: 0.106,
            height: 0.068,
            thickness: 0.018,
            arcBottom: math.pi * 1.38,
            arcMid: math.pi * 1.32,
            arcTop: math.pi * 1.20,
            bulgeMid: 0.008,
            topScale: 0.92,
            yBowBottom: -0.016,
            yBowTop: 0.014,
            centerRidge: 0.006,
          ),
          secondaryMat,
        ),
      )
        ..position = vm.Vector3(0, 0.185, -0.008)
        ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), math.pi),
    );

    // Central sternum housing & chassis-specific energy reactor core
    chest.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.beveledPlate(
            width: 0.115 * torsoScaleX,
            height: 0.175,
            depth: 0.045,
            topWidthScale: 1.28,
            bevel: 0.012,
            frontCurve: 0.014,
          ),
          secondaryMat,
        ),
      )..position = vm.Vector3(0, 0.018, 0.158 * chestDepthScale),
    );

    if (profile.chassis == ChassisStyle.aegis) {
      chest.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.armorShell(
              radiusX: 0.272 * torsoScaleX,
              radiusZ: 0.194 * chestDepthScale,
              height: 0.092,
              thickness: 0.024,
              arcBottom: math.pi * 0.72,
              arcMid: math.pi * 0.80,
              arcTop: math.pi * 0.76,
              bulgeMid: 0.016,
              yBowBottom: -0.024,
              yBowTop: -0.012,
              centerRidge: 0.018,
            ),
            secondaryMat,
          ),
        )..position = vm.Vector3(0, 0.105, 0.016),
      );
      chest.add(
        Node(
          mesh: Mesh(
            TorusGeometry(radius: 0.072, tubeRadius: 0.016, radialSegments: 24, tubularSegments: 10),
            titaniumJointMat,
          ),
        )
          ..position = vm.Vector3(0, 0.028, 0.188 * chestDepthScale)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi / 2),
      );
      chest.add(
        Node(
          mesh: Mesh(SphereGeometry(radius: 0.056, segments: 20, rings: 14), glowMat),
        )
          ..position = vm.Vector3(0, 0.028, 0.184 * chestDepthScale)
          ..scale = vm.Vector3(1.0, 1.0, 0.42),
      );
    } else if (profile.chassis == ChassisStyle.techCore) {
      chest.add(
        Node(
          mesh: Mesh(
            TorusGeometry(radius: 0.078, tubeRadius: 0.018, radialSegments: 26, tubularSegments: 12),
            titaniumJointMat,
          ),
        )
          ..position = vm.Vector3(0, 0.030, 0.184 * chestDepthScale)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi / 2),
      );
      chest.add(
        Node(
          mesh: Mesh(
            TorusGeometry(radius: 0.054, tubeRadius: 0.008, radialSegments: 22, tubularSegments: 8),
            secondaryMat,
          ),
        )
          ..position = vm.Vector3(0, 0.030, 0.194 * chestDepthScale)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi / 2),
      );
      chest.add(
        Node(
          mesh: Mesh(SphereGeometry(radius: 0.048, segments: 20, rings: 14), glowMat),
        )..position = vm.Vector3(0, 0.030, 0.184 * chestDepthScale),
      );
    } else {
      chest.add(
        Node(
          mesh: Mesh(
            TorusGeometry(radius: 0.064, tubeRadius: 0.014, radialSegments: 24, tubularSegments: 10),
            titaniumJointMat,
          ),
        )
          ..position = vm.Vector3(0, 0.032, 0.184 * chestDepthScale)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi / 2),
      );
      chest.add(
        Node(
          mesh: Mesh(SphereGeometry(radius: 0.050, segments: 20, rings: 14), glowMat),
        )
          ..position = vm.Vector3(0, 0.032, 0.180 * chestDepthScale)
          ..scale = vm.Vector3(1.0, 1.0, 0.40),
      );
    }

    // =========================================================================
    // 2. ANATOMICAL NECK, SCULPTED FACE (NOSE/BROW/JAW/EYES) & LAYERED HELMET
    // =========================================================================
    final headNode = Node(name: 'head')..position = vm.Vector3(0, 0.635, 0.008);
    torsoPivot.add(headNode);

    // Sculpted anatomical neck with sternocleidomastoid tendons & throat hollow
    headNode.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: -0.165, rx: 0.078, rzFront: 0.072, rzBack: 0.078, zOffset: -0.012, frontCleft: 0.008, frontBilateral: 0.010, backCleft: 0.008),
              LoftRing(y: -0.105, rx: 0.060, rzFront: 0.058, rzBack: 0.064, zOffset: -0.005, frontCleft: 0.005, frontBilateral: 0.006, backCleft: 0.006),
              LoftRing(y: -0.042, rx: 0.058, rzFront: 0.060, rzBack: 0.064, zOffset: 0.0),
            ],
            segments: 24,
          ),
          carbonUndersuitMat,
        ),
      ),
    );

    // Helper for orbital eye-socket recesses around ±26° from +Z
    double eyeSocketContour(double theta) {
      final a = theta > math.pi ? theta - math.pi * 2.0 : theta;
      final dL = (a - 0.42).abs();
      final dR = (a + 0.42).abs();
      final socket = math.exp(-dL * dL * 22.0) + math.exp(-dR * dR * 22.0);
      final noseBridge = math.exp(-a * a * 42.0);
      return 1.0 - 0.11 * socket + 0.08 * noseBridge;
    }

    // High-res sculpted anatomical face: defined chin, angular jaw, nose, cheekbones, eye sockets & brow!
    headNode.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            [
              const LoftRing(y: -0.104, rx: 0.025, rzFront: 0.056, rzBack: 0.036, zOffset: 0.036, superellipse: 1.9, frontRidge: 0.008),
              const LoftRing(y: -0.078, rx: 0.064, rzFront: 0.092, rzBack: 0.068, zOffset: 0.024, superellipse: 2.25, frontRidge: 0.010),
              // Mouth / lip shelf
              const LoftRing(y: -0.050, rx: 0.082, rzFront: 0.104, rzBack: 0.084, zOffset: 0.016, superellipse: 2.2, frontRidge: 0.012),
              // Sculpted nose tip & cheekbones
              const LoftRing(y: -0.018, rx: 0.098, rzFront: 0.110, rzBack: 0.098, zOffset: 0.010, superellipse: 2.1, frontRidge: 0.022, frontBilateral: 0.012),
              // Recessed eye-socket band with protruding nasal bridge!
              LoftRing(
                y: 0.014,
                rx: 0.104,
                rzFront: 0.114,
                rzBack: 0.110,
                zOffset: 0.004,
                superellipse: 2.05,
                contourFn: eyeSocketContour,
              ),
              // Strong overhanging brow ridge
              const LoftRing(y: 0.048, rx: 0.108, rzFront: 0.120, rzBack: 0.116, zOffset: 0.002, superellipse: 2.15, frontRidge: 0.012, frontBilateral: 0.010),
              const LoftRing(y: 0.096, rx: 0.095, rzFront: 0.100, rzBack: 0.108, zOffset: -0.008, superellipse: 2.05),
              const LoftRing(y: 0.126, rx: 0.054, rzFront: 0.060, rzBack: 0.066, zOffset: -0.010, superellipse: 2.0),
            ],
            segments: 34,
          ),
          faceSkinMat,
        ),
      ),
    );

    // Subtle sculpted brow-line & lower-lip shadow crease for realistic facial expression
    final browMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF282026))
      ..metallicFactor = 0.05
      ..roughnessFactor = 0.72;
    headNode.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.beveledPlate(
            width: 0.032,
            height: 0.0055,
            depth: 0.008,
            bevel: 0.002,
          ),
          browMat,
        ),
      )..position = vm.Vector3(0, -0.052, 0.122),
    );

    // Sculpted aerodynamic helmet cranium shell with crown ridge & rear occipital taper
    headNode.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: -0.054, rx: 0.114, rzFront: 0.044, rzBack: 0.130, zOffset: -0.038, superellipse: 2.25, backRidge: 0.014, tiltZ: 0.016),
              LoftRing(y: 0.015, rx: 0.130, rzFront: 0.088, rzBack: 0.152, zOffset: -0.026, superellipse: 2.3, backRidge: 0.018),
              LoftRing(y: 0.066, rx: 0.134, rzFront: 0.132, rzBack: 0.156, zOffset: -0.010, superellipse: 2.3, frontRidge: 0.020, backRidge: 0.018, tiltZ: -0.014),
              LoftRing(y: 0.114, rx: 0.122, rzFront: 0.120, rzBack: 0.146, zOffset: -0.014, superellipse: 2.2, frontRidge: 0.016, backRidge: 0.016),
              LoftRing(y: 0.150, rx: 0.086, rzFront: 0.090, rzBack: 0.116, zOffset: -0.018, superellipse: 2.1, frontRidge: 0.010),
              LoftRing(y: 0.174, rx: 0.040, rzFront: 0.048, rzBack: 0.068, zOffset: -0.022, superellipse: 2.0),
            ],
            segments: 32,
          ),
          primaryMat,
        ),
      ),
    );

    // Layered double-curved brow cowl visor peak + forehead center plate
    headNode.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.armorShell(
            radiusX: 0.138,
            radiusZ: 0.142,
            height: 0.052,
            thickness: 0.016,
            arcBottom: math.pi * 0.78,
            arcMid: math.pi * 0.80,
            arcTop: math.pi * 0.72,
            bulgeMid: 0.010,
            yBowBottom: -0.024,
            yBowTop: -0.012,
            centerRidge: 0.018,
          ),
          primaryMat,
        ),
      )..position = vm.Vector3(0, 0.062, 0.006),
    );
    headNode.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.beveledPlate(
            width: 0.046,
            height: 0.062,
            depth: 0.024,
            topWidthScale: 0.72,
            bevel: 0.007,
            frontCurve: 0.008,
          ),
          secondaryMat,
        ),
      )
        ..position = vm.Vector3(0, 0.088, 0.134)
        ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), -0.32),
    );
    // Layered rear occipital armor plate
    headNode.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.armorShell(
            radiusX: 0.136,
            radiusZ: 0.156,
            height: 0.096,
            thickness: 0.016,
            arcBottom: math.pi * 0.56,
            arcMid: math.pi * 0.68,
            arcTop: math.pi * 0.62,
            bulgeMid: 0.012,
            yBowBottom: -0.014,
            yBowTop: 0.010,
            centerRidge: 0.014,
          ),
          secondaryMat,
        ),
      )
        ..position = vm.Vector3(0, -0.018, -0.018)
        ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), math.pi),
    );

    // Sculpted angular jaw/cheek-guard plates + armored ear comms housings
    for (final side in [-1.0, 1.0]) {
      headNode.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.armorShell(
              radiusX: 0.120,
              radiusZ: 0.128,
              height: 0.086,
              thickness: 0.016,
              arcBottom: math.pi * 0.22,
              arcMid: math.pi * 0.30,
              arcTop: math.pi * 0.34,
              bulgeMid: 0.008,
              yBowBottom: -0.016,
              yBowTop: 0.010,
              centerRidge: 0.008,
            ),
            primaryMat,
          ),
        )
          ..position = vm.Vector3(0, -0.040, 0.006)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), side * 0.94),
      );

      // Machined faceted ear-comms pods
      final earPod = Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: -0.022, rx: 0.058, rz: 0.064, superellipse: 2.8),
              LoftRing(y: 0.006, rx: 0.054, rz: 0.058, superellipse: 2.8),
              LoftRing(y: 0.024, rx: 0.040, rz: 0.044, superellipse: 2.4),
            ],
            segments: 20,
          ),
          secondaryMat,
        ),
      )
        ..position = vm.Vector3(side * 0.132, 0.012, -0.012)
        ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), -side * math.pi / 2);
      headNode.add(earPod);

      earPod.add(
        Node(
          mesh: Mesh(
            TorusGeometry(radius: 0.033, tubeRadius: 0.006, radialSegments: 20, tubularSegments: 8),
            titaniumJointMat,
          ),
        )..position = vm.Vector3(0, 0.022, 0),
      );
      earPod.add(
        Node(
          mesh: Mesh(SphereGeometry(radius: 0.022, segments: 14, rings: 10), glowMat),
        )
          ..position = vm.Vector3(0, 0.022, 0)
          ..scale = vm.Vector3(1.0, 0.32, 1.0),
      );
    }

    // Compound-curved smoked-glass tactical visor OR realistic multi-layered hero eyes
    if (profile.helmet == HelmetStyle.cyberVisor ||
        profile.helmet == HelmetStyle.samuraiCrest) {
      headNode.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.armorShell(
              radiusX: 0.126,
              radiusZ: 0.136,
              height: 0.058,
              thickness: 0.012,
              arcBottom: math.pi * 0.66,
              arcMid: math.pi * 0.74,
              arcTop: math.pi * 0.72,
              bulgeMid: 0.010,
              yBowBottom: -0.012,
              yBowTop: -0.008,
              centerRidge: 0.012,
            ),
            smokedGlassMat,
          ),
        )..position = vm.Vector3(0, 0.014, 0.006),
      );
      headNode.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.curvedBand(
              radiusX: 0.128,
              radiusZ: 0.140,
              height: 0.016,
              thickness: 0.006,
              arcRadians: math.pi * 0.60,
              yCurveBow: -0.009,
              segments: 22,
            ),
            glowMat,
          ),
        )..position = vm.Vector3(0, 0.014, 0.008),
      );
    } else {
      final scleraMat = PhysicallyBasedMaterial()
        ..baseColorFactor = colorToLinearVec4(const Color(0xFFF4F8FF))
        ..metallicFactor = 0.0
        ..roughnessFactor = 0.14;
      final pupilMat = PhysicallyBasedMaterial()
        ..baseColorFactor = colorToLinearVec4(const Color(0xFF060B14))
        ..metallicFactor = 0.1
        ..roughnessFactor = 0.08;

      for (final side in [-1.0, 1.0]) {
        final eyeGroup = Node()
          ..position = vm.Vector3(side * 0.043, 0.013, 0.106)
          ..rotation = vm.Quaternion.euler(side * 0.28, 0.0, -side * 0.08);
        headNode.add(eyeGroup);

        // Determined dark upper brow / lash arch
        eyeGroup.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.beveledPlate(
                width: 0.046,
                height: 0.008,
                depth: 0.012,
                bevel: 0.002,
                frontCurve: 0.005,
              ),
              browMat,
            ),
          )
            ..position = vm.Vector3(0, 0.016, 0.006)
            ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), -side * 0.12),
        );
        // Almond sclera recessed into the orbital socket
        eyeGroup.add(
          Node(mesh: Mesh(SphereGeometry(radius: 0.019, segments: 14, rings: 10), scleraMat))
            ..scale = vm.Vector3(1.18, 0.66, 0.42),
        );
        // Glowing cyber iris
        eyeGroup.add(
          Node(mesh: Mesh(SphereGeometry(radius: 0.012, segments: 14, rings: 10), glowMat))
            ..position = vm.Vector3(0, 0.0, 0.005)
            ..scale = vm.Vector3(0.95, 0.92, 0.35),
        );
        // Deep pupil core
        eyeGroup.add(
          Node(mesh: Mesh(SphereGeometry(radius: 0.006, segments: 10, rings: 8), pupilMat))
            ..position = vm.Vector3(0, 0.0, 0.008)
            ..scale = vm.Vector3(0.9, 0.9, 0.3),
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
    // 3. LAYERED DELTOID PAULDRONS, MUSCULAR ARMS, ARTICULATED HANDS & WEAPONS
    // =========================================================================
    final shoulderX = 0.285 * torsoScaleX;
    final pauldronScale = profile.chassis == ChassisStyle.aegis ? 1.22 : 1.0;

    Node buildPauldron(double side) {
      final pNode = Node(name: side < 0 ? 'left_pauldron' : 'right_pauldron');
      // Dark mechanical shoulder ball-socket visible beneath the layered armor
      pNode.add(
        Node(
          mesh: Mesh(SphereGeometry(radius: 0.068 * pauldronScale, segments: 18, rings: 12), titaniumJointMat),
        ),
      );
      // Primary compound-curved deltoid armor shell sweeping over the outer shoulder
      pNode.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.armorShell(
              radiusX: 0.112 * pauldronScale,
              radiusZ: 0.116 * pauldronScale,
              height: 0.175 * pauldronScale,
              thickness: 0.018 * pauldronScale,
              arcBottom: math.pi * 0.72,
              arcMid: math.pi * 0.88,
              arcTop: math.pi * 0.62,
              bulgeMid: 0.022 * pauldronScale,
              bottomScale: 0.94,
              topScale: 0.68,
              yBowBottom: -0.022 * pauldronScale,
              yBowTop: 0.018 * pauldronScale,
              centerRidge: 0.016 * pauldronScale,
              arcSegments: 16,
              heightSegments: 6,
            ),
            primaryMat,
          ),
        )
          ..position = vm.Vector3(-side * 0.012 * pauldronScale, 0.012 * pauldronScale, 0)
          ..rotation = vm.Quaternion.euler(side * math.pi * 0.5, 0.0, -side * 0.28),
      );
      // Layered secondary shoulder crest plate + lower deltoid trim flap
      pNode.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.armorShell(
              radiusX: 0.122 * pauldronScale,
              radiusZ: 0.124 * pauldronScale,
              height: 0.072 * pauldronScale,
              thickness: 0.014 * pauldronScale,
              arcBottom: math.pi * 0.60,
              arcMid: math.pi * 0.66,
              arcTop: math.pi * 0.44,
              bulgeMid: 0.012 * pauldronScale,
              topScale: 0.78,
              yBowBottom: -0.012 * pauldronScale,
              yBowTop: 0.010 * pauldronScale,
              centerRidge: 0.012 * pauldronScale,
            ),
            secondaryMat,
          ),
        )
          ..position = vm.Vector3(-side * 0.014 * pauldronScale, 0.052 * pauldronScale, 0)
          ..rotation = vm.Quaternion.euler(side * math.pi * 0.5, 0.0, -side * 0.36),
      );
      return pNode;
    }

    void attachSculptedUpperArm(Node armPivot, double side) {
      armPivot.add(buildPauldron(side));
      // Sculpted anatomical bicep/tricep (deeper front-to-back than side-to-side, NOT a pipe!)
      armPivot.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.loft(
              [
                const LoftRing(y: -0.275, rx: 0.044, rzFront: 0.052, rzBack: 0.050, superellipse: 2.15),
                const LoftRing(y: -0.205, rx: 0.054, rzFront: 0.072, rzBack: 0.066, zOffset: 0.005, superellipse: 2.1, frontRidge: 0.010, backRidge: 0.008),
                const LoftRing(y: -0.115, rx: 0.060, rzFront: 0.076, rzBack: 0.072, zOffset: 0.004, superellipse: 2.15, frontRidge: 0.012, backRidge: 0.010),
                const LoftRing(y: -0.025, rx: 0.056, rzFront: 0.064, rzBack: 0.062, superellipse: 2.1),
              ],
              segments: 24,
            ),
            carbonUndersuitMat,
          ),
        ),
      );
      // Sleek outer bicep armor shell plate hugging the lateral deltoid/tricep
      armPivot.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.armorShell(
              radiusX: 0.066,
              radiusZ: 0.074,
              height: 0.145,
              thickness: 0.012,
              arcBottom: math.pi * 0.44,
              arcMid: math.pi * 0.58,
              arcTop: math.pi * 0.52,
              bulgeMid: 0.009,
              yBowBottom: -0.012,
              yBowTop: 0.010,
              centerRidge: 0.008,
            ),
            secondaryMat,
          ),
        )
          ..position = vm.Vector3(0, -0.155, 0)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), side * math.pi * 0.5),
      );
      // Mechanical titanium elbow joint + sculpted rear olecranon elbow armor spur
      armPivot.add(
        Node(mesh: Mesh(SphereGeometry(radius: 0.048, segments: 16, rings: 12), titaniumJointMat))
          ..position = vm.Vector3(0, -0.275, 0),
      );
      armPivot.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.056,
              height: 0.068,
              depth: 0.036,
              topWidthScale: 0.78,
              bevel: 0.008,
              frontCurve: 0.006,
            ),
            secondaryMat,
          ),
        )
          ..position = vm.Vector3(0, -0.272, -0.046)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), 0.22),
      );
    }

    // ---- LEFT ARM ----
    final leftArmPivot = Node(name: 'left_arm')..position = vm.Vector3(-shoulderX, 0.405, 0);
    torsoPivot.add(leftArmPivot);
    attachSculptedUpperArm(leftArmPivot, -1.0);

    final leftElbowPivot = Node(name: 'left_elbow')..position = vm.Vector3(0, -0.275, 0);
    leftArmPivot.add(leftElbowPivot);

    // Muscular tapered forearm undersuit (broad brachioradialis near elbow -> sleek narrow wrist!)
    leftElbowPivot.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: -0.268, rx: 0.040, rzFront: 0.048, rzBack: 0.048, superellipse: 2.2),
              LoftRing(y: -0.185, rx: 0.052, rzFront: 0.062, rzBack: 0.064, superellipse: 2.15, backRidge: 0.008),
              LoftRing(y: -0.078, rx: 0.062, rzFront: 0.072, rzBack: 0.076, superellipse: 2.15, frontRidge: 0.008, backRidge: 0.012),
              LoftRing(y: -0.010, rx: 0.050, rzFront: 0.056, rzBack: 0.058, superellipse: 2.1),
            ],
            segments: 24,
          ),
          carbonUndersuitMat,
        ),
      ),
    );
    // Sculpted layered outer forearm vambrace armor shell (curved, flared near elbow, tapered at wrist!)
    leftElbowPivot.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.armorShell(
            radiusX: 0.074,
            radiusZ: 0.084,
            height: 0.235,
            thickness: 0.015,
            arcBottom: math.pi * 0.72,
            arcMid: math.pi * 0.96,
            arcTop: math.pi * 0.88,
            bulgeMid: 0.014,
            bottomScale: 0.78,
            topScale: 0.96,
            yBowBottom: -0.016,
            yBowTop: 0.020,
            centerRidge: 0.016,
            arcSegments: 16,
            heightSegments: 6,
          ),
          primaryMat,
        ),
      )
        ..position = vm.Vector3(0, -0.140, 0)
        ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), -math.pi * 0.62),
    );
    // Sleek glowing forearm tech strip along the dorsal crest
    leftElbowPivot.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.beveledPlate(
            width: 0.014,
            height: 0.115,
            depth: 0.014,
            bevel: 0.003,
          ),
          glowMat,
        ),
      )..position = vm.Vector3(-0.072, -0.145, -0.025),
    );

    if (profile.weapon == WeaponStyle.twinGauntlets) {
      leftElbowPivot.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.loft(
              const [
                LoftRing(y: -0.388, rx: 0.064, rzFront: 0.082, rzBack: 0.072, superellipse: 2.8, frontRidge: 0.010),
                LoftRing(y: -0.320, rx: 0.078, rzFront: 0.094, rzBack: 0.084, superellipse: 3.0, frontRidge: 0.016),
                LoftRing(y: -0.248, rx: 0.060, rzFront: 0.068, rzBack: 0.066, superellipse: 2.4),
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
            SculptedGeometry.beveledPlate(
              width: 0.084,
              height: 0.032,
              depth: 0.026,
              bevel: 0.006,
            ),
            glowMat,
          ),
        )..position = vm.Vector3(-0.045, -0.340, 0.048),
      );
    } else {
      // Detailed realistic armored hand with sculpted palm, knuckle bridge, 4 fingers & thumb!
      final leftHand = Node(name: 'left_hand')..position = vm.Vector3(0, -0.285, 0.004);
      leftElbowPivot.add(leftHand);
      // Sculpted metacarpal palm
      leftHand.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.042,
              height: 0.074,
              depth: 0.076,
              topWidthScale: 0.86,
              bevel: 0.009,
              frontCurve: 0.006,
            ),
            carbonUndersuitMat,
          ),
        )..position = vm.Vector3(0, -0.026, 0.004),
      );
      // Dorsal armored hand backplate & knuckle ridge
      leftHand.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.020,
              height: 0.066,
              depth: 0.072,
              bevel: 0.005,
            ),
            secondaryMat,
          ),
        )..position = vm.Vector3(-0.018, -0.024, 0.004),
      );
      // 4 distinct curled anatomical fingers (index -> pinky with natural length taper!)
      const fingerLengths = [0.056, 0.062, 0.056, 0.044];
      const fingerZ = [0.028, 0.010, -0.008, -0.025];
      for (var fi = 0; fi < 4; fi++) {
        final fLen = fingerLengths[fi];
        final fBase = Node()
          ..position = vm.Vector3(-0.006, -0.060, fingerZ[fi])
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), 0.34);
        leftHand.add(fBase);
        fBase.add(
          Node(
            mesh: Mesh(
              CapsuleGeometry(radius: 0.0085, height: fLen * 0.45, radialSegments: 10),
              secondaryMat,
            ),
          )..position = vm.Vector3(0, -fLen * 0.25, 0),
        );
        // Curled lower phalanx
        fBase.add(
          Node(
            mesh: Mesh(
              CapsuleGeometry(radius: 0.0075, height: fLen * 0.42, radialSegments: 10),
              titaniumJointMat,
            ),
          )
            ..position = vm.Vector3(0.014, -fLen * 0.62, 0)
            ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), 0.72),
        );
      }
      // Articulated angled opposable thumb
      final thumb = Node()
        ..position = vm.Vector3(0.016, -0.024, 0.038)
        ..rotation = vm.Quaternion.euler(0.25, -0.35, -0.25);
      leftHand.add(thumb);
      thumb.add(
        Node(
          mesh: Mesh(
            CapsuleGeometry(radius: 0.010, height: 0.034, radialSegments: 10),
            secondaryMat,
          ),
        )..position = vm.Vector3(0, -0.022, 0.006),
      );
    }

    // ---- RIGHT ARM (Primary Weapon Arm!) ----
    final rightArmPivot = Node(name: 'right_arm')..position = vm.Vector3(shoulderX, 0.405, 0);
    torsoPivot.add(rightArmPivot);
    attachSculptedUpperArm(rightArmPivot, 1.0);

    final rightElbowPivot = Node(name: 'right_elbow')..position = vm.Vector3(0, -0.275, 0);
    rightArmPivot.add(rightElbowPivot);

    final weaponNode = Node(name: 'weapon_rig')..position = vm.Vector3(0, -0.020, 0);
    rightElbowPivot.add(weaponNode);

    switch (profile.weapon) {
      case WeaponStyle.plasmaBuster:
        // Sleek faceted multi-piece sci-fi arm cannon (NO bowling-pin cylinder!)
        weaponNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.loft(
                const [
                  LoftRing(y: -0.358, rx: 0.062, rzFront: 0.068, rzBack: 0.068, superellipse: 3.4, hardEdge: true),
                  LoftRing(y: -0.320, rx: 0.074, rzFront: 0.084, rzBack: 0.082, superellipse: 3.4),
                  LoftRing(y: -0.185, rx: 0.088, rzFront: 0.102, rzBack: 0.098, superellipse: 3.2),
                  LoftRing(y: -0.065, rx: 0.082, rzFront: 0.094, rzBack: 0.090, superellipse: 3.0),
                  LoftRing(y: 0.0, rx: 0.056, rzFront: 0.064, rzBack: 0.064, superellipse: 2.4),
                ],
                segments: 24,
              ),
              carbonUndersuitMat,
            ),
          ),
        );
        // Sculpted upper & lower compound-curved armored cannon shrouds with cooling channel gap!
        for (final shroudAngle in [0.0, math.pi]) {
          weaponNode.add(
            Node(
              mesh: Mesh(
                SculptedGeometry.armorShell(
                  radiusX: 0.096,
                  radiusZ: 0.112,
                  height: 0.275,
                  thickness: 0.016,
                  arcBottom: math.pi * 0.56,
                  arcMid: math.pi * 0.72,
                  arcTop: math.pi * 0.64,
                  bulgeMid: 0.016,
                  bottomScale: 0.80,
                  topScale: 0.86,
                  yBowBottom: -0.018,
                  yBowTop: 0.014,
                  centerRidge: 0.018,
                  arcSegments: 14,
                  heightSegments: 6,
                ),
                primaryMat,
              ),
            )
              ..position = vm.Vector3(0, -0.185, 0)
              ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), shroudAngle),
          );
        }
        // Glowing lateral plasma capacitor vents visible between the upper/lower shrouds
        for (final side in [-1.0, 1.0]) {
          weaponNode.add(
            Node(
              mesh: Mesh(
                SculptedGeometry.beveledPlate(
                  width: 0.016,
                  height: 0.145,
                  depth: 0.022,
                  bevel: 0.003,
                ),
                glowMat,
              ),
            )..position = vm.Vector3(side * 0.088, -0.185, 0),
          );
        }
        // Machined faceted muzzle collar + recessed glowing emitter core
        weaponNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.loft(
                const [
                  LoftRing(y: -0.382, rx: 0.064, rzFront: 0.070, rzBack: 0.070, superellipse: 3.6, hardEdge: true),
                  LoftRing(y: -0.345, rx: 0.072, rzFront: 0.078, rzBack: 0.078, superellipse: 3.6),
                ],
                segments: 16,
              ),
              titaniumJointMat,
            ),
          ),
        );
        weaponNode.add(
          Node(mesh: Mesh(SphereGeometry(radius: 0.048, segments: 18, rings: 12), glowMat))
            ..position = vm.Vector3(0, -0.368, 0),
        );
      case WeaponStyle.beamBlade:
        weaponNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.loft(
                const [
                  LoftRing(y: -0.25, rx: 0.056, rzFront: 0.070, rzBack: 0.068, superellipse: 2.8),
                  LoftRing(y: -0.12, rx: 0.072, rzFront: 0.086, rzBack: 0.082, superellipse: 2.8, frontRidge: 0.014),
                  LoftRing(y: 0.0, rx: 0.054, rzFront: 0.062, rzBack: 0.062, superellipse: 2.2),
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
              SculptedGeometry.armorShell(
                radiusX: 0.076,
                radiusZ: 0.090,
                height: 0.21,
                thickness: 0.014,
                arcBottom: math.pi * 0.65,
                arcMid: math.pi * 0.80,
                arcTop: math.pi * 0.72,
                bulgeMid: 0.012,
                centerRidge: 0.014,
              ),
              primaryMat,
            ),
          )
            ..position = vm.Vector3(0, -0.13, 0)
            ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), math.pi * 0.5),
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
                  LoftRing(y: -0.365, rx: 0.064, rzFront: 0.082, rzBack: 0.072, superellipse: 2.8),
                  LoftRing(y: -0.295, rx: 0.078, rzFront: 0.094, rzBack: 0.084, superellipse: 3.0, frontRidge: 0.016),
                  LoftRing(y: -0.140, rx: 0.072, rzFront: 0.084, rzBack: 0.082, superellipse: 2.6),
                  LoftRing(y: 0.0, rx: 0.054, rzFront: 0.062, rzBack: 0.062, superellipse: 2.2),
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
              SculptedGeometry.beveledPlate(
                width: 0.084,
                height: 0.032,
                depth: 0.026,
                bevel: 0.006,
              ),
              glowMat,
            ),
          )..position = vm.Vector3(0.045, -0.320, 0.048),
        );
      case WeaponStyle.railCannon:
        weaponNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.loft(
                const [
                  LoftRing(y: -0.24, rx: 0.066, rzFront: 0.082, rzBack: 0.078, superellipse: 3.0),
                  LoftRing(y: -0.11, rx: 0.078, rzFront: 0.094, rzBack: 0.088, superellipse: 3.0),
                  LoftRing(y: 0.0, rx: 0.056, rzFront: 0.064, rzBack: 0.064, superellipse: 2.3),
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
                SculptedGeometry.beveledPlate(
                  width: 0.135,
                  height: 0.020,
                  depth: 0.052,
                  bevel: 0.004,
                ),
                titaniumJointMat,
              ),
            )..position = vm.Vector3(0, -0.24 - i * 0.11, 0.02),
          );
        }
        weaponNode.add(
          Node(
            mesh: Mesh(
              CylinderGeometry(bottomRadius: 0.015, topRadius: 0.015, height: 0.42, radialSegments: 14),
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
    // 5. ATHLETIC MUSCULAR LEGS, LAYERED SHIN GREAVES & MULTI-PIECE COMBAT BOOTS
    // =========================================================================
    ({Node hip, Node knee}) buildLeg(String name, double side) {
      final hip = Node(name: name)..position = vm.Vector3(side * 0.118, 0.80, 0);

      // Sculpted anatomical thigh (muscular quad sweep -> narrow knee taper, NOT a vertical pipe!)
      hip.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.loft(
              [
                const LoftRing(y: -0.362, rx: 0.052, rzFront: 0.058, rzBack: 0.056, superellipse: 2.15),
                LoftRing(y: -0.255, rx: 0.072, rzFront: 0.088, rzBack: 0.078, xOffset: side * 0.006, zOffset: 0.008, superellipse: 2.1, frontRidge: 0.012),
                LoftRing(y: -0.125, rx: 0.088, rzFront: 0.104, rzBack: 0.094, xOffset: side * 0.010, zOffset: 0.006, superellipse: 2.15, frontRidge: 0.014, backBilateral: 0.010),
                LoftRing(y: 0.0, rx: 0.082, rzFront: 0.088, rzBack: 0.086, xOffset: side * 0.004, superellipse: 2.1),
              ],
              segments: 26,
            ),
            carbonUndersuitMat,
          ),
        ),
      );

      // Compound-curved outer/anterior thigh armor shell hugging the quadriceps with dark seam contrast
      hip.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.armorShell(
              radiusX: 0.094,
              radiusZ: 0.106,
              height: 0.245,
              thickness: 0.015,
              arcBottom: math.pi * 0.56,
              arcMid: math.pi * 0.78,
              arcTop: math.pi * 0.72,
              bulgeMid: 0.014,
              bottomScale: 0.80,
              topScale: 1.06,
              yBowBottom: -0.020,
              yBowTop: 0.022,
              centerRidge: 0.014,
              arcSegments: 16,
              heightSegments: 6,
            ),
            primaryMat,
          ),
        )
          ..position = vm.Vector3(side * 0.006, -0.175, 0.006)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), side * 0.52),
      );

      // Mechanical titanium knee hinge + sculpted angular multi-plane patella knee guard
      hip.add(
        Node(mesh: Mesh(SphereGeometry(radius: 0.056, segments: 18, rings: 12), titaniumJointMat))
          ..position = vm.Vector3(0, -0.365, 0.0),
      );
      hip.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.082,
              height: 0.108,
              depth: 0.044,
              topWidthScale: 0.82,
              bevel: 0.014,
              frontCurve: 0.018,
              superellipse: 2.8,
            ),
            secondaryMat,
          ),
        )
          ..position = vm.Vector3(0, -0.362, 0.058)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), -0.08),
      );

      // Articulated knee pivot parenting the lower leg, layered greave & multi-piece combat boot
      final knee = Node(name: '${name}_knee')..position = vm.Vector3(0, -0.365, 0);
      hip.add(knee);

      // Sculpted anatomical lower-leg undersuit: high twin-head calf bulge -> slender Achilles & ankle!
      knee.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.loft(
              const [
                LoftRing(y: -0.355, rx: 0.042, rzFront: 0.054, rzBack: 0.048, zOffset: 0.008, superellipse: 2.15),
                LoftRing(y: -0.265, rx: 0.054, rzFront: 0.064, rzBack: 0.064, zOffset: -0.004, superellipse: 2.1, frontRidge: 0.012, backCleft: 0.006),
                LoftRing(y: -0.135, rx: 0.076, rzFront: 0.076, rzBack: 0.102, zOffset: -0.016, superellipse: 2.1, frontRidge: 0.016, backBilateral: 0.016, backCleft: 0.012),
                LoftRing(y: -0.045, rx: 0.066, rzFront: 0.070, rzBack: 0.078, zOffset: -0.006, superellipse: 2.1, frontRidge: 0.010),
                LoftRing(y: 0.005, rx: 0.054, rzFront: 0.058, rzBack: 0.058, superellipse: 2.05),
              ],
              segments: 26,
            ),
            carbonUndersuitMat,
          ),
        ),
      );

      // Sculpted anterior/lateral shin greave armor shell with sharp tibial crest & angled ankle flare!
      knee.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.armorShell(
              radiusX: 0.084,
              radiusZ: 0.094,
              height: 0.315,
              thickness: 0.016,
              arcBottom: math.pi * 0.76,
              arcMid: math.pi * 0.94,
              arcTop: math.pi * 0.82,
              bulgeMid: 0.016,
              bottomScale: 0.72,
              topScale: 0.96,
              yBowBottom: -0.022,
              yBowTop: 0.024,
              centerRidge: 0.024,
              arcSegments: 18,
              heightSegments: 7,
            ),
            primaryMat,
          ),
        )
          ..position = vm.Vector3(0, -0.185, 0.006)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), side * 0.12),
      );

      // Sculpted rear calf armor guard & lateral glowing thruster/vent accent
      knee.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.armorShell(
              radiusX: 0.082,
              radiusZ: 0.106,
              height: 0.175,
              thickness: 0.014,
              arcBottom: math.pi * 0.44,
              arcMid: math.pi * 0.64,
              arcTop: math.pi * 0.56,
              bulgeMid: 0.014,
              bottomScale: 0.74,
              topScale: 0.90,
              yBowBottom: -0.018,
              yBowTop: 0.014,
              centerRidge: 0.014,
            ),
            secondaryMat,
          ),
        )
          ..position = vm.Vector3(0, -0.145, -0.010)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), math.pi),
      );

      // Lateral ankle armor collars & mechanical hinge bolts
      for (final ankleSide in [-1.0, 1.0]) {
        knee.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.beveledPlate(
                width: 0.018,
                height: 0.056,
                depth: 0.062,
                bevel: 0.005,
              ),
              titaniumJointMat,
            ),
          )..position = vm.Vector3(ankleSide * 0.056, -0.342, 0.004),
        );
      }

      // ---- REALISTIC MULTI-PIECE ARMORED COMBAT BOOT ----
      // 1. Sculpted heavy sole forefoot + heel block (with real arch silhouette!)
      knee.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.142,
              height: 0.032,
              depth: 0.175,
              topWidthScale: 0.94,
              bevel: 0.006,
              frontCurve: 0.016,
              superellipse: 2.8,
            ),
            carbonUndersuitMat,
          ),
        )..position = vm.Vector3(0, -0.424, 0.095),
      );
      knee.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.122,
              height: 0.036,
              depth: 0.104,
              topWidthScale: 0.92,
              bevel: 0.006,
              superellipse: 2.8,
            ),
            carbonUndersuitMat,
          ),
        )..position = vm.Vector3(0, -0.422, -0.036),
      );
      // 2. Angular sculpted armored toe-box & vamp shell
      knee.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.loft(
              const [
                LoftRing(y: -0.412, rx: 0.072, rzFront: 0.172, rzBack: 0.088, zOffset: 0.044, superellipse: 2.8, frontRidge: 0.012),
                LoftRing(y: -0.382, rx: 0.068, rzFront: 0.142, rzBack: 0.084, zOffset: 0.032, superellipse: 2.6, frontRidge: 0.014, tiltZ: -0.012),
                LoftRing(y: -0.345, rx: 0.056, rzFront: 0.088, rzBack: 0.070, zOffset: 0.012, superellipse: 2.3),
              ],
              segments: 24,
            ),
            secondaryMat,
          ),
        ),
      );
      // 3. Angled armored instep tongue guard & sculpted rear heel spur
      knee.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.092,
              height: 0.044,
              depth: 0.115,
              topWidthScale: 0.78,
              bevel: 0.008,
              frontCurve: 0.010,
              superellipse: 2.6,
            ),
            primaryMat,
          ),
        )
          ..position = vm.Vector3(0, -0.365, 0.068)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), 0.36),
      );
      knee.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.098,
              height: 0.072,
              depth: 0.054,
              topWidthScale: 0.80,
              bevel: 0.008,
            ),
            primaryMat,
          ),
        )
          ..position = vm.Vector3(0, -0.382, -0.054)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), -0.18),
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

    final chargeRingMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF00E5FF), alphaOverride: 0.45)
      ..emissiveFactor = colorToHdrVec4(const Color(0xFF00E5FF), intensity: 0.95)
      ..alphaMode = AlphaMode.blend
      ..metallicFactor = 0.0
      ..roughnessFactor = 0.14;

    final chargeGatherMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF80F8FF), alphaOverride: 0.85)
      ..emissiveFactor = colorToHdrVec4(const Color(0xFF00E5FF), intensity: 1.35)
      ..alphaMode = AlphaMode.blend
      ..metallicFactor = 0.0
      ..roughnessFactor = 0.12;

    final muzzleCoreMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF80F8FF), alphaOverride: 0.90)
      ..emissiveFactor = colorToHdrVec4(const Color(0xFF00E5FF), intensity: 1.4)
      ..alphaMode = AlphaMode.blend
      ..metallicFactor = 0.0
      ..roughnessFactor = 0.10;

    final chargeFullShellMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFFFFD600), alphaOverride: 0.22)
      ..emissiveFactor = colorToHdrVec4(const Color(0xFFFFD600), intensity: 1.35)
      ..alphaMode = AlphaMode.blend
      ..metallicFactor = 0.0
      ..roughnessFactor = 0.12;

    final chargeAuraNode = Node(name: 'charge_aura')..visible = false;
    root.add(chargeAuraNode);

    // Compact golden underfoot ready-ring shown ONLY at 100% full charge (crisp & tight!)
    final chargeFullShellNode = Node(
      name: 'charge_full_shell',
      mesh: Mesh(
        TorusGeometry(radius: 0.44, tubeRadius: 0.022, radialSegments: 28, tubularSegments: 8),
        chargeFullShellMat,
      ),
    )
      ..position = vm.Vector3(0, 0.05, 0)
      ..visible = false;
    root.add(chargeFullShellNode);

    // Buster muzzle charge anchor: radial energy streaks pull straight into the barrel tip!
    final muzzleChargeNode = Node(name: 'muzzle_charge')
      ..position = vm.Vector3(0, -0.39, 0)
      ..visible = false;
    final muzzleOrbNode = Node(
      mesh: Mesh(SphereGeometry(radius: 0.11, segments: 18, rings: 12), muzzleCoreMat),
    );
    muzzleChargeNode.add(muzzleOrbNode);
    final muzzleRingNode = Node(
      mesh: Mesh(TorusGeometry(radius: 0.145, tubeRadius: 0.013, radialSegments: 22, tubularSegments: 8), chargeRingMat),
    )..visible = false;
    muzzleChargeNode.add(muzzleRingNode);

    // 12 sleek elongated energy streaks sucked straight inward into the buster muzzle
    final streakGeo = CapsuleGeometry(radius: 0.012, height: 0.18, radialSegments: 8);
    final chargeGatherMotes = <Node>[];
    for (var i = 0; i < 12; i++) {
      final streak = Node(mesh: Mesh(streakGeo, chargeGatherMat))..visible = false;
      muzzleChargeNode.add(streak);
      chargeGatherMotes.add(streak);
    }
    weaponNode.add(muzzleChargeNode);

    final focusRingA = Node(
      name: 'focus_ring_a',
      mesh: Mesh(TorusGeometry(radius: 0.86, tubeRadius: 0.018, radialSegments: 32, tubularSegments: 10), glowMat),
    )
      ..position = vm.Vector3(0, 0.96, 0)
      ..visible = false;
    final focusRingB = Node(
      name: 'focus_ring_b',
      mesh: Mesh(TorusGeometry(radius: 0.72, tubeRadius: 0.015, radialSegments: 28, tubularSegments: 10), chargeRingMat),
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
      chargeGatherMotes: chargeGatherMotes,
      chargeFullShellNode: chargeFullShellNode,
      muzzleChargeNode: muzzleChargeNode,
      muzzleOrbNode: muzzleOrbNode,
      muzzleRingNode: muzzleRingNode,
      chargeRingMat: chargeRingMat,
      chargeGatherMat: chargeGatherMat,
      muzzleCoreMat: muzzleCoreMat,
      chargeFullShellMat: chargeFullShellMat,
      focusRingA: focusRingA,
      focusRingB: focusRingB,
      baseRingNode: baseRingNode,
      armorMaterials: armorMaterials,
      glowMaterials: glowMaterials,
      baseGlowColor: profile.glowColor,
    );
  }
}
