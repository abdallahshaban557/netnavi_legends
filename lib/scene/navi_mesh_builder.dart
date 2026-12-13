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
    double deletionProgress = 0.0,
  }) {
    final safeDt = dt.clamp(0.001, 0.05);

    if (defeated) {
      barrierNode.visible = false;
      chargeAuraNode.visible = false;
      chargeFullShellNode.visible = false;
      muzzleChargeNode.visible = false;
      focusRingA.visible = false;
      focusRingB.visible = false;
      baseRingNode.rotation = vm.Quaternion.identity();

      if (deletionProgress > 0.0) {
        final dp = deletionProgress.clamp(0.0, 1.0);
        // Mark emissive caches dirty so rematches/resets restore clean materials immediately
        _lastHitFlash = -1.0;
        _lastGlowBoost = -1.0;

        if (dp >= 0.82) {
          bodyPivot.visible = false;
          baseRingNode.visible = false;
          return;
        }

        bodyPivot.visible = true;
        baseRingNode.visible = true;

        final recoilEase = 1.0 - math.pow(1.0 - (dp / 0.35).clamp(0.0, 1.0), 2).toDouble();
        final dissolve = dp >= 0.60 ? ((dp - 0.60) / 0.22).clamp(0.0, 1.0) : 0.0;
        final dEase = dissolve * dissolve;

        // Subtle, calm micro-tremor (<= 0.008m) instead of violent convulsive shaking
        final tremorFade = 1.0 - dissolve * 0.65;
        final tremorX = math.sin(time * 26.0) * 0.006 * tremorFade;
        final tremorZ = math.cos(time * 21.0) * 0.004 * tremorFade;

        // Smooth dematerialization phase (0.60..0.82): gentle narrow & slight lift into light
        final xzScale = (1.0 - 0.94 * dEase).clamp(0.06, 1.0);
        final yScale = 1.0 + 0.22 * math.sin(dissolve * math.pi * 0.75);
        final liftY = 0.14 * dEase;

        bodyPivot.position = vm.Vector3(tremorX, liftY, -0.04 * recoilEase + tremorZ);
        bodyPivot.rotation = vm.Quaternion.euler(0.0, -0.05 * recoilEase, 0.0);
        bodyPivot.scale = vm.Vector3(xzScale, yScale, xzScale);

        // Restrained, calm recoil & subtle droop (arms relaxed, gentle head dip)
        torsoPivot.rotation = vm.Quaternion.euler(0.0, 0.12 * recoilEase, 0.0);
        headNode.rotation = vm.Quaternion.euler(0.0, 0.18 * recoilEase, 0.04 * recoilEase);
        leftArmPivot.rotation = vm.Quaternion.euler(
          0.06 * recoilEase,
          0.12 * recoilEase,
          -0.24 * recoilEase,
        );
        leftElbowPivot.rotation = vm.Quaternion.euler(0.0, -0.34, 0.0);
        rightArmPivot.rotation = vm.Quaternion.euler(
          -0.06 * recoilEase,
          0.12 * recoilEase,
          0.24 * recoilEase,
        );
        rightElbowPivot.rotation = vm.Quaternion.euler(0.0, -0.34, 0.0);
        leftLegPivot.rotation = vm.Quaternion.euler(0.05, -0.08 * recoilEase, -0.09);
        leftKneePivot.rotation = vm.Quaternion.euler(0.0, 0.18 * recoilEase, 0.0);
        rightLegPivot.rotation = vm.Quaternion.euler(-0.05, 0.06 * recoilEase, 0.09);
        rightKneePivot.rotation = vm.Quaternion.euler(0.0, 0.16 * recoilEase, 0.0);

        // Smooth, gentle rising pale-white/accent luminous fade (0.55..1.25, no harsh strobe)
        final fadeRamp = (dp / 0.80).clamp(0.0, 1.0);
        final softShimmer = 0.04 * math.sin(time * 8.0);
        final dissolveGlow = (0.55 + 0.68 * fadeRamp + softShimmer).clamp(0.55, 1.25);
        final paleTint = Color.lerp(baseGlowColor, const Color(0xFFFFFFFF), 0.72) ??
            const Color(0xFFFFFFFF);
        final armorFade = colorToHdrVec4(paleTint, intensity: dissolveGlow * 0.78);
        final glowFade = colorToHdrVec4(paleTint, intensity: dissolveGlow);
        for (final m in armorMaterials) {
          m.emissiveFactor = armorFade;
        }
        for (final gm in glowMaterials) {
          gm.emissiveFactor = glowFade;
        }
        return;
      }

      // Backward-compatible fallback if defeated is called with deletionProgress == 0.0
      bodyPivot.visible = true;
      baseRingNode.visible = true;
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
      return;
    }
    _defeatProgress = 0.0;
    bodyPivot.visible = true;
    baseRingNode.visible = true;

    final celebrateHop = emote == NaviEmote.celebrate && emoteTimer > 0
        ? math.sin(emoteTimer * 10.0).abs() * 0.15
        : 0.0;

    // Continuous velocity magnitude drives organic stride cycles & banking lean
    final moveSpeed = math.sqrt(
      localVelForward * localVelForward + localVelLateral * localVelLateral,
    );
    final moveIntensity = (moveSpeed / 5.2).clamp(0.0, 1.25);
    if (moveIntensity > 0.05) {
      _stridePhase += safeDt * (8.5 + moveIntensity * 6.5);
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
      final normFwd = (localVelForward / 5.2).clamp(-1.3, 1.3);
      final normLat = (localVelLateral / 5.2).clamp(-1.3, 1.3);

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

      targetTorsoYaw = 0.08 + slowSway * 0.045;
      targetTorsoPitch = breathe * 0.014;
      targetTorsoRoll = -slowSway * 0.012;

      targetHeadYaw = -0.06 + math.sin(time * 0.95) * 0.065;
      targetHeadPitch = math.sin(time * 1.5) * 0.022;
      if (emote == NaviEmote.scan && emoteTimer > 0) {
        targetHeadYaw = math.sin(time * 6.0) * 0.45;
        targetHeadPitch = -0.08;
      } else if (emote == NaviEmote.wave && emoteTimer > 0) {
        targetHeadYaw = 0.16;
        targetHeadPitch = -0.05;
      }

      // Heroic showcase stance: subtle elbow flex & weapon arm angled cleanly forward above pedestal
      targetRArmYaw = -0.10;
      targetRArmPitch = -0.26 + breathe * 0.025;
      targetRArmRoll = 0.14;
      targetRElbow = 0.36;

      targetLArmYaw = 0.08;
      targetLArmPitch = 0.02 - breathe * 0.025;
      targetLArmRoll = -0.14;
      targetLElbow = 0.32;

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

      targetLHipPitch = -0.055;
      targetLHipRoll = -0.068;
      targetLKnee = 0.095;
      targetRHipPitch = 0.040;
      targetRHipRoll = 0.068;
      targetRKnee = 0.095;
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
    } else if (backModuleNode.name == 'back_cape') {
      final breezePitch = 0.032 +
          math.sin(time * 2.1) * 0.024 +
          (inCombat ? moveIntensity.clamp(0.0, 1.0) * 0.22 : 0.0);
      final breezeRoll = math.sin(time * 1.45) * 0.022;
      backModuleNode.rotation = vm.Quaternion.euler(0.0, breezePitch, breezeRoll);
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

/// Procedurally constructs a sleek, stylized Battle Network anime-humanoid 3D
/// NetNavi in `flutter_scene` with ~5-head hero statue proportions, satin navy
/// bodysuit, glowing flank/thigh stripes, expressive glossy anime eyes,
/// striped aerodynamic helmet with swept rear hair spikes, cuffed gauntlets &
/// boots, circular chest Navi emblem, and matching stylized weapons.
class NaviMeshBuilder {
  static Color _scaleColor(Color c, double factor) {
    return Color.from(
      alpha: c.a,
      red: (c.r * factor).clamp(0.0, 1.0),
      green: (c.g * factor).clamp(0.0, 1.0),
      blue: (c.b * factor).clamp(0.0, 1.0),
    );
  }

  static NaviRig build(NetNaviProfile profile) {
    // ---- REALISTIC LAYERED PBR MATERIALS (crisp material separation!) ----
    // High-gloss lacquered painted armor
    final primaryMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(profile.primaryColor)
      ..metallicFactor = (profile.metallic * 0.55).clamp(0.10, 0.52)
      ..roughnessFactor = profile.roughness.clamp(0.16, 0.42)
      ..clearcoat = 0.78
      ..clearcoatRoughness = 0.10;

    // Deep recessed painted armor panel shade
    final primaryDeepMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(_scaleColor(profile.primaryColor, 0.50))
      ..metallicFactor = (profile.metallic * 0.52).clamp(0.12, 0.50)
      ..roughnessFactor = (profile.roughness + 0.10).clamp(0.24, 0.54)
      ..clearcoat = 0.46
      ..clearcoatRoughness = 0.20;

    // Brushed anodized metallic gold / silver accent trim
    final secondaryMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(profile.secondaryColor)
      ..metallicFactor = (profile.metallic * 0.85 + 0.24).clamp(0.42, 0.84)
      ..roughnessFactor = (profile.roughness * 0.82).clamp(0.16, 0.36)
      ..clearcoat = 0.44
      ..clearcoatRoughness = 0.16;

    // Matte-satin deep midnight navy technical bodysuit (distinct low-gloss contrast vs armor!)
    final carbonUndersuitMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF161930))
      ..metallicFactor = 0.06
      ..roughnessFactor = 0.48
      ..clearcoat = 0.06
      ..clearcoatRoughness = 0.52;

    // Machined dark gunmetal-titanium weapon core chassis & mechanical hardware
    final darkMachinedMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF252D40))
      ..metallicFactor = 0.86
      ..roughnessFactor = 0.26
      ..clearcoat = 0.28
      ..clearcoatRoughness = 0.18;

    // Swept dark anime hair/fin spikes at the lower rear of the helmet
    final hairFinMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF191D30))
      ..metallicFactor = 0.08
      ..roughnessFactor = 0.40
      ..clearcoat = 0.18
      ..clearcoatRoughness = 0.32;

    // Bright machined brushed cyber-titanium (barrel sleeves, heat-sink ribs, pivot pins, coils)
    final titaniumJointMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFFD6E2F0))
      ..metallicFactor = 0.90
      ..roughnessFactor = 0.18
      ..clearcoat = 0.34
      ..clearcoatRoughness = 0.14;

    // Warm soft velvety anime skin (zero plastic shine)
    final faceSkinMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFFF6CBA8))
      ..metallicFactor = 0.0
      ..roughnessFactor = 0.64
      ..specular = 0.24;

    final smokedGlassMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF0A162C))
      ..metallicFactor = 0.14
      ..roughnessFactor = 0.06
      ..clearcoat = 0.96
      ..clearcoatRoughness = 0.03;

    // Crisp luminous bodysuit flank stripes, outer leg stripes, & twin helmet trims
    final stripeColor = Color.lerp(profile.glowColor, Colors.white, 0.18) ?? profile.glowColor;
    final suitStripeMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(stripeColor)
      ..metallicFactor = 0.08
      ..roughnessFactor = 0.24
      ..clearcoat = 0.54
      ..clearcoatRoughness = 0.14
      ..emissiveFactor = colorToHdrVec4(profile.glowColor, intensity: 0.34);

    final glowMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(profile.glowColor)
      ..metallicFactor = 0.05
      ..roughnessFactor = 0.14
      ..emissiveFactor = colorToHdrVec4(profile.glowColor, intensity: 0.85);

    final whiteCoreMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFFFFFFFF))
      ..metallicFactor = 0.0
      ..roughnessFactor = 0.08
      ..emissiveFactor = colorToHdrVec4(const Color(0xFFFFFFFF), intensity: 1.45);

    final accentCeramicMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFFF2F7FF))
      ..metallicFactor = 0.22
      ..roughnessFactor = 0.16
      ..clearcoat = 0.65
      ..clearcoatRoughness = 0.10;

    final armorMaterials = [primaryMat, primaryDeepMat, secondaryMat];
    final glowMaterials = [glowMat];

    final root = Node(name: 'navi_${profile.id}');
    final bodyPivot = Node(name: 'body_pivot');
    root.add(bodyPivot);

    final baseRingNode = Node(
      name: 'base_ring',
      mesh: Mesh(
        TorusGeometry(radius: 0.42, tubeRadius: 0.014, radialSegments: 32, tubularSegments: 10),
        glowMat,
      ),
    )..position = vm.Vector3(0, 0.016, 0);
    root.add(baseRingNode);

    final torsoScaleX = switch (profile.chassis) {
      ChassisStyle.aegis => 1.12,
      ChassisStyle.phantom => 0.92,
      ChassisStyle.striker => 1.0,
      ChassisStyle.techCore => 1.04,
    };
    final chestDepthScale = switch (profile.chassis) {
      ChassisStyle.aegis => 1.10,
      ChassisStyle.phantom => 0.93,
      ChassisStyle.striker => 1.0,
      ChassisStyle.techCore => 1.05,
    };

    // =========================================================================
    // 1. NATURAL S-CURVE ANIME-HUMANOID TORSO, PELVIS, FLANK STRIPES & EMBLEM
    // =========================================================================

    // Sculpted anatomical humanoid pelvis with gentle rear glute curve & seamless waist/thigh blend
    final pelvis = Node(
      name: 'pelvis',
      mesh: Mesh(
        SculptedGeometry.loft(
          [
            const LoftRing(y: -0.092, rx: 0.060, rzFront: 0.068, rzBack: 0.070, zOffset: -0.004, superellipse: 2.04),
            LoftRing(
              y: -0.045,
              rx: 0.120 * torsoScaleX,
              rzFront: 0.080,
              rzBack: 0.098,
              zOffset: -0.006,
              superellipse: 2.04,
              backBilateral: 0.016,
              backCleft: 0.010,
            ),
            LoftRing(
              y: 0.020,
              rx: 0.122 * torsoScaleX,
              rzFront: 0.081,
              rzBack: 0.092,
              zOffset: -0.004,
              superellipse: 2.04,
              backBilateral: 0.010,
              backCleft: 0.006,
            ),
            LoftRing(
              y: 0.095,
              rx: 0.100 * torsoScaleX,
              rzFront: 0.078,
              rzBack: 0.070,
              zOffset: 0.008,
              superellipse: 2.04,
            ),
          ],
          segments: 30,
        ),
        carbonUndersuitMat,
      ),
    )..position = vm.Vector3(0, 0.795, 0);
    bodyPivot.add(pelvis);

    // Articulated upper-body pivot at waist
    final torsoPivot = Node(name: 'torso_pivot')..position = vm.Vector3(0, 0.865, 0);
    bodyPivot.add(torsoPivot);

    // Natural S-curve athletic humanoid torso: seamlessly overlaps pelvis -> slim arched lumbar -> proud chest -> traps
    final torso = Node(
      name: 'chest',
      mesh: Mesh(
        SculptedGeometry.loft(
          [
            LoftRing(
              y: -0.075,
              rx: 0.122 * torsoScaleX,
              rzFront: 0.081 * chestDepthScale,
              rzBack: 0.092 * chestDepthScale,
              zOffset: -0.004,
              superellipse: 2.04,
            ),
            // Slim arched lower back (subtle inward lumbar S-curve!)
            LoftRing(
              y: 0.025,
              rx: 0.100 * torsoScaleX,
              rzFront: 0.078 * chestDepthScale,
              rzBack: 0.070 * chestDepthScale,
              zOffset: 0.008,
              superellipse: 2.04,
              backCleft: 0.008,
            ),
            LoftRing(
              y: 0.115,
              rx: 0.106 * torsoScaleX,
              rzFront: 0.086 * chestDepthScale,
              rzBack: 0.076 * chestDepthScale,
              zOffset: 0.010,
              superellipse: 2.04,
              backCleft: 0.008,
            ),
            LoftRing(
              y: 0.215,
              rx: 0.132 * torsoScaleX,
              rzFront: 0.100 * chestDepthScale,
              rzBack: 0.088 * chestDepthScale,
              zOffset: 0.011,
              superellipse: 2.06,
              frontBilateral: 0.008,
              backCleft: 0.008,
            ),
            // Proud forward chest & subtle upper-back scapula contour
            LoftRing(
              y: 0.305,
              rx: 0.148 * torsoScaleX,
              rzFront: 0.108 * chestDepthScale,
              rzBack: 0.094 * chestDepthScale,
              zOffset: 0.008,
              superellipse: 2.08,
              frontBilateral: 0.010,
              backBilateral: 0.008,
              backCleft: 0.008,
            ),
            LoftRing(
              y: 0.375,
              rx: 0.132 * torsoScaleX,
              rzFront: 0.082 * chestDepthScale,
              rzBack: 0.086 * chestDepthScale,
              zOffset: 0.0,
              superellipse: 2.04,
              tiltZ: -0.014,
            ),
            LoftRing(
              y: 0.432,
              rx: 0.060 * torsoScaleX,
              rzFront: 0.056,
              rzBack: 0.060,
              zOffset: -0.002,
              superellipse: 2.02,
            ),
          ],
          segments: 34,
        ),
        carbonUndersuitMat,
      ),
    );
    torsoPivot.add(torso);

    // Crisp curved cyan/glow SIDE TORSO STRIPES hugging the natural S-curve waist & flanks
    for (final side in [-1.0, 1.0]) {
      torso.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.contourStrip(
              [
                ContourStripRing(
                  y: -0.060,
                  rx: 0.119 * torsoScaleX,
                  rzFront: 0.081 * chestDepthScale,
                  rzBack: 0.089 * chestDepthScale,
                  zOffset: -0.004,
                  arcWidth: 0.24,
                  angleShift: -side * 0.06,
                ),
                ContourStripRing(
                  y: 0.025,
                  rx: 0.101 * torsoScaleX,
                  rzFront: 0.079 * chestDepthScale,
                  rzBack: 0.071 * chestDepthScale,
                  zOffset: 0.008,
                  arcWidth: 0.38,
                  angleShift: -side * 0.14,
                ),
                ContourStripRing(
                  y: 0.115,
                  rx: 0.107 * torsoScaleX,
                  rzFront: 0.087 * chestDepthScale,
                  rzBack: 0.077 * chestDepthScale,
                  zOffset: 0.010,
                  arcWidth: 0.56,
                  angleShift: -side * 0.16,
                ),
                ContourStripRing(
                  y: 0.215,
                  rx: 0.133 * torsoScaleX,
                  rzFront: 0.101 * chestDepthScale,
                  rzBack: 0.089 * chestDepthScale,
                  zOffset: 0.011,
                  arcWidth: 0.46,
                  angleShift: -side * 0.12,
                ),
                ContourStripRing(
                  y: 0.305,
                  rx: 0.149 * torsoScaleX,
                  rzFront: 0.109 * chestDepthScale,
                  rzBack: 0.095 * chestDepthScale,
                  zOffset: 0.008,
                  arcWidth: 0.24,
                  angleShift: -side * 0.04,
                ),
              ],
              centerAngle: side * math.pi * 0.5,
              thickness: 0.005,
              proudOffset: 0.0035,
              arcSegments: 8,
            ),
            suitStripeMat,
          ),
        ),
      );
    }

    // ---- ICONIC CIRCULAR RECESSED CHEST NAVI EMBLEM ----
    final emblemAnchor = Node(name: 'chest_emblem')
      ..position = vm.Vector3(0, 0.285, 0.118 * chestDepthScale)
      ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), -0.10);
    torso.add(emblemAnchor);

    final emblemScale = profile.chassis == ChassisStyle.techCore ? 1.14 : 1.0;
    // Bold contrasting metallic/gold outer circular ring
    emblemAnchor.add(
      Node(
        mesh: Mesh(
          TorusGeometry(
            radius: 0.052 * emblemScale,
            tubeRadius: 0.011 * emblemScale,
            radialSegments: 28,
            tubularSegments: 12,
          ),
          secondaryMat,
        ),
      )..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi / 2),
    );
    // Dark recessed circular emblem well behind the glowing core
    emblemAnchor.add(
      Node(
        mesh: Mesh(
          SphereGeometry(radius: 0.046 * emblemScale, segments: 20, rings: 12),
          hairFinMat,
        ),
      )
        ..position = vm.Vector3(0, 0, -0.004)
        ..scale = vm.Vector3(1.0, 1.0, 0.28),
    );
    // Vivid glowing emblem core disc
    emblemAnchor.add(
      Node(
        mesh: Mesh(
          SphereGeometry(radius: 0.040 * emblemScale, segments: 22, rings: 14),
          glowMat,
        ),
      )
        ..position = vm.Vector3(0, 0, 0.002)
        ..scale = vm.Vector3(1.0, 1.0, 0.34),
    );
    // Crisp dark geometric Battle Network emblem segment lines over the glowing core
    for (final angle in [0.0, math.pi * 2 / 3, math.pi * 4 / 3]) {
      emblemAnchor.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.0055 * emblemScale,
              height: 0.040 * emblemScale,
              depth: 0.006,
              bevel: 0.001,
            ),
            hairFinMat,
          ),
        )
          ..position = vm.Vector3(
            math.sin(angle) * 0.018 * emblemScale,
            math.cos(angle) * 0.018 * emblemScale,
            0.014,
          )
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), -angle),
      );
    }
    // Small iconic inverted triangle accent badge directly beneath the circular emblem
    emblemAnchor.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.sweptBlade(
            length: 0.036,
            rootChord: 0.030,
            tipChord: 0.004,
            thickness: 0.010,
          ),
          suitStripeMat,
        ),
      )
        ..position = vm.Vector3(0, -0.056 * emblemScale, -0.002)
        ..rotation = vm.Quaternion.euler(math.pi / 2, math.pi, 0),
    );

    // ---- CHASSIS-SPECIFIC SLEEK ACCENTS (all 4 distinct & unified!) ----
    if (profile.chassis == ChassisStyle.aegis) {
      // Sleek contoured upper-chest hero yoke framing the emblem cleanly
      torso.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.armorShell(
              radiusX: 0.168 * torsoScaleX,
              radiusZ: 0.118 * chestDepthScale,
              height: 0.088,
              thickness: 0.015,
              arcBottom: math.pi * 0.56,
              arcMid: math.pi * 0.68,
              arcTop: math.pi * 0.64,
              bulgeMid: 0.010,
              yBowBottom: -0.022,
              yBowTop: -0.006,
              centerRidge: 0.008,
            ),
            primaryMat,
          ),
        )..position = vm.Vector3(0, 0.325, 0.006),
      );
      // Clean glossy waist belt accent band
      torso.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.curvedBand(
              radiusX: 0.116 * torsoScaleX,
              radiusZ: 0.086 * chestDepthScale,
              height: 0.028,
              thickness: 0.010,
              arcRadians: math.pi * 1.10,
              yCurveBow: -0.010,
              segments: 20,
            ),
            secondaryMat,
          ),
        )..position = vm.Vector3(0, 0.010, 0.002),
      );
    } else if (profile.chassis == ChassisStyle.techCore) {
      // Upgraded dual-ring overdrive Navi reactor collar around the chest emblem
      emblemAnchor.add(
        Node(
          mesh: Mesh(
            TorusGeometry(
              radius: 0.068,
              tubeRadius: 0.007,
              radialSegments: 28,
              tubularSegments: 10,
            ),
            titaniumJointMat,
          ),
        )
          ..position = vm.Vector3(0, 0, -0.004)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi / 2),
      );
      for (final side in [-1.0, 1.0]) {
        torso.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.beveledPlate(
                width: 0.016,
                height: 0.072,
                depth: 0.014,
                bevel: 0.003,
              ),
              glowMat,
            ),
          )
            ..position = vm.Vector3(side * 0.095, 0.255, 0.094 * chestDepthScale)
            ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), side * 0.24),
        );
      }
    } else if (profile.chassis == ChassisStyle.phantom) {
      // Sleek V-shaped stealth collar trim & twin subtle diagonal chest accents
      torso.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.curvedBand(
              radiusX: 0.084 * torsoScaleX,
              radiusZ: 0.076,
              height: 0.036,
              thickness: 0.009,
              arcRadians: math.pi * 1.35,
              yCurveBow: -0.014,
              segments: 20,
            ),
            primaryMat,
          ),
        )..position = vm.Vector3(0, 0.410, 0.002),
      );
      for (final side in [-1.0, 1.0]) {
        torso.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.beveledPlate(
                width: 0.010,
                height: 0.095,
                depth: 0.010,
                bevel: 0.002,
              ),
              suitStripeMat,
            ),
          )
            ..position = vm.Vector3(side * 0.076, 0.210, 0.094 * chestDepthScale)
            ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), -side * 0.34),
        );
      }
    }

    // =========================================================================
    // 2. EXPRESSIVE ANIME HEAD, RECESSED CURVED EYES, SEAMLESS HELMET & SPIKES
    // =========================================================================
    final headNode = Node(name: 'head')..position = vm.Vector3(0, 0.572, 0.008);
    torsoPivot.add(headNode);

    // Slim smooth navy undersuit neck
    headNode.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: -0.168, rx: 0.056, rzFront: 0.052, rzBack: 0.056, zOffset: -0.004, superellipse: 2.02),
              LoftRing(y: -0.118, rx: 0.045, rzFront: 0.044, rzBack: 0.048, zOffset: -0.002, superellipse: 2.02),
              LoftRing(y: -0.068, rx: 0.045, rzFront: 0.046, rzBack: 0.048, zOffset: 0.0, superellipse: 2.02),
            ],
            segments: 24,
          ),
          carbonUndersuitMat,
        ),
      ),
    );

    // Carved orbital eye-socket & cute petite nose-bridge contour function
    double animeEyeSocketContour(double theta) {
      final a = theta > math.pi ? theta - math.pi * 2.0 : theta;
      final dL = a - 0.46;
      final dR = a + 0.46;
      final socket = math.exp(-dL * dL * 18.0) + math.exp(-dR * dR * 18.0);
      final noseBridge = math.exp(-a * a * 38.0);
      return 1.0 - 0.11 * socket + 0.055 * noseBridge;
    }

    // Narrow cute anime nose-tip & gentle under-eye orbital contour for the y = -0.026 ring
    double animeNoseTipContour(double theta) {
      final a = theta > math.pi ? theta - math.pi * 2.0 : theta;
      final dL = a - 0.46;
      final dR = a + 0.46;
      final underEye = math.exp(-dL * dL * 16.0) + math.exp(-dR * dR * 16.0);
      final noseTip = math.exp(-a * a * 48.0);
      return 1.0 + 0.21 * noseTip - 0.08 * underEye;
    }

    // Real humanoid anime side profile: tapered chin -> soft lips -> cute upturned nose -> deep orbital eye sockets -> high brow!
    headNode.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            [
              const LoftRing(y: -0.106, rx: 0.028, rzFront: 0.060, rzBack: 0.044, zOffset: 0.024, superellipse: 2.0),
              // Cute gently rounded chin point
              const LoftRing(y: -0.092, rx: 0.064, rzFront: 0.094, rzBack: 0.068, zOffset: 0.022, superellipse: 2.02, frontRidge: 0.006),
              // Subtle chin-to-lower-lip hollow
              const LoftRing(y: -0.078, rx: 0.084, rzFront: 0.100, rzBack: 0.082, zOffset: 0.016, superellipse: 2.03),
              // Soft lower lip contour
              const LoftRing(y: -0.066, rx: 0.096, rzFront: 0.109, rzBack: 0.092, zOffset: 0.014, superellipse: 2.04, frontRidge: 0.007, frontBilateral: 0.006),
              // Subtle upper lip / philtrum contour
              const LoftRing(y: -0.054, rx: 0.104, rzFront: 0.111, rzBack: 0.098, zOffset: 0.012, superellipse: 2.04, frontRidge: 0.006, frontBilateral: 0.008),
              // Cute upturned anime nose tip protruding cleanly IN FRONT of the eyes while under-eye cheek stays sleek!
              LoftRing(
                y: -0.036,
                rx: 0.114,
                rzFront: 0.116,
                rzBack: 0.108,
                zOffset: 0.008,
                superellipse: 2.04,
                frontBilateral: 0.004,
                contourFn: animeNoseTipContour,
              ),
              // Carved recessed lower orbital eye socket & nasal bridge (shifted cleanly below brow!)
              LoftRing(
                y: -0.016,
                rx: 0.118,
                rzFront: 0.118,
                rzBack: 0.116,
                zOffset: 0.004,
                superellipse: 2.04,
                contourFn: animeEyeSocketContour,
              ),
              // Carved recessed upper orbital eye socket
              LoftRing(
                y: 0.016,
                rx: 0.120,
                rzFront: 0.120,
                rzBack: 0.120,
                zOffset: 0.002,
                superellipse: 2.04,
                contourFn: animeEyeSocketContour,
              ),
              // Smooth anime brow ridge
              const LoftRing(y: 0.048, rx: 0.122, rzFront: 0.125, rzBack: 0.122, zOffset: 0.002, superellipse: 2.03, frontRidge: 0.008),
              const LoftRing(y: 0.102, rx: 0.104, rzFront: 0.106, rzBack: 0.110, zOffset: -0.006, superellipse: 2.0),
              const LoftRing(y: 0.140, rx: 0.056, rzFront: 0.060, rzBack: 0.064, zOffset: -0.008, superellipse: 2.0),
            ],
            segments: 38,
          ),
          faceSkinMat,
        ),
      ),
    );

    // Delicate flush smile crease seated razor-flush on the sculpted lip seam (y = -0.060, z ≈ 0.1310 vs face 0.1296!)
    final smileMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFFA86A54))
      ..metallicFactor = 0.0
      ..roughnessFactor = 0.78;
    headNode.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.curvedBand(
            radiusX: 0.100,
            radiusZ: 0.1188,
            height: 0.0028,
            thickness: 0.0022,
            arcRadians: 0.28,
            yCurveBow: -0.0032,
            segments: 12,
          ),
          smileMat,
        ),
      )..position = vm.Vector3(0, -0.060, 0.0122),
    );

    // ---- SEAMLESS GLOSSY ROUNDED AERODYNAMIC HELMET DOME ----
    // Wraps smoothly inward around the rear occiput/nape (ZERO flat white shelf underneath!)
    headNode.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              // Bottom edge tucks cleanly INWARD against the back of the head/nape
              LoftRing(y: -0.068, rx: 0.088, rzFront: 0.024, rzBack: 0.088, zOffset: -0.018, superellipse: 2.04),
              LoftRing(y: -0.050, rx: 0.128, rzFront: 0.042, rzBack: 0.140, zOffset: -0.030, superellipse: 2.05, tiltZ: 0.014),
              LoftRing(y: -0.004, rx: 0.140, rzFront: 0.072, rzBack: 0.156, zOffset: -0.024, superellipse: 2.05, tiltZ: 0.010),
              LoftRing(y: 0.046, rx: 0.145, rzFront: 0.140, rzBack: 0.158, zOffset: -0.008, superellipse: 2.06, tiltZ: -0.006),
              LoftRing(y: 0.096, rx: 0.143, rzFront: 0.140, rzBack: 0.156, zOffset: -0.010, superellipse: 2.05),
              LoftRing(y: 0.145, rx: 0.120, rzFront: 0.118, rzBack: 0.135, zOffset: -0.012, superellipse: 2.04),
              LoftRing(y: 0.182, rx: 0.076, rzFront: 0.078, rzBack: 0.093, zOffset: -0.014, superellipse: 2.02),
              LoftRing(y: 0.200, rx: 0.030, rzFront: 0.034, rzBack: 0.042, zOffset: -0.015, superellipse: 2.0),
            ],
            segments: 36,
          ),
          primaryMat,
        ),
      ),
    );

    // Sleek flush integrated V-brow rim seated high enough so full expressive anime eyes shine cleanly below it!
    headNode.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.armorShell(
            radiusX: 0.144,
            radiusZ: 0.140,
            height: 0.022,
            thickness: 0.005,
            arcBottom: math.pi * 0.68,
            arcMid: math.pi * 0.70,
            arcTop: math.pi * 0.66,
            bulgeMid: 0.0015,
            yBowBottom: -0.014,
            yBowTop: -0.005,
            centerRidge: 0.004,
            arcSegments: 20,
            heightSegments: 4,
          ),
          primaryDeepMat,
        ),
      )..position = vm.Vector3(0, 0.048, -0.004),
    );

    // Contrasting CENTRAL CROWN BAND cleanly proud over the entire dome front-to-back (ZERO rear Z-fighting!)
    headNode.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.domeArchBand(
            radiusX: 0.149,
            radiusY: 0.166,
            radiusZFront: 0.145,
            radiusZBack: 0.170,
            thickness: 0.010,
            centerLat: 0.0,
            halfWidthStart: 0.180,
            halfWidthMid: 0.190,
            halfWidthEnd: 0.160,
            phiStart: -1.14,
            phiEnd: 1.24,
            yCenterOffset: 0.042,
            zCenterOffset: -0.011,
            lengthSegments: 24,
            widthSegments: 6,
          ),
          secondaryMat,
        ),
      ),
    );

    // Forehead horizontal divider bar across the central crown band (flush detail)
    headNode.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.curvedBand(
            radiusX: 0.152,
            radiusZ: 0.148,
            height: 0.013,
            thickness: 0.0045,
            arcRadians: 0.35,
            segments: 12,
          ),
          primaryDeepMat,
        ),
      )..position = vm.Vector3(0, 0.104, -0.008),
    );

    // TWIN BOLD PARALLEL CURVED FRONT-TO-BACK STRIPE TRIMS cleanly proud over the dome (ZERO rear clipping!)
    for (final side in [-1.0, 1.0]) {
      headNode.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.domeArchBand(
              radiusX: 0.150,
              radiusY: 0.167,
              radiusZFront: 0.145,
              radiusZBack: 0.170,
              thickness: 0.009,
              centerLat: side * 0.43,
              halfWidthStart: 0.070,
              halfWidthMid: 0.074,
              halfWidthEnd: 0.060,
              phiStart: -1.12,
              phiEnd: 1.18,
              yCenterOffset: 0.042,
              zCenterOffset: -0.011,
              lengthSegments: 22,
              widthSegments: 5,
            ),
            suitStripeMat,
          ),
        ),
      );
    }

    // ---- CLEAN LARGE ROUNDED DUAL-TONE EAR-CAPS ON BOTH SIDES ----
    for (final side in [-1.0, 1.0]) {
      final earCap = Node(name: side < 0 ? 'ear_cap_l' : 'ear_cap_r')
        ..position = vm.Vector3(side * 0.138, 0.002, -0.008)
        ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), -side * math.pi / 2);
      headNode.add(earCap);

      // Thick rounded contrasting inner accent collar (gold in Aero.EXE!)
      earCap.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.loft(
              const [
                LoftRing(y: -0.022, rx: 0.064, rz: 0.068, superellipse: 2.05),
                LoftRing(y: 0.004, rx: 0.070, rz: 0.072, superellipse: 2.05),
                LoftRing(y: 0.022, rx: 0.063, rz: 0.065, superellipse: 2.05),
                LoftRing(y: 0.030, rx: 0.054, rz: 0.056, superellipse: 2.02),
              ],
              segments: 26,
            ),
            secondaryMat,
          ),
        ),
      );
      // Smooth rounded circular outer dome cap
      earCap.add(
        Node(
          mesh: Mesh(
            SphereGeometry(radius: 0.052, segments: 20, rings: 14),
            primaryDeepMat,
          ),
        )
          ..position = vm.Vector3(0, 0.022, 0)
          ..scale = vm.Vector3(1.0, 0.42, 1.0),
      );
      // Clean glossy inner accent trim ring around the dome
      earCap.add(
        Node(
          mesh: Mesh(
            TorusGeometry(radius: 0.043, tubeRadius: 0.0042, radialSegments: 22, tubularSegments: 8),
            suitStripeMat,
          ),
        )..position = vm.Vector3(0, 0.032, 0),
      );
    }

    // ---- ICONIC SWEPT DARK ANIME HAIR SPIKES (sweeping gracefully backward & ~21° upward!) ----
    for (final side in [-1.0, 1.0]) {
      // Dramatic upper-outer swept anime spike (sweeps backward & upward like reference!)
      headNode.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.animeSpike(
              length: 0.195,
              baseRadiusX: 0.024,
              baseRadiusZ: 0.032,
              curveX: side * 0.022,
              curveZ: -0.018,
              segments: 12,
            ),
            hairFinMat,
          ),
        )
          ..position = vm.Vector3(side * 0.088, -0.024, -0.094)
          ..rotation = vm.Quaternion.euler(side * 0.22, -1.14, -side * 0.78),
      );
      // Secondary lower-outer swept spike fanning gracefully beneath the upper spike
      headNode.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.animeSpike(
              length: 0.145,
              baseRadiusX: 0.019,
              baseRadiusZ: 0.024,
              curveX: side * 0.016,
              curveZ: -0.014,
              segments: 12,
            ),
            hairFinMat,
          ),
        )
          ..position = vm.Vector3(side * 0.082, -0.046, -0.096)
          ..rotation = vm.Quaternion.euler(side * 0.20, -1.32, -side * 0.84),
      );
    }
    // Central rear nape hair spike sweeping backward & subtly upward
    headNode.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.animeSpike(
            length: 0.120,
            baseRadiusX: 0.022,
            baseRadiusZ: 0.020,
            curveZ: -0.014,
            segments: 12,
          ),
          hairFinMat,
        ),
      )
        ..position = vm.Vector3(0, -0.042, -0.118)
        ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), -1.26),
    );

    // ---- RECESSED CURVED GLOSSY ANIME EYES (flush in orbital sockets!) OR CYBER VISOR ----
    if (profile.helmet == HelmetStyle.cyberVisor) {
      headNode.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.armorShell(
              radiusX: 0.130,
              radiusZ: 0.136,
              height: 0.062,
              thickness: 0.010,
              arcBottom: math.pi * 0.68,
              arcMid: math.pi * 0.74,
              arcTop: math.pi * 0.72,
              bulgeMid: 0.008,
              yBowBottom: -0.012,
              yBowTop: -0.006,
              centerRidge: 0.010,
            ),
            smokedGlassMat,
          ),
        )..position = vm.Vector3(0, -0.002, 0.002),
      );
      headNode.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.curvedBand(
              radiusX: 0.132,
              radiusZ: 0.139,
              height: 0.015,
              thickness: 0.005,
              arcRadians: math.pi * 0.56,
              yCurveBow: -0.008,
              segments: 22,
            ),
            glowMat,
          ),
        )..position = vm.Vector3(0, -0.002, 0.004),
      );
    } else {
      // LARGE expressive glossy anime eyes curved tightly into the orbital sockets (NO marble bulge!)
      final scleraMat = PhysicallyBasedMaterial()
        ..baseColorFactor = colorToLinearVec4(const Color(0xFFFBFCFF))
        ..metallicFactor = 0.0
        ..roughnessFactor = 0.10
        ..clearcoat = 0.85
        ..clearcoatRoughness = 0.06;

      final irisMat = PhysicallyBasedMaterial()
        ..baseColorFactor = colorToLinearVec4(profile.glowColor)
        ..metallicFactor = 0.04
        ..roughnessFactor = 0.08
        ..clearcoat = 0.96
        ..clearcoatRoughness = 0.04
        ..emissiveFactor = colorToHdrVec4(profile.glowColor, intensity: 0.42);
      glowMaterials.add(irisMat);

      final pupilMat = PhysicallyBasedMaterial()
        ..baseColorFactor = colorToLinearVec4(const Color(0xFF070C18))
        ..metallicFactor = 0.05
        ..roughnessFactor = 0.06
        ..clearcoat = 0.96
        ..clearcoatRoughness = 0.04;

      final lashMat = PhysicallyBasedMaterial()
        ..baseColorFactor = colorToLinearVec4(const Color(0xFF131626))
        ..metallicFactor = 0.04
        ..roughnessFactor = 0.48;

      final scleraGeo = SculptedGeometry.curvedOvalPatch(
        radiusX: 0.030,
        radiusY: 0.034,
        curveRadiusX: 0.096,
        curveRadiusY: 0.145,
      );
      final irisGeo = SculptedGeometry.curvedOvalPatch(
        radiusX: 0.023,
        radiusY: 0.028,
        curveRadiusX: 0.094,
        curveRadiusY: 0.142,
      );
      final pupilGeo = SculptedGeometry.curvedOvalPatch(
        radiusX: 0.0125,
        radiusY: 0.0155,
        curveRadiusX: 0.092,
        curveRadiusY: 0.140,
      );
      final catchPrimaryGeo = SculptedGeometry.curvedOvalPatch(
        radiusX: 0.0068,
        radiusY: 0.0080,
        curveRadiusX: 0.090,
        curveRadiusY: 0.135,
        rings: 2,
        segments: 12,
      );
      final catchSecondaryGeo = SculptedGeometry.curvedOvalPatch(
        radiusX: 0.0036,
        radiusY: 0.0040,
        curveRadiusX: 0.090,
        curveRadiusY: 0.135,
        rings: 2,
        segments: 10,
      );

      for (final side in [-1.0, 1.0]) {
        // Seated cleanly inside the carved orbital recess BELOW the brow & clear of the cheek!
        final eyeGroup = Node()
          ..position = vm.Vector3(side * 0.048, -0.004, 0.111)
          ..rotation = vm.Quaternion.euler(side * 0.40, 0.0, -side * 0.04);
        headNode.add(eyeGroup);

        // Curved flush almond white sclera
        eyeGroup.add(Node(mesh: Mesh(scleraGeo, scleraMat)));
        // Large vivid glowing curved anime iris
        eyeGroup.add(
          Node(mesh: Mesh(irisGeo, irisMat))
            ..position = vm.Vector3(-side * 0.0030, -0.001, 0.0012),
        );
        // Deep glossy curved dark pupil
        eyeGroup.add(
          Node(mesh: Mesh(pupilGeo, pupilMat))
            ..position = vm.Vector3(-side * 0.0030, 0.0005, 0.0022),
        );
        // Crisp dark curved upper eyelash arch framing the full open eye
        eyeGroup.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.curvedBand(
                radiusX: 0.032,
                radiusZ: 0.016,
                height: 0.0062,
                thickness: 0.0032,
                arcRadians: math.pi * 0.88,
                yCurveBow: 0.0075,
                segments: 14,
              ),
              lashMat,
            ),
          )
            ..position = vm.Vector3(0, 0.027, -0.013)
            ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), -side * 0.06),
        );
        // Bright white specular catchlight dots
        eyeGroup.add(
          Node(mesh: Mesh(catchPrimaryGeo, whiteCoreMat))
            ..position = vm.Vector3(side * 0.0085, 0.012, 0.0034),
        );
        eyeGroup.add(
          Node(mesh: Mesh(catchSecondaryGeo, whiteCoreMat))
            ..position = vm.Vector3(-side * 0.0075, -0.0095, 0.0032),
        );
      }
    }

    // ---- DISTINCT HELMET STYLE VARIATIONS (all 5 unified in anime-humanoid style!) ----
    switch (profile.helmet) {
      case HelmetStyle.aeroFin:
        // Classic reference MegaMan.EXE silhouette: sleek low-profile dorsal fin accent at crown rear
        headNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.sweptBlade(
                length: 0.11,
                rootChord: 0.056,
                tipChord: 0.018,
                thickness: 0.024,
                sweepZ: -0.06,
              ),
              secondaryMat,
            ),
          )
            ..position = vm.Vector3(0, 0.185, -0.055)
            ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), -1.22),
        );
      case HelmetStyle.samuraiCrest:
        // Proto-inspired twin swept glossy V-fin crest horns + bright forehead gem
        for (final side in [-1.0, 1.0]) {
          headNode.add(
            Node(
              mesh: Mesh(
                SculptedGeometry.sweptBlade(
                  length: 0.21,
                  rootChord: 0.044,
                  tipChord: 0.010,
                  thickness: 0.016,
                  sweepZ: -0.05,
                ),
                accentCeramicMat,
              ),
            )
              ..position = vm.Vector3(side * 0.016, 0.088, 0.132)
              ..rotation = vm.Quaternion.euler(side * 0.22, -0.24, -side * 0.66),
          );
        }
        headNode.add(
          Node(mesh: Mesh(SphereGeometry(radius: 0.020, segments: 14, rings: 10), glowMat))
            ..position = vm.Vector3(0, 0.082, 0.144)
            ..scale = vm.Vector3(0.85, 1.15, 0.55),
        );
      case HelmetStyle.cyberVisor:
        // Sleek swept aerodynamic twin dorsal antennas + contoured chin guard
        for (final side in [-1.0, 1.0]) {
          headNode.add(
            Node(
              mesh: Mesh(
                SculptedGeometry.sweptBlade(
                  length: 0.16,
                  rootChord: 0.050,
                  tipChord: 0.012,
                  thickness: 0.016,
                  sweepZ: -0.09,
                ),
                secondaryMat,
              ),
            )
              ..position = vm.Vector3(side * 0.062, 0.162, 0.020)
              ..rotation = vm.Quaternion.euler(0, -0.92, -side * 0.18),
          );
        }
        headNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.curvedBand(
                radiusX: 0.114,
                radiusZ: 0.124,
                height: 0.044,
                thickness: 0.012,
                arcRadians: math.pi * 0.56,
                topRadiusScale: 1.06,
                segments: 18,
              ),
              primaryDeepMat,
            ),
          )..position = vm.Vector3(0, -0.072, 0.012),
        );
      case HelmetStyle.valkyrieCrown:
        // Twin swept winged emitter fins rising from the ear-caps + forehead tiara band
        for (final side in [-1.0, 1.0]) {
          headNode.add(
            Node(
              mesh: Mesh(
                SculptedGeometry.sweptBlade(
                  length: 0.22,
                  rootChord: 0.070,
                  tipChord: 0.014,
                  thickness: 0.016,
                  sweepZ: -0.08,
                ),
                glowMat,
              ),
            )
              ..position = vm.Vector3(side * 0.156, 0.032, -0.008)
              ..rotation = vm.Quaternion.euler(side * 0.18, -0.30, -side * 0.48),
          );
        }
        headNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.curvedBand(
                radiusX: 0.150,
                radiusZ: 0.152,
                height: 0.032,
                thickness: 0.011,
                arcRadians: math.pi * 0.54,
                yCurveBow: 0.018,
                segments: 18,
              ),
              accentCeramicMat,
            ),
          )..position = vm.Vector3(0, 0.086, 0.004),
        );
      case HelmetStyle.stealthHood:
        // Sleek anime cyber-ninja cowl crown rim + dark navy lower face-mask + twin rear scarf fins
        headNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.armorShell(
                radiusX: 0.158,
                radiusZ: 0.160,
                height: 0.110,
                thickness: 0.016,
                arcBottom: math.pi * 0.92,
                arcMid: math.pi * 0.98,
                arcTop: math.pi * 0.80,
                bulgeMid: 0.012,
                yBowBottom: -0.020,
                yBowTop: 0.016,
                centerRidge: 0.016,
              ),
              primaryDeepMat,
            ),
          )..position = vm.Vector3(0, 0.115, 0.004),
        );
        headNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.curvedBand(
                radiusX: 0.116,
                radiusZ: 0.126,
                height: 0.064,
                thickness: 0.012,
                arcRadians: math.pi * 0.66,
                topRadiusScale: 1.04,
                yCurveBow: 0.010,
                segments: 18,
              ),
              carbonUndersuitMat,
            ),
          )..position = vm.Vector3(0, -0.066, 0.010),
        );
    }

    // =========================================================================
    // 3. SLEEK SHOULDER CAPS, TAPERED ARMS, CRISP CUFFED GAUNTLETS, HANDS & WEAPONS
    // =========================================================================
    final shoulderX = 0.172 * torsoScaleX;
    final capScale = profile.chassis == ChassisStyle.aegis ? 1.08 : 1.0;

    Node buildShoulderCap(double side) {
      final capNode = Node(name: side < 0 ? 'left_shoulder_cap' : 'right_shoulder_cap');
      // Sleek, thin, form-fitting curved deltoid sleeve cap (NO bulbous bowling-ball sphere!)
      capNode.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.loft(
              [
                LoftRing(
                  y: -0.072 * capScale,
                  rx: 0.046 * capScale,
                  rzFront: 0.048 * capScale,
                  rzBack: 0.047 * capScale,
                  xOffset: side * 0.002,
                  superellipse: 2.08,
                  tiltX: -side * 0.012,
                ),
                LoftRing(
                  y: -0.030 * capScale,
                  rx: 0.050 * capScale,
                  rzFront: 0.052 * capScale,
                  rzBack: 0.050 * capScale,
                  xOffset: side * 0.001,
                  superellipse: 2.08,
                  tiltX: -side * 0.014,
                ),
                LoftRing(
                  y: 0.012 * capScale,
                  rx: 0.048 * capScale,
                  rzFront: 0.048 * capScale,
                  rzBack: 0.046 * capScale,
                  xOffset: -side * 0.010,
                  superellipse: 2.06,
                  tiltX: -side * 0.012,
                ),
                LoftRing(
                  y: 0.042 * capScale,
                  rx: 0.032 * capScale,
                  rzFront: 0.034 * capScale,
                  rzBack: 0.032 * capScale,
                  xOffset: -side * 0.026,
                  superellipse: 2.04,
                ),
              ],
              segments: 24,
            ),
            secondaryMat,
          ),
        ),
      );
      return capNode;
    }

    void attachSleekUpperArm(Node armPivot, double side) {
      armPivot.add(buildShoulderCap(side));
      // Organically tapered humanoid upper arm in deep midnight navy undersuit
      armPivot.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.loft(
              const [
                LoftRing(y: -0.228, rx: 0.034, rzFront: 0.037, rzBack: 0.036, superellipse: 2.05),
                LoftRing(y: -0.155, rx: 0.039, rzFront: 0.044, rzBack: 0.042, zOffset: 0.002, superellipse: 2.05),
                LoftRing(y: -0.068, rx: 0.044, rzFront: 0.047, rzBack: 0.045, superellipse: 2.05),
                LoftRing(y: 0.006, rx: 0.043, rzFront: 0.045, rzBack: 0.044, superellipse: 2.05),
              ],
              segments: 22,
            ),
            carbonUndersuitMat,
          ),
        ),
      );
      // Seamless tapered elbow joint in navy undersuit
      armPivot.add(
        Node(mesh: Mesh(SphereGeometry(radius: 0.035, segments: 16, rings: 12), carbonUndersuitMat))
          ..position = vm.Vector3(0, -0.225, 0),
      );
    }

    // Helper: Sculpted humanoid gloved hand (anatomical palm, knuckle ridge, distinct curled fingers & thumb!)
    Node buildStylizedGlovedFist(double side, {bool armoredKnuckles = false}) {
      final hand = Node(name: side < 0 ? 'left_hand' : 'right_hand');
      // Contoured anatomical gloved palm & wrist flare
      hand.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.loft(
              [
                LoftRing(
                  y: -0.062,
                  rx: 0.028,
                  rzFront: 0.044,
                  rzBack: 0.042,
                  xOffset: side * 0.004,
                  superellipse: 2.4,
                ),
                LoftRing(
                  y: -0.032,
                  rx: 0.034,
                  rzFront: 0.048,
                  rzBack: 0.045,
                  xOffset: side * 0.002,
                  superellipse: 2.3,
                ),
                const LoftRing(y: 0.0, rx: 0.036, rzFront: 0.042, rzBack: 0.040, superellipse: 2.1),
              ],
              segments: 20,
            ),
            primaryMat,
          ),
        ),
      );
      // 4 sculpted curled gloved fingers (index -> pinky with natural knuckle cascade, NOT a blunt mitten!)
      const fingerLengths = [0.048, 0.052, 0.048, 0.040];
      const fingerZ = [0.028, 0.010, -0.008, -0.026];
      const fingerY = [-0.058, -0.060, -0.058, -0.054];
      for (var fi = 0; fi < 4; fi++) {
        final fLen = fingerLengths[fi];
        final fNode = Node()
          ..position = vm.Vector3(side * 0.012, fingerY[fi], fingerZ[fi])
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), -side * 0.36);
        hand.add(fNode);
        // Upper phalanx & knuckle
        fNode.add(
          Node(
            mesh: Mesh(
              CapsuleGeometry(radius: 0.0115, height: fLen * 0.48, radialSegments: 10),
              primaryMat,
            ),
          )..position = vm.Vector3(0, -fLen * 0.24, 0),
        );
        // Curled lower fingertip tucked naturally into palm
        fNode.add(
          Node(
            mesh: Mesh(
              CapsuleGeometry(radius: 0.0105, height: fLen * 0.44, radialSegments: 10),
              primaryMat,
            ),
          )
            ..position = vm.Vector3(-side * 0.014, -fLen * 0.56, 0)
            ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), -side * 0.85),
        );
      }
      // Clean sculpted articulated gloved thumb wrapping naturally across the front-inner fist
      final thumbBase = Node()
        ..position = vm.Vector3(-side * 0.014, -0.032, 0.036)
        ..rotation = vm.Quaternion.euler(side * 0.32, -0.52, side * 0.48);
      hand.add(thumbBase);
      thumbBase.add(
        Node(
          mesh: Mesh(
            CapsuleGeometry(radius: 0.0135, height: 0.032, radialSegments: 12),
            primaryMat,
          ),
        )..position = vm.Vector3(0, -0.016, 0),
      );
      thumbBase.add(
        Node(
          mesh: Mesh(
            CapsuleGeometry(radius: 0.0118, height: 0.024, radialSegments: 10),
            primaryMat,
          ),
        )
          ..position = vm.Vector3(-side * 0.008, -0.036, 0.004)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), side * 0.55),
      );

      if (armoredKnuckles) {
        // Chunky faceted Power-Gauntlet knuckle-guard shield + dark titanium frame + 4 kinetic studs + bright impact seam!
        hand.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.beveledPlate(
                width: 0.056,
                height: 0.064,
                depth: 0.098,
                topWidthScale: 0.86,
                bevel: 0.010,
                frontCurve: 0.012,
                superellipse: 3.0,
              ),
              darkMachinedMat,
            ),
          )..position = vm.Vector3(side * 0.032, -0.052, 0.004),
        );
        hand.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.beveledPlate(
                width: 0.028,
                height: 0.054,
                depth: 0.092,
                topWidthScale: 0.90,
                bevel: 0.006,
                frontCurve: 0.010,
                superellipse: 3.0,
              ),
              secondaryMat,
            ),
          )..position = vm.Vector3(side * 0.052, -0.054, 0.004),
        );
        // 4 prominent brushed-titanium kinetic impact knuckle studs across the striking face
        for (final kz in [0.030, 0.010, -0.010, -0.030]) {
          hand.add(
            Node(
              mesh: Mesh(
                SculptedGeometry.beveledPlate(
                  width: 0.018,
                  height: 0.018,
                  depth: 0.014,
                  bevel: 0.003,
                  superellipse: 2.6,
                ),
                titaniumJointMat,
              ),
            )..position = vm.Vector3(side * 0.066, -0.060, kz),
          );
        }
        // Bright glowing kinetic impact seam + white-hot core wrapping across the knuckle shield
        hand.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.beveledPlate(
                width: 0.018,
                height: 0.015,
                depth: 0.082,
                bevel: 0.002,
              ),
              glowMat,
            ),
          )..position = vm.Vector3(side * 0.062, -0.036, 0.004),
        );
        hand.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.beveledPlate(
                width: 0.010,
                height: 0.007,
                depth: 0.072,
                bevel: 0.001,
              ),
              whiteCoreMat,
            ),
          )..position = vm.Vector3(side * 0.068, -0.036, 0.004),
        );
      }
      return hand;
    }

    // Helper: Iconic Battle Network crisp chamfered cuffed forearm gauntlet + recessed outer panel
    void attachCuffedGauntlet(Node parent, double side, {bool powerGauntlet = false}) {
      final scale = powerGauntlet ? 1.18 : 1.0;
      // Crisp chamfered flat-walled stepped forearm double cuff (NO puffy pool-float donuts!)
      parent.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.cuffCollar(
              radiusX: 0.058 * scale,
              radiusZ: 0.060 * scale,
              height: 0.068,
              topFlare: 1.06,
              grooveDepth: 0.006,
              segments: 26,
            ),
            primaryMat,
          ),
        )..position = vm.Vector3(0, -0.044, 0),
      );
      // Smooth bold tapered primary-colored forearm gauntlet
      parent.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.loft(
              [
                LoftRing(y: -0.246, rx: 0.042 * scale, rzFront: 0.047 * scale, rzBack: 0.045 * scale, superellipse: 2.1),
                LoftRing(y: -0.160, rx: 0.052 * scale, rzFront: 0.056 * scale, rzBack: 0.054 * scale, superellipse: 2.1),
                LoftRing(y: -0.074, rx: 0.055 * scale, rzFront: 0.058 * scale, rzBack: 0.056 * scale, superellipse: 2.1),
              ],
              segments: 26,
            ),
            primaryMat,
          ),
        ),
      );
      // Contrasting recessed rectangular tech panel on the outer face of the gauntlet
      parent.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.010,
              height: 0.052,
              depth: 0.032,
              bevel: 0.003,
              superellipse: 3.4,
            ),
            primaryDeepMat,
          ),
        )..position = vm.Vector3(side * 0.052 * scale, -0.138, 0.002),
      );
      if (powerGauntlet) {
        // Bold dark-titanium layered outer vambrace armor exoskeleton wrapping the forearm!
        parent.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.armorShell(
                radiusX: 0.064 * scale,
                radiusZ: 0.068 * scale,
                height: 0.168,
                thickness: 0.016,
                arcBottom: math.pi * 0.72,
                arcMid: math.pi * 0.88,
                arcTop: math.pi * 0.78,
                bulgeMid: 0.012,
                bottomScale: 0.86,
                topScale: 0.98,
                centerRidge: 0.012,
              ),
              darkMachinedMat,
            ),
          )
            ..position = vm.Vector3(0, -0.158, 0)
            ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), side * math.pi * 0.5),
        );
        // Sculpted metallic outer impact plate & brushed gold cuff reinforcement band
        parent.add(
          Node(
            mesh: Mesh(
              TorusGeometry(radius: 0.062 * scale, tubeRadius: 0.006, radialSegments: 24, tubularSegments: 8),
              secondaryMat,
            ),
          )..position = vm.Vector3(0, -0.012, 0),
        );
        parent.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.beveledPlate(
                width: 0.018,
                height: 0.138,
                depth: 0.054,
                topWidthScale: 0.88,
                bevel: 0.005,
                superellipse: 2.8,
              ),
              secondaryMat,
            ),
          )..position = vm.Vector3(side * 0.068 * scale, -0.162, 0),
        );
        // Prominent glowing plasma shock-capacitor channels down BOTH outer & front-dorsal forearm!
        parent.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.beveledPlate(
                width: 0.012,
                height: 0.138,
                depth: 0.020,
                bevel: 0.002,
              ),
              glowMat,
            ),
          )..position = vm.Vector3(side * 0.075 * scale, -0.164, 0),
        );
        parent.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.beveledPlate(
                width: 0.007,
                height: 0.124,
                depth: 0.009,
                bevel: 0.001,
              ),
              whiteCoreMat,
            ),
          )..position = vm.Vector3(side * 0.080 * scale, -0.164, 0),
        );
        // Front-dorsal secondary plasma shock conduit (makes power gauntlets pop from front & 3/4 views!)
        parent.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.beveledPlate(
                width: 0.016,
                height: 0.126,
                depth: 0.012,
                bevel: 0.002,
              ),
              glowMat,
            ),
          )..position = vm.Vector3(side * 0.036 * scale, -0.164, 0.064 * scale),
        );
        // Twin compact hydraulic exhaust vents angled cleanly near the elbow cuff
        for (final zOff in [-0.024, 0.024]) {
          final vent = Node()
            ..position = vm.Vector3(side * 0.068 * scale, -0.062, zOff)
            ..rotation = vm.Quaternion.euler(0, 0, -side * 0.42);
          parent.add(vent);
          vent.add(
            Node(
              mesh: Mesh(
                CylinderGeometry(bottomRadius: 0.011, topRadius: 0.014, height: 0.044, radialSegments: 12),
                darkMachinedMat,
              ),
            ),
          );
          vent.add(
            Node(
              mesh: Mesh(
                TorusGeometry(radius: 0.013, tubeRadius: 0.003, radialSegments: 14, tubularSegments: 6),
                titaniumJointMat,
              ),
            )..position = vm.Vector3(0, 0.020, 0),
          );
          vent.add(
            Node(mesh: Mesh(SphereGeometry(radius: 0.0085, segments: 10, rings: 8), glowMat))
              ..position = vm.Vector3(0, 0.021, 0),
          );
        }
      }
    }

    // ---- LEFT ARM ----
    final leftArmPivot = Node(name: 'left_arm')..position = vm.Vector3(-shoulderX, 0.358, 0.004);
    torsoPivot.add(leftArmPivot);
    attachSleekUpperArm(leftArmPivot, -1.0);

    final leftElbowPivot = Node(name: 'left_elbow')..position = vm.Vector3(0, -0.225, 0);
    leftArmPivot.add(leftElbowPivot);

    final isTwinGauntlets = profile.weapon == WeaponStyle.twinGauntlets;
    attachCuffedGauntlet(leftElbowPivot, -1.0, powerGauntlet: isTwinGauntlets);
    leftElbowPivot.add(
      buildStylizedGlovedFist(-1.0, armoredKnuckles: isTwinGauntlets)
        ..position = vm.Vector3(0, -0.242, 0.002),
    );

    // ---- RIGHT ARM (Primary Weapon Arm!) ----
    final rightArmPivot = Node(name: 'right_arm')..position = vm.Vector3(shoulderX, 0.358, 0.004);
    torsoPivot.add(rightArmPivot);
    attachSleekUpperArm(rightArmPivot, 1.0);

    final rightElbowPivot = Node(name: 'right_elbow')..position = vm.Vector3(0, -0.225, 0);
    rightArmPivot.add(rightElbowPivot);

    final weaponNode = Node(name: 'weapon_rig')..position = vm.Vector3(0, -0.015, 0);
    rightElbowPivot.add(weaponNode);

    switch (profile.weapon) {
      case WeaponStyle.plasmaBuster:
        // NEXT-GEN MULTI-LAYERED MEGA BUSTER:
        // Crisp cuff collar -> dark machined titanium chassis -> split glossy armored barrel cowls
        // -> flank cooling louver ribs over glowing plasma chambers -> dorsal targeting fin -> stepped metallic muzzle!
        weaponNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.cuffCollar(
                radiusX: 0.062,
                radiusZ: 0.064,
                height: 0.068,
                topFlare: 1.06,
                grooveDepth: 0.006,
                segments: 26,
              ),
              primaryMat,
            ),
          )..position = vm.Vector3(0, -0.032, 0),
        );
        // Machined dark gunmetal-titanium inner buster core chassis (shows crisply in panel seams & vent bays!)
        weaponNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.loft(
                const [
                  LoftRing(y: -0.352, rx: 0.056, rz: 0.058, superellipse: 2.3, hardEdge: true),
                  LoftRing(y: -0.300, rx: 0.068, rz: 0.070, superellipse: 2.2),
                  LoftRing(y: -0.200, rx: 0.078, rz: 0.080, superellipse: 2.2),
                  LoftRing(y: -0.115, rx: 0.074, rz: 0.076, superellipse: 2.2),
                  LoftRing(y: -0.062, rx: 0.058, rz: 0.060, superellipse: 2.1),
                ],
                segments: 28,
              ),
              darkMachinedMat,
            ),
          ),
        );
        // Split sculpted glossy upper & lower armored Mega Buster barrel cowls (revealing flank cooling bays!)
        for (final shroudAngle in [0.0, math.pi]) {
          weaponNode.add(
            Node(
              mesh: Mesh(
                SculptedGeometry.armorShell(
                  radiusX: 0.088,
                  radiusZ: 0.090,
                  height: 0.258,
                  thickness: 0.013,
                  arcBottom: math.pi * 0.62,
                  arcMid: math.pi * 0.74,
                  arcTop: math.pi * 0.68,
                  bulgeMid: 0.012,
                  bottomScale: 0.76,
                  topScale: 0.80,
                  yBowBottom: -0.014,
                  yBowTop: 0.010,
                  centerRidge: 0.010,
                  arcSegments: 16,
                  heightSegments: 6,
                ),
                primaryMat,
              ),
            )
              ..position = vm.Vector3(0, -0.202, 0)
              ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), shroudAngle),
          );
        }
        // Dorsal sculpted targeting fin & optical sight rail along top (+Z) of the Mega Buster
        weaponNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.beveledPlate(
                width: 0.020,
                height: 0.165,
                depth: 0.026,
                topWidthScale: 0.80,
                bevel: 0.004,
                superellipse: 2.8,
              ),
              darkMachinedMat,
            ),
          )..position = vm.Vector3(0, -0.185, 0.092),
        );
        weaponNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.sweptBlade(
                length: 0.155,
                rootChord: 0.032,
                tipChord: 0.010,
                thickness: 0.011,
                sweepZ: 0.014,
              ),
              titaniumJointMat,
            ),
          )
            ..position = vm.Vector3(0, -0.108, 0.096)
            ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi),
        );
        // Tiny glowing targeting optics sensor lens on the dorsal sight rail
        weaponNode.add(
          Node(mesh: Mesh(SphereGeometry(radius: 0.0085, segments: 12, rings: 8), glowMat))
            ..position = vm.Vector3(0, -0.264, 0.104),
        );
        // Exposed flanking plasma capacitor chambers + 3 machined titanium cooling louver ribs on BOTH sides!
        for (final side in [-1.0, 1.0]) {
          // Vivid glowing plasma chamber core visible inside the side bay
          weaponNode.add(
            Node(
              mesh: Mesh(
                SculptedGeometry.beveledPlate(
                  width: 0.012,
                  height: 0.132,
                  depth: 0.028,
                  bevel: 0.003,
                  superellipse: 2.8,
                ),
                glowMat,
              ),
            )..position = vm.Vector3(side * 0.077, -0.198, 0),
          );
          // Blazing white-hot inner plasma filament
          weaponNode.add(
            Node(
              mesh: Mesh(
                SculptedGeometry.beveledPlate(
                  width: 0.006,
                  height: 0.114,
                  depth: 0.010,
                  bevel: 0.001,
                ),
                whiteCoreMat,
              ),
            )..position = vm.Vector3(side * 0.082, -0.198, 0),
          );
          // 3 machined brushed-titanium cooling louver ribs spanning across the plasma chamber
          for (final ribY in [-0.154, -0.198, -0.242]) {
            weaponNode.add(
              Node(
                mesh: Mesh(
                  SculptedGeometry.beveledPlate(
                    width: 0.014,
                    height: 0.011,
                    depth: 0.044,
                    bevel: 0.002,
                  ),
                  titaniumJointMat,
                ),
              )..position = vm.Vector3(side * 0.082, ribY, 0),
            );
          }
        }
        // Stepped brushed metallic outer muzzle collar (gold/silver accent!)
        weaponNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.loft(
                const [
                  LoftRing(y: -0.368, rx: 0.058, rz: 0.060, superellipse: 2.2, hardEdge: true),
                  LoftRing(y: -0.352, rx: 0.069, rz: 0.071, superellipse: 2.2, hardEdge: true),
                  LoftRing(y: -0.334, rx: 0.066, rz: 0.068, superellipse: 2.2),
                ],
                segments: 28,
              ),
              secondaryMat,
            ),
          ),
        );
        // Protruding machined brushed-titanium inner barrel sleeve lip
        weaponNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.loft(
                const [
                  LoftRing(y: -0.380, rx: 0.050, rz: 0.052, superellipse: 2.15, hardEdge: true),
                  LoftRing(y: -0.356, rx: 0.053, rz: 0.055, superellipse: 2.15),
                ],
                segments: 24,
              ),
              titaniumJointMat,
            ),
          ),
        );
        // Deep dark recessed barrel throat + blazing plasma emitter lens & white-hot core!
        weaponNode.add(
          Node(
            mesh: Mesh(
              CylinderGeometry(bottomRadius: 0.043, topRadius: 0.043, height: 0.022, radialSegments: 22),
              darkMachinedMat,
            ),
          )..position = vm.Vector3(0, -0.371, 0),
        );
        weaponNode.add(
          Node(mesh: Mesh(SphereGeometry(radius: 0.036, segments: 18, rings: 12), glowMat))
            ..position = vm.Vector3(0, -0.373, 0)
            ..scale = vm.Vector3(1.0, 0.48, 1.0),
        );
        weaponNode.add(
          Node(mesh: Mesh(SphereGeometry(radius: 0.020, segments: 14, rings: 10), whiteCoreMat))
            ..position = vm.Vector3(0, -0.379, 0)
            ..scale = vm.Vector3(1.0, 0.40, 1.0),
        );

      case WeaponStyle.beamBlade:
        // RAZOR-SLEEK CYBER KATANA / ENERGY BEAM SABER:
        // Substantial machined forearm emitter housing + compact FORWARD-SWEPT guard fins (NO rabbit ears!)
        // + uniform-width faceted Cyber Katana blade tapering cleanly into an angled kissaki point!
        attachCuffedGauntlet(weaponNode, 1.0);
        weaponNode.add(
          buildStylizedGlovedFist(1.0)..position = vm.Vector3(0, -0.242, 0.002),
        );
        // Substantial machined titanium/armor forearm emitter housing angled cleanly forward above pedestal
        final hiltNode = Node(name: 'saber_hilt')
          ..position = vm.Vector3(0.014, -0.220, 0.044)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), -0.42);
        weaponNode.add(hiltNode);

        // Dark machined titanium emitter housing wrapping the wrist
        hiltNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.beveledPlate(
                width: 0.048,
                height: 0.155,
                depth: 0.046,
                topWidthScale: 0.84,
                bevel: 0.007,
                superellipse: 2.8,
              ),
              darkMachinedMat,
            ),
          )..position = vm.Vector3(0, 0.036, 0),
        );
        // Glossy primary armor cowl over emitter spine + glowing energy capacitor slit
        hiltNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.beveledPlate(
                width: 0.036,
                height: 0.125,
                depth: 0.018,
                topWidthScale: 0.80,
                bevel: 0.004,
                superellipse: 2.8,
              ),
              primaryMat,
            ),
          )..position = vm.Vector3(0, 0.042, 0.024),
        );
        hiltNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.beveledPlate(
                width: 0.010,
                height: 0.088,
                depth: 0.008,
                bevel: 0.002,
              ),
              glowMat,
            ),
          )..position = vm.Vector3(0, 0.044, 0.033),
        );
        // Machined brushed-metallic tsuba / emitter collar
        hiltNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.beveledPlate(
                width: 0.056,
                height: 0.034,
                depth: 0.068,
                bevel: 0.006,
                superellipse: 2.8,
              ),
              secondaryMat,
            ),
          )..position = vm.Vector3(0, -0.040, 0.002),
        );
        // Compact FORWARD-SWEPT machined guard fins hugging the blade root (NO sideways spikes!)
        for (final side in [-1.0, 1.0]) {
          hiltNode.add(
            Node(
              mesh: Mesh(
                SculptedGeometry.beveledPlate(
                  width: 0.010,
                  height: 0.095,
                  depth: 0.032,
                  topWidthScale: 0.65,
                  bevel: 0.003,
                  superellipse: 2.4,
                ),
                titaniumJointMat,
              ),
            )
              ..position = vm.Vector3(side * 0.022, -0.072, 0.004)
              ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), side * 0.10),
          );
        }
        // Dorsal emitter spine shroud extending sleekly along the upper katana base
        hiltNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.beveledPlate(
                width: 0.018,
                height: 0.088,
                depth: 0.022,
                topWidthScale: 0.55,
                bevel: 0.003,
              ),
              secondaryMat,
            ),
          )..position = vm.Vector3(0, -0.076, -0.026),
        );
        // Radiant plasma ignition throat crystal
        hiltNode.add(
          Node(mesh: Mesh(SphereGeometry(radius: 0.019, segments: 14, rings: 10), glowMat))
            ..position = vm.Vector3(0, -0.056, 0.004),
        );
        hiltNode.add(
          Node(mesh: Mesh(SphereGeometry(radius: 0.011, segments: 12, rings: 8), whiteCoreMat))
            ..position = vm.Vector3(0, -0.060, 0.004),
        );

        // 3-Layer Razor Cyber Katana Energy Blade (uniform slim blade -> angled kissaki point!)
        final bladeAuraMat = PhysicallyBasedMaterial()
          ..baseColorFactor = colorToLinearVec4(profile.glowColor, alphaOverride: 0.34)
          ..emissiveFactor = colorToHdrVec4(profile.glowColor, intensity: 1.25)
          ..alphaMode = AlphaMode.blend
          ..metallicFactor = 0.0
          ..roughnessFactor = 0.10;
        final bladeMidMat = PhysicallyBasedMaterial()
          ..baseColorFactor = colorToLinearVec4(profile.glowColor, alphaOverride: 0.84)
          ..emissiveFactor = colorToHdrVec4(profile.glowColor, intensity: 1.58)
          ..alphaMode = AlphaMode.blend
          ..metallicFactor = 0.0
          ..roughnessFactor = 0.08;
        glowMaterials
          ..add(bladeAuraMat)
          ..add(bladeMidMat);

        // Layer 1: Slim luminous plasma aura sheath
        hiltNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.cyberKatanaBlade(
                length: 0.50,
                chord: 0.068,
                thickness: 0.022,
                gentleCurveZ: 0.024,
              ),
              bladeAuraMat,
            ),
          )
            ..position = vm.Vector3(0, -0.048, 0.004)
            ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi),
        );
        // Layer 2: Crisp saturated razor katana laser edge
        hiltNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.cyberKatanaBlade(
                length: 0.485,
                chord: 0.052,
                thickness: 0.014,
                gentleCurveZ: 0.022,
              ),
              bladeMidMat,
            ),
          )
            ..position = vm.Vector3(0, -0.050, 0.004)
            ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi),
        );
        // Layer 3: Blazing pure-white inner plasma katana core
        hiltNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.cyberKatanaBlade(
                length: 0.46,
                chord: 0.026,
                thickness: 0.008,
                gentleCurveZ: 0.020,
              ),
              whiteCoreMat,
            ),
          )
            ..position = vm.Vector3(0, -0.052, 0.004)
            ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi),
        );

      case WeaponStyle.twinGauntlets:
        // Heavy-detail armored kinetic power gauntlet matching the left arm!
        attachCuffedGauntlet(weaponNode, 1.0, powerGauntlet: true);
        weaponNode.add(
          buildStylizedGlovedFist(1.0, armoredKnuckles: true)
            ..position = vm.Vector3(0, -0.242, 0.002),
        );

      case WeaponStyle.railCannon:
        // SLEEK TWIN-RAIL ELECTROMAGNETIC ACCELERATOR CANNON:
        // Crisp cuff collar -> machined dark titanium receiver + glossy cowls + glowing capacitor bays
        // -> twin glossy/titanium accelerator rails + 3 magnetic coil bridges + exposed plasma beam core!
        weaponNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.cuffCollar(
                radiusX: 0.062,
                radiusZ: 0.064,
                height: 0.068,
                topFlare: 1.06,
                grooveDepth: 0.006,
                segments: 26,
              ),
              primaryMat,
            ),
          )..position = vm.Vector3(0, -0.032, 0),
        );
        // Machined dark titanium electromagnetic receiver breech
        weaponNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.loft(
                const [
                  LoftRing(y: -0.228, rx: 0.060, rzFront: 0.070, rzBack: 0.068, superellipse: 2.6, hardEdge: true),
                  LoftRing(y: -0.140, rx: 0.072, rzFront: 0.082, rzBack: 0.080, superellipse: 2.5),
                  LoftRing(y: -0.064, rx: 0.058, rzFront: 0.062, rzBack: 0.062, superellipse: 2.2),
                ],
                segments: 26,
              ),
              darkMachinedMat,
            ),
          ),
        );
        // Glossy sculpted upper & lower receiver cowls
        for (final angle in [0.0, math.pi]) {
          weaponNode.add(
            Node(
              mesh: Mesh(
                SculptedGeometry.armorShell(
                  radiusX: 0.080,
                  radiusZ: 0.088,
                  height: 0.155,
                  thickness: 0.011,
                  arcBottom: math.pi * 0.62,
                  arcMid: math.pi * 0.72,
                  arcTop: math.pi * 0.66,
                  bulgeMid: 0.009,
                  centerRidge: 0.009,
                ),
                primaryMat,
              ),
            )
              ..position = vm.Vector3(0, -0.148, 0)
              ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), angle),
          );
        }
        // Flanking glowing breech power capacitor strips
        for (final side in [-1.0, 1.0]) {
          weaponNode.add(
            Node(
              mesh: Mesh(
                SculptedGeometry.beveledPlate(
                  width: 0.010,
                  height: 0.095,
                  depth: 0.018,
                  bevel: 0.002,
                ),
                glowMat,
              ),
            )..position = vm.Vector3(side * 0.072, -0.148, 0),
          );
        }
        // Twin sculpted upper & lower glossy accelerator rails + dark machined inner guides + muzzle fins
        for (final dir in [-1.0, 1.0]) {
          weaponNode.add(
            Node(
              mesh: Mesh(
                SculptedGeometry.sweptBlade(
                  length: 0.34,
                  rootChord: 0.062,
                  tipChord: 0.022,
                  thickness: 0.028,
                  sweepY: dir * 0.008,
                ),
                primaryMat,
              ),
            )
              ..position = vm.Vector3(0, -0.162, dir * 0.052)
              ..rotation = vm.Quaternion.euler(math.pi / 2, math.pi, 0),
          );
          // Machined dark titanium inner electromagnetic rail guide
          weaponNode.add(
            Node(
              mesh: Mesh(
                SculptedGeometry.beveledPlate(
                  width: 0.028,
                  height: 0.285,
                  depth: 0.012,
                  bevel: 0.002,
                ),
                darkMachinedMat,
              ),
            )..position = vm.Vector3(0, -0.335, dir * 0.034),
          );
          // Contrasting brushed-metallic muzzle stabilizer fin at each rail tip
          weaponNode.add(
            Node(
              mesh: Mesh(
                SculptedGeometry.beveledPlate(
                  width: 0.044,
                  height: 0.052,
                  depth: 0.022,
                  topWidthScale: 0.78,
                  bevel: 0.005,
                  superellipse: 2.6,
                ),
                secondaryMat,
              ),
            )..position = vm.Vector3(0, -0.464, dir * 0.052),
          );
        }
        // 3 Stepped Brushed-Titanium Magnetic Accelerator Coil Bridges clamping the twin rails!
        for (final coilY in [-0.232, -0.324, -0.414]) {
          weaponNode.add(
            Node(
              mesh: Mesh(
                SculptedGeometry.beveledPlate(
                  width: 0.092,
                  height: 0.020,
                  depth: 0.122,
                  bevel: 0.004,
                  superellipse: 2.8,
                ),
                titaniumJointMat,
              ),
            )..position = vm.Vector3(0, coilY, 0),
          );
          // Glowing magnetic induction coil edge + pulsing central plasma node
          weaponNode.add(
            Node(
              mesh: Mesh(
                SculptedGeometry.beveledPlate(
                  width: 0.098,
                  height: 0.007,
                  depth: 0.048,
                  bevel: 0.001,
                ),
                glowMat,
              ),
            )..position = vm.Vector3(0, coilY, 0),
          );
          weaponNode.add(
            Node(mesh: Mesh(SphereGeometry(radius: 0.022, segments: 12, rings: 8), glowMat))
              ..position = vm.Vector3(0, coilY, 0),
          );
        }
        // Central exposed plasma conduit beam (translucent outer sheath + blazing white-hot accelerator rod!)
        final railBeamMat = PhysicallyBasedMaterial()
          ..baseColorFactor = colorToLinearVec4(profile.glowColor, alphaOverride: 0.72)
          ..emissiveFactor = colorToHdrVec4(profile.glowColor, intensity: 1.40)
          ..alphaMode = AlphaMode.blend
          ..metallicFactor = 0.0
          ..roughnessFactor = 0.10;
        glowMaterials.add(railBeamMat);

        weaponNode.add(
          Node(
            mesh: Mesh(
              CylinderGeometry(bottomRadius: 0.019, topRadius: 0.015, height: 0.34, radialSegments: 16),
              railBeamMat,
            ),
          )..position = vm.Vector3(0, -0.350, 0),
        );
        weaponNode.add(
          Node(
            mesh: Mesh(
              CylinderGeometry(bottomRadius: 0.0085, topRadius: 0.007, height: 0.365, radialSegments: 12),
              whiteCoreMat,
            ),
          )..position = vm.Vector3(0, -0.356, 0),
        );
    }

    // =========================================================================
    // 4. COMPACT STYLIZED CYBER BACKPACK & FLOWING CLOTH CAPE / BACK MODULES
    // =========================================================================
    final backModuleNode = Node(
      name: switch (profile.backModule) {
        BackModuleStyle.dataHalo => 'back_halo',
        BackModuleStyle.holoWings => 'back_wings',
        BackModuleStyle.shieldCape => 'back_cape',
        _ => 'back_module',
      },
    )..position = vm.Vector3(0, 0.285, -0.092 * chestDepthScale);
    torsoPivot.add(backModuleNode);

    void attachCompactReferenceBackpack(Node parent, {double scale = 1.0}) {
      // Sleek central cyber saddle housing hugging the upper back
      parent.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.loft(
              [
                LoftRing(y: -0.075 * scale, rx: 0.068 * scale, rzFront: 0.020 * scale, rzBack: 0.036 * scale, superellipse: 2.15),
                LoftRing(y: 0.015 * scale, rx: 0.082 * scale, rzFront: 0.024 * scale, rzBack: 0.044 * scale, superellipse: 2.15),
                LoftRing(y: 0.082 * scale, rx: 0.062 * scale, rzFront: 0.018 * scale, rzBack: 0.030 * scale, superellipse: 2.1),
              ],
              segments: 20,
            ),
            primaryDeepMat,
          ),
        ),
      );
      // Iconic compact tilted twin cylindrical-taper pods (matching the reference side views!)
      for (final side in [-1.0, 1.0]) {
        final pod = Node()
          ..position = vm.Vector3(side * 0.066 * scale, 0.018 * scale, -0.038 * scale)
          ..rotation = vm.Quaternion.euler(0, 0.22, -side * 0.20);
        parent.add(pod);

        pod.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.loft(
                [
                  LoftRing(y: -0.095 * scale, rx: 0.032 * scale, rz: 0.034 * scale, superellipse: 2.08),
                  LoftRing(y: -0.035 * scale, rx: 0.038 * scale, rz: 0.040 * scale, superellipse: 2.08),
                  LoftRing(y: 0.065 * scale, rx: 0.034 * scale, rz: 0.036 * scale, superellipse: 2.08),
                  LoftRing(y: 0.112 * scale, rx: 0.024 * scale, rz: 0.026 * scale, superellipse: 2.05),
                ],
                segments: 20,
              ),
              primaryMat,
            ),
          ),
        );
        // Top cap rim & lower circular thruster accent ring
        pod.add(
          Node(
            mesh: Mesh(
              TorusGeometry(radius: 0.024 * scale, tubeRadius: 0.005 * scale, radialSegments: 16, tubularSegments: 8),
              secondaryMat,
            ),
          )..position = vm.Vector3(0, 0.106 * scale, 0),
        );
        pod.add(
          Node(
            mesh: Mesh(
              TorusGeometry(radius: 0.028 * scale, tubeRadius: 0.006 * scale, radialSegments: 16, tubularSegments: 8),
              secondaryMat,
            ),
          )..position = vm.Vector3(0, -0.092 * scale, 0),
        );
        pod.add(
          Node(mesh: Mesh(SphereGeometry(radius: 0.022 * scale, segments: 12, rings: 8), glowMat))
            ..position = vm.Vector3(0, -0.096 * scale, 0),
        );
      }
    }

    switch (profile.backModule) {
      case BackModuleStyle.none:
        // Neat streamlined low-profile compact cyber backpack
        attachCompactReferenceBackpack(backModuleNode, scale: 0.84);
      case BackModuleStyle.jetThrusters:
        // Iconic compact twin-pod Battle Network backpack with sleek flush beveled stabilizer winglets (NO stray needles!)
        attachCompactReferenceBackpack(backModuleNode, scale: 1.06);
        for (final side in [-1.0, 1.0]) {
          backModuleNode.add(
            Node(
              mesh: Mesh(
                SculptedGeometry.beveledPlate(
                  width: 0.014,
                  height: 0.082,
                  depth: 0.036,
                  topWidthScale: 0.65,
                  topDepthScale: 0.58,
                  bevel: 0.003,
                  superellipse: 2.6,
                ),
                secondaryMat,
              ),
            )
              ..position = vm.Vector3(side * 0.104, 0.022, -0.044)
              ..rotation = vm.Quaternion.euler(0, 0.22, -side * 0.20),
          );
        }
      case BackModuleStyle.holoWings:
        attachCompactReferenceBackpack(backModuleNode, scale: 0.78);
        final wingMat = PhysicallyBasedMaterial()
          ..baseColorFactor = colorToLinearVec4(profile.glowColor, alphaOverride: 0.50)
          ..emissiveFactor = colorToHdrVec4(profile.glowColor, intensity: 0.72)
          ..alphaMode = AlphaMode.blend
          ..metallicFactor = 0.0
          ..roughnessFactor = 0.16;
        glowMaterials.add(wingMat);
        for (final side in [-1.0, 1.0]) {
          backModuleNode.add(
            Node(
              mesh: Mesh(
                SculptedGeometry.sweptBlade(
                  length: 0.56,
                  rootChord: 0.14,
                  tipChord: 0.024,
                  thickness: 0.018,
                  sweepZ: -0.12,
                ),
                wingMat,
              ),
            )
              ..position = vm.Vector3(side * 0.065, 0.055, -0.04)
              ..rotation = vm.Quaternion.euler(side * 0.24, -0.10, -side * 1.16),
          );
          backModuleNode.add(
            Node(
              mesh: Mesh(
                SculptedGeometry.sweptBlade(
                  length: 0.38,
                  rootChord: 0.10,
                  tipChord: 0.016,
                  thickness: 0.014,
                  sweepZ: -0.08,
                ),
                wingMat,
              ),
            )
              ..position = vm.Vector3(side * 0.058, -0.032, -0.04)
              ..rotation = vm.Quaternion.euler(side * 0.18, -0.08, -side * 1.46),
          );
        }
      case BackModuleStyle.dataHalo:
        backModuleNode.position = vm.Vector3(0, 0.35, -0.18);
        backModuleNode.add(
          Node(
            mesh: Mesh(
              TorusGeometry(radius: 0.32, tubeRadius: 0.015, radialSegments: 32, tubularSegments: 12),
              secondaryMat,
            ),
          )..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi / 2),
        );
        backModuleNode.add(
          Node(
            mesh: Mesh(
              TorusGeometry(radius: 0.28, tubeRadius: 0.010, radialSegments: 28, tubularSegments: 10),
              glowMat,
            ),
          )..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi / 2),
        );
        for (var i = 0; i < 4; i++) {
          final a = i * math.pi / 2;
          backModuleNode.add(
            Node(mesh: Mesh(IcosphereGeometry(radius: 0.038, subdivisions: 0), accentCeramicMat))
              ..position = vm.Vector3(math.cos(a) * 0.32, math.sin(a) * 0.32, 0),
          );
        }
      case BackModuleStyle.shieldCape:
        // Anchor flush at the upper shoulder/scapula line so the cape hugs the shoulders with ZERO gap & ZERO back poke-through!
        backModuleNode.position = vm.Vector3(0, 0.382, -0.084 * chestDepthScale);
        // Matte woven fabric PBR material (zero clearcoat, authentic cloth shading!)
        final capeFabricMat = PhysicallyBasedMaterial()
          ..baseColorFactor = colorToLinearVec4(profile.primaryColor)
          ..metallicFactor = 0.02
          ..roughnessFactor = 0.82
          ..clearcoat = 0.0;
        armorMaterials.add(capeFabricMat);

        // High-resolution double-sided draped cloth cape with DEEP dramatic vertical pleats (2x wave depth!)
        backModuleNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.drapedCape(
                length: 0.84,
                topRadiusX: 0.148 * torsoScaleX,
                bottomRadiusX: 0.35,
                topArc: math.pi * 0.86,
                bottomArc: math.pi * 0.64,
                topWrapDepth: 0.096,
                bottomWrapDepth: 0.105,
                backFlare: 0.22,
                foldDepth: 0.064,
                thickness: 0.007,
                widthSegments: 32,
                heightSegments: 18,
              ),
              capeFabricMat,
            ),
          ),
        );
        // Subtle stitched metallic accent hem trim following the exact pleated scalloped bottom edge!
        backModuleNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.drapedCapeHemTrim(
                length: 0.84,
                bandHeight: 0.028,
                topRadiusX: 0.148 * torsoScaleX,
                bottomRadiusX: 0.35,
                topArc: math.pi * 0.86,
                bottomArc: math.pi * 0.64,
                topWrapDepth: 0.096,
                bottomWrapDepth: 0.105,
                backFlare: 0.22,
                foldDepth: 0.064,
                thickness: 0.011,
                widthSegments: 32,
              ),
              secondaryMat,
            ),
          ),
        );
        // Contoured metallic mantle collar clasp hugging the neckline & upper shoulders cleanly
        backModuleNode.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.curvedBand(
                radiusX: 0.120 * torsoScaleX,
                radiusZ: 0.094 * chestDepthScale,
                height: 0.028,
                thickness: 0.009,
                arcRadians: math.pi * 1.18,
                yCurveBow: -0.008,
                segments: 20,
              ),
              secondaryMat,
            ),
          )
            ..position = vm.Vector3(0, 0.012, 0.082 * chestDepthScale)
            ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), math.pi),
        );
    }

    // =========================================================================
    // 5. ANATOMICAL HUMANOID LEGS, OUTER STRIPES & SCULPTED ATHLETIC CYBER BOOTS
    // =========================================================================
    ({Node hip, Node knee}) buildLeg(String name, double side) {
      final hip = Node(name: name)..position = vm.Vector3(side * 0.080, 0.785, -0.004);

      // Seamless sculpted anatomical thigh (blends smoothly up into pelvis -> quad sweep -> slender knee!)
      hip.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.loft(
              [
                const LoftRing(y: -0.340, rx: 0.044, rzFront: 0.050, rzBack: 0.045, zOffset: 0.004, superellipse: 2.04),
                const LoftRing(y: -0.265, rx: 0.049, rzFront: 0.056, rzBack: 0.050, zOffset: 0.006, superellipse: 2.04),
                LoftRing(y: -0.155, rx: 0.058, rzFront: 0.068, rzBack: 0.062, xOffset: side * 0.002, zOffset: 0.006, superellipse: 2.04, frontRidge: 0.006),
                LoftRing(y: -0.040, rx: 0.065, rzFront: 0.074, rzBack: 0.078, xOffset: side * 0.002, zOffset: -0.002, superellipse: 2.04),
                LoftRing(y: 0.046, rx: 0.064, rzFront: 0.074, rzBack: 0.078, xOffset: -side * 0.004, zOffset: -0.004, superellipse: 2.04),
              ],
              segments: 26,
            ),
            carbonUndersuitMat,
          ),
        ),
      );

      // Crisp glowing/cyan OUTER LEG STRIPE following the exact thigh curve into the boot cuff!
      hip.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.contourStrip(
              [
                const ContourStripRing(y: -0.335, rx: 0.045, rzFront: 0.051, rzBack: 0.046, zOffset: 0.004, arcWidth: 0.34),
                const ContourStripRing(y: -0.265, rx: 0.050, rzFront: 0.057, rzBack: 0.051, zOffset: 0.006, arcWidth: 0.35),
                ContourStripRing(y: -0.155, rx: 0.059, rzFront: 0.069, rzBack: 0.063, xOffset: side * 0.002, zOffset: 0.006, arcWidth: 0.36),
                ContourStripRing(y: -0.040, rx: 0.065, rzFront: 0.073, rzBack: 0.077, xOffset: side * 0.004, zOffset: -0.002, arcWidth: 0.36),
                ContourStripRing(y: 0.020, rx: 0.061, rzFront: 0.068, rzBack: 0.074, xOffset: side * 0.002, zOffset: -0.003, arcWidth: 0.32),
              ],
              centerAngle: side * math.pi * 0.5,
              thickness: 0.005,
              proudOffset: 0.0035,
              arcSegments: 6,
            ),
            suitStripeMat,
          ),
        ),
      );

      // Seamless rounded knee joint
      hip.add(
        Node(mesh: Mesh(SphereGeometry(radius: 0.044, segments: 16, rings: 12), carbonUndersuitMat))
          ..position = vm.Vector3(0, -0.335, 0.004),
      );

      // Articulated knee pivot parenting the continuous sculpted athletic cyber boot
      final knee = Node(name: '${name}_knee')..position = vm.Vector3(0, -0.335, 0.004);
      hip.add(knee);

      // Crisp chamfered flat-walled DOUBLE BOOT CUFF COLLAR right below the knee (NO puffy donut!)
      knee.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.cuffCollar(
              radiusX: 0.072,
              radiusZ: 0.076,
              height: 0.084,
              topFlare: 1.07,
              grooveDepth: 0.007,
              segments: 28,
            ),
            primaryMat,
          ),
        )..position = vm.Vector3(0, -0.048, -0.002),
      );

      // CONTINUOUS SCULPTED ATHLETIC CYBER BOOT:
      // Flows seamlessly from knee-cuff -> curved calf -> slender ankle & Achilles -> sloping vamp/instep -> rounded toe box & heel!
      knee.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.loft(
              const [
                // Shoe upper welt (meets dark contoured rubber outsole cleanly at y = -0.432)
                LoftRing(y: -0.432, rx: 0.064, rzFront: 0.138, rzBack: 0.068, zOffset: 0.032, superellipse: 2.18, hardEdge: true),
                // Rounded sculpted athletic toe box & side quarters
                LoftRing(y: -0.410, rx: 0.064, rzFront: 0.134, rzBack: 0.070, zOffset: 0.030, superellipse: 2.10, frontRidge: 0.008),
                // Smooth sloping shoe vamp/instep & contoured heel counter
                LoftRing(y: -0.386, rx: 0.058, rzFront: 0.112, rzBack: 0.066, zOffset: 0.022, superellipse: 2.08, tiltZ: -0.012),
                // Instep arch curve transitioning smoothly into the narrow ankle
                LoftRing(y: -0.358, rx: 0.050, rzFront: 0.072, rzBack: 0.058, zOffset: 0.010, superellipse: 2.06, tiltZ: -0.010),
                // Slender sculpted ankle & rear Achilles curve!
                LoftRing(y: -0.318, rx: 0.046, rzFront: 0.052, rzBack: 0.050, zOffset: 0.002, superellipse: 2.05),
                // Tapered lower calf
                LoftRing(y: -0.242, rx: 0.056, rzFront: 0.058, rzBack: 0.066, zOffset: -0.006, superellipse: 2.06, frontRidge: 0.005),
                // Sculpted curved calf muscle & clean front shin
                LoftRing(y: -0.155, rx: 0.066, rzFront: 0.066, rzBack: 0.080, zOffset: -0.008, superellipse: 2.08, frontRidge: 0.006),
                // Upper shaft seated seamlessly inside the crisp double boot cuff
                LoftRing(y: -0.086, rx: 0.068, rzFront: 0.072, rzBack: 0.074, zOffset: -0.002, superellipse: 2.08),
              ],
              segments: 30,
            ),
            primaryMat,
          ),
        ),
      );

      // Contrasting recessed rectangular tech panel nestled flush on the front-outer shin
      knee.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.038,
              height: 0.058,
              depth: 0.010,
              bevel: 0.003,
              superellipse: 3.4,
            ),
            primaryDeepMat,
          ),
        )
          ..position = vm.Vector3(side * 0.030, -0.152, 0.056)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), side * 0.48),
      );

      // Subtle machined brushed-titanium outer ankle pivot disc for realistic engineered boot detail
      knee.add(
        Node(
          mesh: Mesh(
            CylinderGeometry(bottomRadius: 0.015, topRadius: 0.014, height: 0.008, radialSegments: 16),
            titaniumJointMat,
          ),
        )
          ..position = vm.Vector3(side * 0.047, -0.332, 0.002)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), -side * math.pi / 2),
      );

      // Distinct dark contoured ATHLETIC RUBBER OUTSOLE with forefoot pad, recessed midfoot arch & heel block!
      // Bottom touches floor cleanly at y = -0.450 (world y = 0.785 - 0.335 - 0.450 = 0.000!)
      final outsoleMat = PhysicallyBasedMaterial()
        ..baseColorFactor = colorToLinearVec4(const Color(0xFF141828))
        ..metallicFactor = 0.06
        ..roughnessFactor = 0.72;
      // Forefoot outsole pad with subtle upward athletic toe-spring
      knee.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.loft(
              const [
                LoftRing(y: -0.450, rx: 0.064, rzFront: 0.084, rzBack: 0.064, zOffset: 0.086, superellipse: 2.25, tiltZ: 0.006, hardEdge: true),
                LoftRing(y: -0.431, rx: 0.065, rzFront: 0.086, rzBack: 0.066, zOffset: 0.086, superellipse: 2.22),
              ],
              segments: 24,
            ),
            outsoleMat,
          ),
        ),
      );
      // Recessed midfoot arch bridge (creates authentic athletic sneaker sole silhouette!)
      knee.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.104,
              height: 0.014,
              depth: 0.068,
              bevel: 0.003,
              superellipse: 2.4,
            ),
            outsoleMat,
          ),
        )..position = vm.Vector3(0, -0.437, 0.024),
      );
      // Defined contoured heel outsole block (rear edge flush at z = -0.040 with heel counter!)
      knee.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.loft(
              const [
                LoftRing(y: -0.450, rx: 0.058, rzFront: 0.042, rzBack: 0.046, zOffset: 0.008, superellipse: 2.25, hardEdge: true),
                LoftRing(y: -0.431, rx: 0.060, rzFront: 0.044, rzBack: 0.048, zOffset: 0.008, superellipse: 2.22),
              ],
              segments: 22,
            ),
            outsoleMat,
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
      mesh: Mesh(IcosphereGeometry(radius: 0.96, subdivisions: 2), barrierMat),
    )
      ..position = vm.Vector3(0, 0.90, 0)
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
      ..position = vm.Vector3(0, -0.388, 0)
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
