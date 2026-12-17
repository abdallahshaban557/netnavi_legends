import 'dart:math' as math;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_scene/scene.dart';
import 'package:material_ui/material_ui.dart' hide Material;
import 'package:vector_math/vector_math.dart' as vm;
import 'package:netnavi_legends/models/assistant_models.dart';
import 'package:netnavi_legends/models/navi_models.dart';
import 'package:netnavi_legends/scene/navi_model_assets.dart';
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
    required this.rightHandNode,
    required this.busterMorphNode,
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
    this.blenderClips,
    this.extraRightHandNodes = const [],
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
  final Node rightHandNode;
  final Node busterMorphNode;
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
  final Map<String, AnimationClip>? blenderClips;
  final List<Node> extraRightHandNodes;

  bool get usesBlenderAnimations => blenderClips != null && blenderClips!.isNotEmpty;

  // Blender NLA clip trigger tracking so one-shots replay cleanly on each action
  bool _wasDefeated = false;
  bool _wasSwordSwing = false;
  bool _wasBusterRecoil = false;
  bool _wasHitFlash = false;
  String? _activeBlenderClip;

  /// Smoothly crossfades between the Blender NLA Actions bundled in
  /// `assets/models/aero_netnavi.glb` (`Idle`, `CombatStance`, `MoveDash`,
  /// `BusterAim`, `BusterMove`, `BusterRecoil`, `SwordSlash`, `HitRecoil`,
  /// `Victory`, `Defeat`).
  void _updateBlenderClips({
    required double safeDt,
    required bool inCombat,
    required bool defeated,
    required double busterRecoil,
    required double swordSwing,
    required double hitFlash,
    required double chargeRatio,
    required bool hasChipOverlay,
    required double moveIntensity,
    required NaviEmote emote,
    required double emoteTimer,
  }) {
    final clips = blenderClips;
    if (clips == null || clips.isEmpty) return;

    final isSword = swordSwing > 0.04;
    final isRecoil = busterRecoil > 0.14;
    final isHit = hitFlash > 0.22;

    String desired;
    double blendSpeed = 10.0;
    if (defeated) {
      desired = 'Defeat';
      blendSpeed = 14.0;
      if (!_wasDefeated) {
        clips['Defeat']?.replay();
      }
    } else if (emote == NaviEmote.celebrate && emoteTimer > 0) {
      desired = 'Victory';
      blendSpeed = 9.0;
    } else if (isSword && clips.containsKey('SwordSlash')) {
      desired = 'SwordSlash';
      blendSpeed = 24.0;
      if (!_wasSwordSwing) {
        clips['SwordSlash']?.replay();
      }
    } else if (isHit && clips.containsKey('HitRecoil')) {
      desired = 'HitRecoil';
      blendSpeed = 22.0;
      if (!_wasHitFlash) {
        clips['HitRecoil']?.replay();
      }
    } else if (isRecoil && clips.containsKey('BusterRecoil')) {
      desired = 'BusterRecoil';
      blendSpeed = 24.0;
      if (!_wasBusterRecoil) {
        clips['BusterRecoil']?.replay();
      }
    } else if (inCombat &&
        (chargeRatio > 0.03 || hasChipOverlay || busterRecoil > 0.01) &&
        moveIntensity > 0.14 &&
        clips.containsKey('BusterMove')) {
      desired = 'BusterMove';
      blendSpeed = 20.0;
    } else if (inCombat &&
        (chargeRatio > 0.03 || hasChipOverlay || busterRecoil > 0.01) &&
        clips.containsKey('BusterAim')) {
      desired = 'BusterAim';
      blendSpeed = 18.0;
    } else if (!inCombat &&
        emote == NaviEmote.charge &&
        emoteTimer > 0 &&
        clips.containsKey('BusterAim')) {
      desired = 'BusterAim';
      blendSpeed = 14.0;
    } else if (inCombat && moveIntensity > 0.24 && clips.containsKey('MoveDash')) {
      desired = 'MoveDash';
      blendSpeed = 15.0;
    } else if (inCombat && clips.containsKey('CombatStance')) {
      desired = 'CombatStance';
      blendSpeed = 11.0;
    } else {
      desired = clips.containsKey('Idle') ? 'Idle' : clips.keys.first;
      blendSpeed = 9.0;
    }

    _wasDefeated = defeated;
    _wasSwordSwing = isSword;
    _wasBusterRecoil = isRecoil;
    _wasHitFlash = isHit;

    // Ensure desired clip is playing when switched into
    final targetClip = clips[desired];
    if (targetClip != null && _activeBlenderClip != desired) {
      if (targetClip.loop) {
        targetClip.play();
      } else if (!targetClip.playing) {
        targetClip.replay();
      }
      _activeBlenderClip = desired;
    }

    // Smooth exponential weight crossfade across all Blender NLA clips
    final alpha = 1.0 - math.exp(-blendSpeed * safeDt);
    for (final entry in clips.entries) {
      final clip = entry.value;
      final goal = entry.key == desired ? 1.0 : 0.0;
      final next = clip.weight + (goal - clip.weight) * alpha;
      if (goal == 0.0 && next < 0.006) {
        clip.weight = 0.0;
        if (clip.playing) clip.pause();
      } else {
        clip.weight = next.clamp(0.0, 1.0);
        if (goal > 0.0 && clip.loop && !clip.playing) {
          clip.play();
        }
      }
    }
  }

  void _setRightHandVisible(bool visible) {
    rightHandNode.visible = visible;
    for (final extra in extraRightHandNodes) {
      extra.visible = visible;
    }
  }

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
      _setRightHandVisible(true);
      busterMorphNode.visible = false;
      focusRingA.visible = false;
      focusRingB.visible = false;
      baseRingNode.rotation = vm.Quaternion.identity();

      if (usesBlenderAnimations) {
        _updateBlenderClips(
          safeDt: safeDt,
          inCombat: inCombat,
          defeated: true,
          busterRecoil: 0.0,
          swordSwing: 0.0,
          hitFlash: 0.0,
          chargeRatio: 0.0,
          hasChipOverlay: false,
          moveIntensity: 0.0,
          emote: emote,
          emoteTimer: emoteTimer,
        );
      }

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

        if (!usesBlenderAnimations) {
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
        }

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
      if (!usesBlenderAnimations) {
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
      }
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

    final hasChipOverlay = weaponNode.children.length > 2;
    if (usesBlenderAnimations) {
      final speedMag = math.sqrt(
        localVelForward * localVelForward + localVelLateral * localVelLateral,
      );
      final moveIntensity = math.max(moveDash.clamp(0.0, 1.0), (speedMag / 5.0).clamp(0.0, 1.0));
      _updateBlenderClips(
        safeDt: safeDt,
        inCombat: inCombat,
        defeated: false,
        busterRecoil: busterRecoil,
        swordSwing: swordSwing,
        hitFlash: hitFlash,
        chargeRatio: chargeRatio,
        hasChipOverlay: hasChipOverlay,
        moveIntensity: moveIntensity,
        emote: emote,
        emoteTimer: emoteTimer,
      );
      // Subtle root squash/hop & velocity-scaled dash tilt on bodyPivot while Blender bones drive all joints!
      final isAiming = inCombat && (chargeRatio > 0.03 || hasChipOverlay || busterRecoil > 0.01);
      final squashY = 1.0 - landSquash.clamp(0.0, 1.0) * (isAiming ? 0.04 : 0.08);
      final squashXZ = 1.0 + landSquash.clamp(0.0, 1.0) * (isAiming ? 0.02 : 0.04);
      bodyPivot.position = vm.Vector3(0.0, celebrateHop, 0.0);
      bodyPivot.scale = vm.Vector3(squashXZ, squashY, squashXZ);
      final dashRollScale = isAiming ? 0.035 : 0.085;
      final dashRoll = inCombat
          ? (-dashLateral.clamp(-1.0, 1.0) * dashRollScale * moveIntensity)
          : 0.0;
      bodyPivot.rotation = vm.Quaternion.euler(0.0, 0.0, dashRoll);
    } else {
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
    }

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

    // Dynamic Mega Buster morph: symmetrical gloved hands at rest; morphs into the
    // Mega Buster only while firing or charging the Buster (and not overridden by a
    // Battle Chip weapon overlay attached to weaponNode).
    final showBuster = !hasChipOverlay &&
        ((inCombat && (busterRecoil > 0.01 || chargeRatio > 0.04)) ||
            (!inCombat && emote == NaviEmote.charge && emoteTimer > 0));
    _setRightHandVisible(!showBuster && !hasChipOverlay);
    busterMorphNode.visible = showBuster;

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
  static final Geometry _sharedBaseRingGeo =
      TorusGeometry(radius: 0.42, tubeRadius: 0.014, radialSegments: 28, tubularSegments: 8);
  static final Geometry _sharedBarrierGeo = IcosphereGeometry(radius: 0.96, subdivisions: 2);
  static final Geometry _sharedChargeShellGeo =
      TorusGeometry(radius: 0.44, tubeRadius: 0.022, radialSegments: 24, tubularSegments: 8);
  static final Geometry _sharedMuzzleOrbGeo = SphereGeometry(radius: 0.11, segments: 14, rings: 10);
  static final Geometry _sharedMuzzleRingGeo =
      TorusGeometry(radius: 0.145, tubeRadius: 0.013, radialSegments: 18, tubularSegments: 8);
  static final Geometry _sharedStreakGeo = CapsuleGeometry(radius: 0.012, height: 0.18, radialSegments: 6);
  static final Geometry _sharedFocusRingAGeo =
      TorusGeometry(radius: 0.86, tubeRadius: 0.018, radialSegments: 24, tubularSegments: 8);
  static final Geometry _sharedFocusRingBGeo =
      TorusGeometry(radius: 0.72, tubeRadius: 0.015, radialSegments: 24, tubularSegments: 8);

  static Color _scaleColor(Color c, double factor) {
    return Color.from(
      alpha: c.a,
      red: (c.r * factor).clamp(0.0, 1.0),
      green: (c.g * factor).clamp(0.0, 1.0),
      blue: (c.b * factor).clamp(0.0, 1.0),
    );
  }

  static vm.Matrix4 _compose({
    vm.Vector3? position,
    vm.Quaternion? rotation,
    vm.Vector3? scale,
  }) =>
      vm.Matrix4.compose(
        position ?? vm.Vector3.zero(),
        rotation ?? vm.Quaternion.identity(),
        scale ?? vm.Vector3.all(1.0),
      );

  static NaviRig build(NetNaviProfile profile) {
    if (NaviModelAssets.isLoaded) {
      return _buildFromBlenderBase(profile);
    }
    return _buildProceduralFallback(profile);
  }

  /// Builds an articulated [NaviRig] using our sculpted 14-limb Blender base
  /// model (`assets/models/aero_netnavi.glb`), dynamically reskinned to
  /// [profile]'s palette, chassis proportions, helmet crests, and back module.
  static NaviRig _buildFromBlenderBase(NetNaviProfile profile) {
    final isClassicAero = profile.id == 'starter_aero' ||
        (profile.primaryColorValue == 0xFF2092F4 &&
            profile.secondaryColorValue == 0xFFFFB800 &&
            profile.glowColorValue == 0xFF00F0D0);

    final armorBaseColor = profile.primaryColor;
    final secondaryBaseColor = profile.secondaryColor;
    final stripeBaseColor =
        Color.lerp(profile.glowColor, Colors.white, 0.16) ?? profile.glowColor;
    final coreBaseColor = profile.glowColor;

    // Blender (`netnavi_asset_inventory.blend`, calibrated to Khronos PBR Neutral + Studio IBL)
    // is the visual & PBR material source of truth:
    //   - `FaceSkin`, `EyeMaterial`, `UndersuitNavy`, `BootSole`, and hardware trims use
    //     Blender's exported GLB materials directly with zero hardcoded Dart overrides.
    //   - For `Aero.EXE`, armor/trim/emblem materials clone Blender's exact color, roughness,
    //     metallic, specular, and emission 1:1 (isolated per instance for hit-flash).
    //   - For reskinned Navis (`Crimson.EXE`, `Phantom.EXE`, custom), armor/trim/cape/wings
    //     inherit Blender's authored roughness/metallic/specular finish and only tint color.
    final armorMaterials = <PhysicallyBasedMaterial>[];
    final glowMaterials = <PhysicallyBasedMaterial>[];

    PhysicallyBasedMaterial? primaryMat;
    PhysicallyBasedMaterial? primaryDeepMat;
    PhysicallyBasedMaterial? secondaryMat;
    PhysicallyBasedMaterial? suitStripeMat;
    PhysicallyBasedMaterial? glowCoreMat;
    PhysicallyBasedMaterial? capeFabricMat;
    PhysicallyBasedMaterial? glowMat;
    PhysicallyBasedMaterial? wingMat;

    PhysicallyBasedMaterial cloneFromBlender(
      Material original, {
      Color? tintBase,
      double? tintAlpha,
      Color? tintEmissive,
      double? emissiveIntensity,
      bool trackArmorFlash = false,
      bool trackGlowPulse = false,
    }) {
      final src = original is PhysicallyBasedMaterial ? original : null;
      final mat = PhysicallyBasedMaterial(
        baseColorTexture: src?.baseColorTexture,
        metallicRoughnessTexture: src?.metallicRoughnessTexture,
        normalTexture: src?.normalTexture,
        occlusionTexture: src?.occlusionTexture,
        emissiveTexture: src?.emissiveTexture,
      )
        ..baseColorFactor = tintBase != null
            ? colorToLinearVec4(tintBase, alphaOverride: tintAlpha)
            : (src?.baseColorFactor.clone() ?? vm.Vector4(1, 1, 1, 1))
        ..metallicFactor = src?.metallicFactor ?? 0.08
        ..roughnessFactor = src?.roughnessFactor ?? 0.44
        ..specular = src?.specular ?? 0.28
        ..clearcoat = src?.clearcoat ?? 0.0
        ..alphaMode = src?.alphaMode ?? AlphaMode.opaque
        ..emissiveFactor = tintEmissive != null
            ? colorToHdrVec4(tintEmissive, intensity: emissiveIntensity ?? 0.80)
            : (src?.emissiveFactor.clone() ?? vm.Vector4(0, 0, 0, 1));
      if (trackArmorFlash) armorMaterials.add(mat);
      if (trackGlowPulse) glowMaterials.add(mat);
      return mat;
    }

    Material reskin(String matName, Material original) {
      // Base & accessory armor materials — inherit Blender finish 1:1!
      if (matName.startsWith('PrimaryArmor') ||
          matName.startsWith('Inv_CobaltArmor') ||
          matName.startsWith('Inv_CrimsonArmor') ||
          matName.startsWith('Inv_VioletArmor')) {
        return primaryMat ??= cloneFromBlender(
          original,
          tintBase: isClassicAero ? null : armorBaseColor,
          trackArmorFlash: true,
        );
      }
      if (matName.startsWith('PrimaryDeep') ||
          matName.startsWith('Inv_CobaltDeep') ||
          matName.startsWith('Inv_CrimsonDeep') ||
          matName.startsWith('Inv_VioletDeep')) {
        return primaryDeepMat ??= cloneFromBlender(
          original,
          tintBase: isClassicAero ? null : _scaleColor(armorBaseColor, 0.44),
          trackArmorFlash: true,
        );
      }
      if (matName.startsWith('SecondaryTrim') ||
          matName.startsWith('Inv_GoldTrim') ||
          matName.startsWith('Inv_ChromeSilver')) {
        return secondaryMat ??= cloneFromBlender(
          original,
          tintBase: isClassicAero ? null : secondaryBaseColor,
          tintEmissive: isClassicAero ? null : secondaryBaseColor,
          emissiveIntensity: 0.08,
          trackArmorFlash: true,
        );
      }
      if (matName.startsWith('SuitStripe') || matName.startsWith('Inv_AquaTrim')) {
        return suitStripeMat ??= cloneFromBlender(
          original,
          tintBase: isClassicAero ? null : stripeBaseColor,
          tintEmissive: isClassicAero ? null : stripeBaseColor,
          emissiveIntensity: 0.14,
        );
      }
      if (matName.startsWith('GlowCore') || matName.startsWith('Inv_RubyCore')) {
        return glowCoreMat ??= cloneFromBlender(
          original,
          tintBase: isClassicAero ? null : coreBaseColor,
          tintEmissive: isClassicAero ? null : coreBaseColor,
          emissiveIntensity: 0.36,
        );
      }
      if (matName.startsWith('Inv_CapeRed')) {
        return capeFabricMat ??= cloneFromBlender(
          original,
          tintBase: armorBaseColor,
          trackArmorFlash: true,
        );
      }
      if (matName.startsWith('Inv_CyanGlow') ||
          matName.startsWith('Inv_GoldGlow') ||
          matName.startsWith('Inv_MintGlow')) {
        return glowMat ??= cloneFromBlender(
          original,
          tintBase: profile.glowColor,
          tintEmissive: profile.glowColor,
          emissiveIntensity: 0.80,
          trackGlowPulse: true,
        );
      }
      if (matName.startsWith('Inv_CyanAura') || matName.startsWith('Inv_MintAura')) {
        return wingMat ??= cloneFromBlender(
          original,
          tintBase: profile.glowColor,
          tintAlpha: 0.50,
          tintEmissive: profile.glowColor,
          emissiveIntensity: 0.72,
        )..alphaMode = AlphaMode.blend;
      }
      // FaceSkin, EyeMaterial, UndersuitNavy, BootSole, Inv_Gunmetal, Inv_BrushedTitanium,
      // Inv_PearlWhite, Inv_WhiteHot: use Blender's exact exported GLB materials untouched!
      return original;
    }

    // Fallback materials used only if an optional Blender accessory pack is unavailable
    final fallbackGlowMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(profile.glowColor)
      ..metallicFactor = 0.04
      ..roughnessFactor = 0.18
      ..emissiveFactor = colorToHdrVec4(profile.glowColor, intensity: 0.80);
    glowMaterials.add(fallbackGlowMat);

    final fallbackPrimaryMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(armorBaseColor)
      ..metallicFactor = 0.08
      ..roughnessFactor = 0.44;
    final fallbackSecondaryMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(secondaryBaseColor)
      ..metallicFactor = 0.14
      ..roughnessFactor = 0.34;
    final fallbackDarkMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF252D40))
      ..metallicFactor = 0.78
      ..roughnessFactor = 0.28;
    final fallbackTitaniumMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFFD6E2F0))
      ..metallicFactor = 0.82
      ..roughnessFactor = 0.22;
    final fallbackWhiteMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFFFFFFFF))
      ..metallicFactor = 0.0
      ..roughnessFactor = 0.10
      ..emissiveFactor = colorToHdrVec4(const Color(0xFFFFFFFF), intensity: 1.35);
    final fallbackAccentMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFFF2F7FF))
      ..metallicFactor = 0.16
      ..roughnessFactor = 0.34;
    final fallbackDeepMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(_scaleColor(armorBaseColor, 0.44))
      ..metallicFactor = 0.10
      ..roughnessFactor = 0.44;
    final fallbackUndersuitMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF121030))
      ..metallicFactor = 0.0
      ..roughnessFactor = 0.86;
    final fallbackCapeMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(armorBaseColor)
      ..metallicFactor = 0.02
      ..roughnessFactor = 0.84;
    final fallbackWingMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(profile.glowColor, alphaOverride: 0.50)
      ..emissiveFactor = colorToHdrVec4(profile.glowColor, intensity: 0.72)
      ..alphaMode = AlphaMode.blend
      ..metallicFactor = 0.0
      ..roughnessFactor = 0.16;

    final torsoScaleX = switch (profile.chassis) {
      ChassisStyle.aegis => 1.10,
      ChassisStyle.phantom => 0.93,
      ChassisStyle.striker => 1.0,
      ChassisStyle.techCore => 1.04,
    };
    final chestDepthScale = switch (profile.chassis) {
      ChassisStyle.aegis => 1.08,
      ChassisStyle.phantom => 0.94,
      ChassisStyle.striker => 1.0,
      ChassisStyle.techCore => 1.05,
    };

    final root = Node(name: 'navi_${profile.id}');
    final bodyPivot = Node(name: 'body_pivot');
    root.add(bodyPivot);

    final baseRingNode = Node(
      name: 'base_ring',
      mesh: Mesh(_sharedBaseRingGeo, fallbackGlowMat),
    )..position = vm.Vector3(0, 0.016, 0);
    root.add(baseRingNode);

    // -------------------------------------------------------------------------
    // FULL RIGGED & ANIMATED BLENDER NLA PATH (`assets/models/aero_netnavi.glb`)
    // -------------------------------------------------------------------------
    if (NaviModelAssets.hasAnimatedBase) {
      final animatedRoot = NaviModelAssets.cloneAnimatedBase(reskin: reskin);
      if (animatedRoot != null) {
        final flipY180 = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), math.pi);
        final flipRoot = Node(name: 'blender_rig_flip')..rotation = flipY180;
        flipRoot.add(animatedRoot);
        bodyPivot.add(flipRoot);

        final partTorso = animatedRoot.getChildByName('Part_Torso');
        if (partTorso != null) {
          partTorso.scale = vm.Vector3(torsoScaleX, 1.0, chestDepthScale);
        }

        // Socket_Helmet -> helmet crest/visor overlays from `navi_accessories.glb`
        final socketHelmet =
            animatedRoot.getChildByName('Socket_Helmet') ??
            animatedRoot.getChildByName('Head') ??
            animatedRoot;
        final helmetSocketFlip = Node(name: 'helmet_socket_flip')..rotation = flipY180;
        socketHelmet.add(helmetSocketFlip);
        final headNode = Node(name: 'head');
        helmetSocketFlip.add(headNode);
        if (profile.helmet != HelmetStyle.aeroFin) {
          final accHelmetName = switch (profile.helmet) {
            HelmetStyle.aeroFin => null,
            HelmetStyle.samuraiCrest => 'Acc_Helmet_BladeCrest',
            HelmetStyle.cyberVisor => 'Acc_Helmet_CyberVisor',
            HelmetStyle.valkyrieCrown => 'Acc_Helmet_Valkyrie',
            HelmetStyle.stealthHood => 'Acc_Helmet_StealthCowl',
          };
          final accNode = accHelmetName != null
              ? NaviModelAssets.clonePart(accHelmetName, reskin: reskin)
              : null;
          if (accNode != null) {
            headNode.add(accNode);
          }
        }

        // Socket_Back -> swap built-in jetpack for selected BackModuleStyle
        final partBackJetpack = animatedRoot.getChildByName('Part_BackJetpack');
        if (partBackJetpack != null) {
          partBackJetpack.visible = profile.backModule == BackModuleStyle.jetThrusters;
        }
        final socketBack =
            animatedRoot.getChildByName('Socket_Back') ??
            animatedRoot.getChildByName('Chest') ??
            animatedRoot;
        final backSocketFlip = Node(name: 'back_socket_flip')..rotation = flipY180;
        socketBack.add(backSocketFlip);
        final backModuleNode = Node(
          name: switch (profile.backModule) {
            BackModuleStyle.dataHalo => 'back_halo',
            BackModuleStyle.holoWings => 'back_wings',
            BackModuleStyle.shieldCape => 'back_cape',
            _ => 'back_module',
          },
        );
        backSocketFlip.add(backModuleNode);
        switch (profile.backModule) {
          case BackModuleStyle.none:
            final streamlined = NaviModelAssets.clonePart('Acc_Back_Streamlined', reskin: reskin);
            if (streamlined != null) backModuleNode.add(streamlined);
          case BackModuleStyle.jetThrusters:
            break; // Uses `Part_BackJetpack` already rigged directly on `Chest`!
          case BackModuleStyle.holoWings:
            final wings = NaviModelAssets.clonePart('Acc_Back_HoloWings', reskin: reskin);
            if (wings != null) backModuleNode.add(wings);
          case BackModuleStyle.dataHalo:
            final halo = NaviModelAssets.clonePart('Acc_Back_DataHalo', reskin: reskin);
            if (halo != null) backModuleNode.add(halo);
          case BackModuleStyle.shieldCape:
            final cape = NaviModelAssets.clonePart('Acc_Back_AegisMantle', reskin: reskin);
            if (cape != null) {
              cape.scale = vm.Vector3(torsoScaleX, 1.0, chestDepthScale);
              backModuleNode.add(cape);
            }
        }

        // Socket_WeaponR -> Mega Buster morph, BattleChip arm weapons & Muzzle Charge VFX!
        final socketWeaponR =
            animatedRoot.getChildByName('Socket_WeaponR') ??
            animatedRoot.getChildByName('Forearm.R') ??
            animatedRoot;
        final weaponSocketFlip = Node(name: 'weapon_socket_flip')..rotation = flipY180;
        socketWeaponR.add(weaponSocketFlip);
        final weaponNode = Node(name: 'weapon_rig')..position = vm.Vector3(0, -0.015, 0);
        weaponSocketFlip.add(weaponNode);

        final blenderBuster = NaviModelAssets.clonePart('Acc_Weapon_MegaBuster', reskin: reskin);
        final Node busterMorphNode;
        if (blenderBuster != null) {
          busterMorphNode = Node(name: 'buster_morph')..visible = false;
          busterMorphNode.add(blenderBuster);
        } else {
          busterMorphNode = _buildBusterMorphNode(
            primaryMat: primaryMat ?? fallbackPrimaryMat,
            secondaryMat: secondaryMat ?? fallbackSecondaryMat,
            darkMachinedMat: fallbackDarkMat,
            titaniumJointMat: fallbackTitaniumMat,
            glowMat: glowMat ?? fallbackGlowMat,
            whiteCoreMat: fallbackWhiteMat,
          );
        }
        weaponNode.add(busterMorphNode);

        // Bind all Blender NLA Actions into AnimationClips for smooth runtime crossfading!
        const loopingActions = {
          'Idle',
          'CombatStance',
          'MoveDash',
          'BusterAim',
          'BusterMove',
          'Victory',
        };
        final clips = <String, AnimationClip>{};
        for (final anim in animatedRoot.parsedAnimations) {
          final clip = animatedRoot.createAnimationClip(anim);
          clip.loop = loopingActions.contains(anim.name);
          if (anim.name == 'Idle') {
            clip.weight = 1.0;
            clip.play();
          } else {
            clip.weight = 0.0;
            clip.pause();
          }
          clips[anim.name] = clip;
        }

        final partForearmR = animatedRoot.getChildByName('Part_Forearm_NegX') ?? Node(name: 'right_hand');
        final partHandR = animatedRoot.getChildByName('Part_Hand_NegX');
        final vfx = _attachSharedVfxNodes(root, weaponNode, glowMat ?? fallbackGlowMat);

        return NaviRig(
          root: root,
          bodyPivot: bodyPivot,
          torsoPivot: animatedRoot.getChildByName('Spine') ?? Node(name: 'torso_pivot'),
          headNode: headNode,
          leftArmPivot: animatedRoot.getChildByName('UpperArm.L') ?? Node(name: 'left_arm'),
          leftElbowPivot: animatedRoot.getChildByName('Forearm.L') ?? Node(name: 'left_elbow'),
          rightArmPivot: animatedRoot.getChildByName('UpperArm.R') ?? Node(name: 'right_arm'),
          rightElbowPivot: animatedRoot.getChildByName('Forearm.R') ?? Node(name: 'right_elbow'),
          leftLegPivot: animatedRoot.getChildByName('Thigh.L') ?? Node(name: 'left_leg'),
          leftKneePivot: animatedRoot.getChildByName('Shin.L') ?? Node(name: 'left_leg_knee'),
          rightLegPivot: animatedRoot.getChildByName('Thigh.R') ?? Node(name: 'right_leg'),
          rightKneePivot: animatedRoot.getChildByName('Shin.R') ?? Node(name: 'right_leg_knee'),
          rightHandNode: partForearmR,
          extraRightHandNodes: partHandR != null ? [partHandR] : const [],
          busterMorphNode: busterMorphNode,
          weaponNode: weaponNode,
          backModuleNode: backModuleNode,
          barrierNode: vfx.barrierNode,
          chargeAuraNode: vfx.chargeAuraNode,
          chargeGatherMotes: vfx.chargeGatherMotes,
          chargeFullShellNode: vfx.chargeFullShellNode,
          muzzleChargeNode: vfx.muzzleChargeNode,
          muzzleOrbNode: vfx.muzzleOrbNode,
          muzzleRingNode: vfx.muzzleRingNode,
          chargeRingMat: vfx.chargeRingMat,
          chargeGatherMat: vfx.chargeGatherMat,
          muzzleCoreMat: vfx.muzzleCoreMat,
          chargeFullShellMat: vfx.chargeFullShellMat,
          focusRingA: vfx.focusRingA,
          focusRingB: vfx.focusRingB,
          baseRingNode: baseRingNode,
          armorMaterials: armorMaterials,
          glowMaterials: glowMaterials,
          baseGlowColor: profile.glowColor,
          blenderClips: clips,
        );
      }
    }

    // 1. TORSO & PELVIS (exact Blender pivot: Y = 0.84) — non-animated GLB fallback
    final torsoPivot = Node(name: 'torso_pivot')..position = vm.Vector3(0, 0.84, 0);
    bodyPivot.add(torsoPivot);

    final torsoMesh = NaviModelAssets.clonePart('Part_Torso', reskin: reskin);
    if (torsoMesh != null) {
      torsoMesh.scale = vm.Vector3(torsoScaleX, 1.0, chestDepthScale);
      torsoPivot.add(torsoMesh);
    }

    // 2. HEAD, UV FACE, ANIME EYES & HELMET (exact Blender pivot: world Y = 1.32 -> local Y = 0.48)
    final headNode = Node(name: 'head')..position = vm.Vector3(0, 0.48, 0);
    torsoPivot.add(headNode);

    final facePart = NaviModelAssets.clonePart('Part_HeadFace', reskin: reskin);
    if (facePart != null) headNode.add(facePart);
    final helmetPart = NaviModelAssets.clonePart('Part_Helmet', reskin: reskin);
    if (helmetPart != null) headNode.add(helmetPart);

    // Optional HelmetStyle crest/visor/wing/hood overlays directly from Blender `navi_accessories.glb`!
    if (profile.helmet != HelmetStyle.aeroFin) {
      final accHelmetName = switch (profile.helmet) {
        HelmetStyle.aeroFin => null,
        HelmetStyle.samuraiCrest => 'Acc_Helmet_BladeCrest',
        HelmetStyle.cyberVisor => 'Acc_Helmet_CyberVisor',
        HelmetStyle.valkyrieCrown => 'Acc_Helmet_Valkyrie',
        HelmetStyle.stealthHood => 'Acc_Helmet_StealthCowl',
      };
      final accNode = accHelmetName != null
          ? NaviModelAssets.clonePart(accHelmetName, reskin: reskin)
          : null;
      if (accNode != null) {
        headNode.add(accNode);
      } else {
        final crestBatch = MeshBatcher();
        const headCenterY = 0.088;
        switch (profile.helmet) {
          case HelmetStyle.aeroFin:
            break;
          case HelmetStyle.samuraiCrest:
            final vFinRaw = SculptedGeometry.sweptBladeRaw(
              length: 0.22,
              rootChord: 0.044,
              tipChord: 0.010,
              thickness: 0.016,
              sweepZ: -0.05,
            );
            for (final side in [-1.0, 1.0]) {
              crestBatch.add(
                fallbackAccentMat,
                vFinRaw,
                position: vm.Vector3(side * 0.018, headCenterY + 0.095, 0.148),
                rotation: vm.Quaternion.euler(side * 0.22, -0.24, -side * 0.66),
              );
            }
            crestBatch.add(
              glowMat ?? fallbackGlowMat,
              SculptedGeometry.sphereRaw(radius: 0.022, segments: 12, rings: 8),
              position: vm.Vector3(0, headCenterY + 0.086, 0.160),
              scale: vm.Vector3(0.85, 1.15, 0.55),
            );
          case HelmetStyle.cyberVisor:
            final antRaw = SculptedGeometry.sweptBladeRaw(
              length: 0.17,
              rootChord: 0.048,
              tipChord: 0.012,
              thickness: 0.016,
              sweepZ: -0.09,
            );
            for (final side in [-1.0, 1.0]) {
              crestBatch.add(
                secondaryMat ?? fallbackSecondaryMat,
                antRaw,
                position: vm.Vector3(side * 0.072, headCenterY + 0.172, 0.016),
                rotation: vm.Quaternion.euler(0, -0.92, -side * 0.18),
              );
            }
            crestBatch.add(
              primaryDeepMat ?? fallbackDeepMat,
              SculptedGeometry.curvedBandRaw(
                radiusX: 0.124,
                radiusZ: 0.132,
                height: 0.044,
                thickness: 0.012,
                arcRadians: math.pi * 0.54,
                topRadiusScale: 1.05,
                segments: 16,
              ),
              position: vm.Vector3(0, headCenterY - 0.074, 0.012),
            );
          case HelmetStyle.valkyrieCrown:
            final wingFinRaw = SculptedGeometry.sweptBladeRaw(
              length: 0.23,
              rootChord: 0.068,
              tipChord: 0.014,
              thickness: 0.016,
              sweepZ: -0.08,
            );
            for (final side in [-1.0, 1.0]) {
              crestBatch.add(
                glowMat ?? fallbackGlowMat,
                wingFinRaw,
                position: vm.Vector3(side * 0.174, headCenterY + 0.036, -0.008),
                rotation: vm.Quaternion.euler(side * 0.18, -0.30, -side * 0.48),
              );
            }
            crestBatch.add(
              fallbackAccentMat,
              SculptedGeometry.curvedBandRaw(
                radiusX: 0.168,
                radiusZ: 0.164,
                height: 0.030,
                thickness: 0.011,
                arcRadians: math.pi * 0.54,
                yCurveBow: 0.018,
                segments: 16,
              ),
              position: vm.Vector3(0, headCenterY + 0.096, 0.002),
            );
          case HelmetStyle.stealthHood:
            crestBatch.add(
              primaryDeepMat ?? fallbackDeepMat,
              SculptedGeometry.armorShellRaw(
                radiusX: 0.176,
                radiusZ: 0.176,
                height: 0.115,
                thickness: 0.016,
                arcBottom: math.pi * 0.92,
                arcMid: math.pi * 0.98,
                arcTop: math.pi * 0.80,
                bulgeMid: 0.012,
                yBowBottom: -0.020,
                yBowTop: 0.016,
                centerRidge: 0.016,
                arcSegments: 16,
                heightSegments: 5,
              ),
              position: vm.Vector3(0, headCenterY + 0.125, 0.002),
            );
            crestBatch.add(
              fallbackUndersuitMat,
              SculptedGeometry.curvedBandRaw(
                radiusX: 0.126,
                radiusZ: 0.134,
                height: 0.062,
                thickness: 0.012,
                arcRadians: math.pi * 0.64,
                topRadiusScale: 1.04,
                yCurveBow: 0.010,
                segments: 16,
              ),
              position: vm.Vector3(0, headCenterY - 0.068, 0.010),
            );
        }
        crestBatch.flushInto(headNode, prefix: 'helmet_style');
      }
    }

    // 3. LEFT ARM (-X side in NaviRig -> PosX Blender limbs after 180° Y-flip!)
    final leftArmPivot = Node(name: 'left_arm')..position = vm.Vector3(-0.160 * torsoScaleX, 0.36, 0);
    torsoPivot.add(leftArmPivot);
    final lUpper = NaviModelAssets.clonePart('Part_UpperArm_PosX', reskin: reskin);
    if (lUpper != null) leftArmPivot.add(lUpper);

    final leftElbowPivot = Node(name: 'left_elbow')..position = vm.Vector3(-0.044, -0.21, 0);
    leftArmPivot.add(leftElbowPivot);
    final lForearm = NaviModelAssets.clonePart('Part_Forearm_PosX', reskin: reskin);
    if (lForearm != null) leftElbowPivot.add(lForearm);
    final lHand = NaviModelAssets.clonePart('Part_Hand_PosX', reskin: reskin);
    if (lHand != null) {
      lHand.position = vm.Vector3(-0.012, -0.202, 0);
      leftElbowPivot.add(lHand);
    }

    // 4. RIGHT ARM (+X side in NaviRig -> NegX Blender limbs after 180° Y-flip + Mega Buster morph!)
    final rightArmPivot = Node(name: 'right_arm')..position = vm.Vector3(0.160 * torsoScaleX, 0.36, 0);
    torsoPivot.add(rightArmPivot);
    final rUpper = NaviModelAssets.clonePart('Part_UpperArm_NegX', reskin: reskin);
    if (rUpper != null) rightArmPivot.add(rUpper);

    final rightElbowPivot = Node(name: 'right_elbow')..position = vm.Vector3(0.044, -0.21, 0);
    rightArmPivot.add(rightElbowPivot);

    final rightHandNode = Node(name: 'right_hand');
    rightElbowPivot.add(rightHandNode);
    final rForearm = NaviModelAssets.clonePart('Part_Forearm_NegX', reskin: reskin);
    if (rForearm != null) rightHandNode.add(rForearm);
    final rHand = NaviModelAssets.clonePart('Part_Hand_NegX', reskin: reskin);
    if (rHand != null) {
      rHand.position = vm.Vector3(0.012, -0.202, 0);
      rightHandNode.add(rHand);
    }

    final weaponNode = Node(name: 'weapon_rig')..position = vm.Vector3(0, -0.015, 0);
    rightElbowPivot.add(weaponNode);
    final blenderBuster = NaviModelAssets.clonePart('Acc_Weapon_MegaBuster', reskin: reskin);
    final Node busterMorphNode;
    if (blenderBuster != null) {
      busterMorphNode = Node(name: 'buster_morph')..visible = false;
      busterMorphNode.add(blenderBuster);
    } else {
      busterMorphNode = _buildBusterMorphNode(
        primaryMat: primaryMat ?? fallbackPrimaryMat,
        secondaryMat: secondaryMat ?? fallbackSecondaryMat,
        darkMachinedMat: fallbackDarkMat,
        titaniumJointMat: fallbackTitaniumMat,
        glowMat: glowMat ?? fallbackGlowMat,
        whiteCoreMat: fallbackWhiteMat,
      );
    }
    weaponNode.add(busterMorphNode);

    // 5. BACK MODULE (100% Blender GLB modules from `aero_netnavi.glb` + `navi_accessories.glb`!)
    final backModuleNode = Node(
      name: switch (profile.backModule) {
        BackModuleStyle.dataHalo => 'back_halo',
        BackModuleStyle.holoWings => 'back_wings',
        BackModuleStyle.shieldCape => 'back_cape',
        _ => 'back_module',
      },
    )..position = vm.Vector3(0, 0.31, -0.09 * chestDepthScale);
    torsoPivot.add(backModuleNode);

    switch (profile.backModule) {
      case BackModuleStyle.none:
        final streamlined = NaviModelAssets.clonePart('Acc_Back_Streamlined', reskin: reskin);
        if (streamlined != null) backModuleNode.add(streamlined);
      case BackModuleStyle.jetThrusters:
        final jetpack = NaviModelAssets.clonePart('Part_BackJetpack', reskin: reskin);
        if (jetpack != null) backModuleNode.add(jetpack);
      case BackModuleStyle.holoWings:
        final blenderWings = NaviModelAssets.clonePart('Acc_Back_HoloWings', reskin: reskin);
        if (blenderWings != null) {
          backModuleNode.add(blenderWings);
        } else {
          final jetpack = NaviModelAssets.clonePart('Part_BackJetpack', reskin: reskin);
          if (jetpack != null) {
            jetpack.scale = vm.Vector3.all(0.76);
            backModuleNode.add(jetpack);
          }
          final wingBatch = MeshBatcher();
          final upperWingRaw = SculptedGeometry.sweptBladeRaw(
            length: 0.56,
            rootChord: 0.14,
            tipChord: 0.024,
            thickness: 0.018,
            sweepZ: -0.12,
          );
          final lowerWingRaw = SculptedGeometry.sweptBladeRaw(
            length: 0.38,
            rootChord: 0.10,
            tipChord: 0.016,
            thickness: 0.014,
            sweepZ: -0.08,
          );
          for (final side in [-1.0, 1.0]) {
            wingBatch.add(
              wingMat ?? fallbackWingMat,
              upperWingRaw,
              position: vm.Vector3(side * 0.065, 0.055, -0.04),
              rotation: vm.Quaternion.euler(side * 0.24, -0.10, -side * 1.16),
            );
            wingBatch.add(
              wingMat ?? fallbackWingMat,
              lowerWingRaw,
              position: vm.Vector3(side * 0.058, -0.032, -0.04),
              rotation: vm.Quaternion.euler(side * 0.18, -0.08, -side * 1.46),
            );
          }
          wingBatch.flushInto(backModuleNode, prefix: 'back');
        }
      case BackModuleStyle.dataHalo:
        backModuleNode.position = vm.Vector3(0, 0.31, -0.09 * chestDepthScale);
        final blenderHalo = NaviModelAssets.clonePart('Acc_Back_DataHalo', reskin: reskin);
        if (blenderHalo != null) {
          backModuleNode.add(blenderHalo);
        } else {
          backModuleNode.position = vm.Vector3(0, 0.35, -0.18);
          final haloBatch = MeshBatcher();
          final haloRot = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi / 2);
          haloBatch.add(
            secondaryMat ?? fallbackSecondaryMat,
            SculptedGeometry.torusRaw(radius: 0.32, tubeRadius: 0.015, radialSegments: 26, tubularSegments: 10),
            rotation: haloRot,
          );
          haloBatch.add(
            glowMat ?? fallbackGlowMat,
            SculptedGeometry.torusRaw(radius: 0.28, tubeRadius: 0.010, radialSegments: 24, tubularSegments: 8),
            rotation: haloRot,
          );
          final crystalRaw = SculptedGeometry.sphereRaw(radius: 0.038, segments: 8, rings: 6);
          for (var i = 0; i < 4; i++) {
            final a = i * math.pi / 2;
            haloBatch.add(
              fallbackAccentMat,
              crystalRaw,
              position: vm.Vector3(math.cos(a) * 0.32, math.sin(a) * 0.32, 0),
            );
          }
          haloBatch.flushInto(backModuleNode, prefix: 'back');
        }
      case BackModuleStyle.shieldCape:
        backModuleNode.position = vm.Vector3(0, 0.31, -0.09 * chestDepthScale);
        final blenderCape = NaviModelAssets.clonePart('Acc_Back_AegisMantle', reskin: reskin);
        if (blenderCape != null) {
          blenderCape.scale = vm.Vector3(torsoScaleX, 1.0, chestDepthScale);
          backModuleNode.add(blenderCape);
        } else {
          armorMaterials.add(fallbackCapeMat);
          backModuleNode.position = vm.Vector3(0, 0.39, -0.088 * chestDepthScale);
          final capeBatch = MeshBatcher();
          capeBatch.add(
            fallbackCapeMat,
            SculptedGeometry.drapedCapeRaw(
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
              widthSegments: 24,
              heightSegments: 12,
            ),
          );
          capeBatch.add(
            secondaryMat ?? fallbackSecondaryMat,
            SculptedGeometry.drapedCapeHemTrimRaw(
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
              widthSegments: 24,
            ),
          );
          capeBatch.add(
            secondaryMat ?? fallbackSecondaryMat,
            SculptedGeometry.curvedBandRaw(
              radiusX: 0.120 * torsoScaleX,
              radiusZ: 0.094 * chestDepthScale,
              height: 0.028,
              thickness: 0.009,
              arcRadians: math.pi * 1.18,
              yCurveBow: -0.008,
              segments: 18,
            ),
            position: vm.Vector3(0, 0.012, 0.082 * chestDepthScale),
            rotation: vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), math.pi),
          );
          capeBatch.flushInto(backModuleNode, prefix: 'back');
        }
    }

    // 6. ARTICULATED LEGS & HARD-SURFACE BOOTS (PosX/NegX swapped after 180° Y-flip!)
    final leftLegPivot = Node(name: 'left_leg')..position = vm.Vector3(-0.082, 0.82, 0);
    bodyPivot.add(leftLegPivot);
    final lThigh = NaviModelAssets.clonePart('Part_Thigh_PosX', reskin: reskin);
    if (lThigh != null) leftLegPivot.add(lThigh);
    final leftKneePivot = Node(name: 'left_leg_knee')..position = vm.Vector3(-0.046, -0.35, 0);
    leftLegPivot.add(leftKneePivot);
    final lShin = NaviModelAssets.clonePart('Part_ShinBoot_PosX', reskin: reskin);
    if (lShin != null) leftKneePivot.add(lShin);

    final rightLegPivot = Node(name: 'right_leg')..position = vm.Vector3(0.082, 0.82, 0);
    bodyPivot.add(rightLegPivot);
    final rThigh = NaviModelAssets.clonePart('Part_Thigh_NegX', reskin: reskin);
    if (rThigh != null) rightLegPivot.add(rThigh);
    final rightKneePivot = Node(name: 'right_leg_knee')..position = vm.Vector3(0.046, -0.35, 0);
    rightLegPivot.add(rightKneePivot);
    final rShin = NaviModelAssets.clonePart('Part_ShinBoot_NegX', reskin: reskin);
    if (rShin != null) rightKneePivot.add(rShin);

    // 7. SHARED VFX NODES (barrier, buster charge absorption streaks, focus rings)
    final vfx = _attachSharedVfxNodes(root, weaponNode, glowMat ?? fallbackGlowMat);

    return NaviRig(
      root: root,
      bodyPivot: bodyPivot,
      torsoPivot: torsoPivot,
      headNode: headNode,
      leftArmPivot: leftArmPivot,
      leftElbowPivot: leftElbowPivot,
      rightArmPivot: rightArmPivot,
      rightElbowPivot: rightElbowPivot,
      leftLegPivot: leftLegPivot,
      leftKneePivot: leftKneePivot,
      rightLegPivot: rightLegPivot,
      rightKneePivot: rightKneePivot,
      rightHandNode: rightHandNode,
      busterMorphNode: busterMorphNode,
      weaponNode: weaponNode,
      backModuleNode: backModuleNode,
      barrierNode: vfx.barrierNode,
      chargeAuraNode: vfx.chargeAuraNode,
      chargeGatherMotes: vfx.chargeGatherMotes,
      chargeFullShellNode: vfx.chargeFullShellNode,
      muzzleChargeNode: vfx.muzzleChargeNode,
      muzzleOrbNode: vfx.muzzleOrbNode,
      muzzleRingNode: vfx.muzzleRingNode,
      chargeRingMat: vfx.chargeRingMat,
      chargeGatherMat: vfx.chargeGatherMat,
      muzzleCoreMat: vfx.muzzleCoreMat,
      chargeFullShellMat: vfx.chargeFullShellMat,
      focusRingA: vfx.focusRingA,
      focusRingB: vfx.focusRingB,
      baseRingNode: baseRingNode,
      armorMaterials: armorMaterials,
      glowMaterials: glowMaterials,
      baseGlowColor: profile.glowColor,
    );
  }

  static Node _buildBusterMorphNode({
    required PhysicallyBasedMaterial primaryMat,
    required PhysicallyBasedMaterial secondaryMat,
    required PhysicallyBasedMaterial darkMachinedMat,
    required PhysicallyBasedMaterial titaniumJointMat,
    required PhysicallyBasedMaterial glowMat,
    required PhysicallyBasedMaterial whiteCoreMat,
  }) {
    final busterMorphNode = Node(name: 'buster_morph')..visible = false;
    final busterBatch = MeshBatcher();
    busterBatch.add(
      primaryMat,
      SculptedGeometry.cuffCollarRaw(
        radiusX: 0.062,
        radiusZ: 0.064,
        height: 0.068,
        topFlare: 1.06,
        grooveDepth: 0.006,
        segments: 22,
      ),
      position: vm.Vector3(0, -0.032, 0),
    );
    busterBatch.add(
      darkMachinedMat,
      SculptedGeometry.loftRaw(
        const [
          LoftRing(y: -0.352, rx: 0.056, rz: 0.058, superellipse: 2.3, hardEdge: true),
          LoftRing(y: -0.300, rx: 0.068, rz: 0.070, superellipse: 2.2),
          LoftRing(y: -0.200, rx: 0.078, rz: 0.080, superellipse: 2.2),
          LoftRing(y: -0.115, rx: 0.074, rz: 0.076, superellipse: 2.2),
          LoftRing(y: -0.062, rx: 0.058, rz: 0.060, superellipse: 2.1),
        ],
        segments: 24,
      ),
    );
    final cowlRaw = SculptedGeometry.armorShellRaw(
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
      arcSegments: 14,
      heightSegments: 5,
    );
    for (final shroudAngle in [0.0, math.pi]) {
      busterBatch.add(
        primaryMat,
        cowlRaw,
        position: vm.Vector3(0, -0.202, 0),
        rotation: vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), shroudAngle),
      );
    }
    busterBatch.add(
      darkMachinedMat,
      SculptedGeometry.beveledPlateRaw(
        width: 0.020,
        height: 0.165,
        depth: 0.026,
        topWidthScale: 0.80,
        bevel: 0.004,
        superellipse: 2.8,
        segments: 10,
      ),
      position: vm.Vector3(0, -0.185, 0.092),
    );
    busterBatch.add(
      titaniumJointMat,
      SculptedGeometry.sweptBladeRaw(
        length: 0.155,
        rootChord: 0.032,
        tipChord: 0.010,
        thickness: 0.011,
        sweepZ: 0.014,
      ),
      position: vm.Vector3(0, -0.108, 0.096),
      rotation: vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi),
    );
    busterBatch.add(
      glowMat,
      SculptedGeometry.sphereRaw(radius: 0.0085, segments: 8, rings: 6),
      position: vm.Vector3(0, -0.264, 0.104),
    );
    final chamberRaw = SculptedGeometry.beveledPlateRaw(
      width: 0.012,
      height: 0.132,
      depth: 0.028,
      bevel: 0.003,
      superellipse: 2.8,
      segments: 8,
    );
    final filamentRaw = SculptedGeometry.beveledPlateRaw(
      width: 0.006,
      height: 0.114,
      depth: 0.010,
      bevel: 0.001,
      segments: 8,
    );
    final louverRaw = SculptedGeometry.beveledPlateRaw(
      width: 0.014,
      height: 0.011,
      depth: 0.044,
      bevel: 0.002,
      segments: 8,
    );
    for (final side in [-1.0, 1.0]) {
      busterBatch.add(glowMat, chamberRaw, position: vm.Vector3(side * 0.077, -0.198, 0));
      busterBatch.add(whiteCoreMat, filamentRaw, position: vm.Vector3(side * 0.082, -0.198, 0));
      for (final ribY in [-0.154, -0.198, -0.242]) {
        busterBatch.add(titaniumJointMat, louverRaw, position: vm.Vector3(side * 0.082, ribY, 0));
      }
    }
    busterBatch.add(
      secondaryMat,
      SculptedGeometry.loftRaw(
        const [
          LoftRing(y: -0.368, rx: 0.058, rz: 0.060, superellipse: 2.2, hardEdge: true),
          LoftRing(y: -0.352, rx: 0.069, rz: 0.071, superellipse: 2.2, hardEdge: true),
          LoftRing(y: -0.334, rx: 0.066, rz: 0.068, superellipse: 2.2),
        ],
        segments: 22,
      ),
    );
    busterBatch.add(
      titaniumJointMat,
      SculptedGeometry.loftRaw(
        const [
          LoftRing(y: -0.380, rx: 0.050, rz: 0.052, superellipse: 2.15, hardEdge: true),
          LoftRing(y: -0.356, rx: 0.053, rz: 0.055, superellipse: 2.15),
        ],
        segments: 20,
      ),
    );
    busterBatch.add(
      darkMachinedMat,
      SculptedGeometry.cylinderRaw(
        bottomRadius: 0.043,
        topRadius: 0.043,
        height: 0.022,
        radialSegments: 18,
      ),
      position: vm.Vector3(0, -0.371, 0),
    );
    busterBatch.add(
      glowMat,
      SculptedGeometry.sphereRaw(radius: 0.036, segments: 14, rings: 10),
      position: vm.Vector3(0, -0.373, 0),
      scale: vm.Vector3(1.0, 0.48, 1.0),
    );
    busterBatch.add(
      whiteCoreMat,
      SculptedGeometry.sphereRaw(radius: 0.020, segments: 10, rings: 8),
      position: vm.Vector3(0, -0.379, 0),
      scale: vm.Vector3(1.0, 0.40, 1.0),
    );
    busterBatch.flushInto(busterMorphNode, prefix: 'buster');
    return busterMorphNode;
  }

  static ({
    Node barrierNode,
    Node chargeAuraNode,
    List<Node> chargeGatherMotes,
    Node chargeFullShellNode,
    Node muzzleChargeNode,
    Node muzzleOrbNode,
    Node muzzleRingNode,
    PhysicallyBasedMaterial chargeRingMat,
    PhysicallyBasedMaterial chargeGatherMat,
    PhysicallyBasedMaterial muzzleCoreMat,
    PhysicallyBasedMaterial chargeFullShellMat,
    Node focusRingA,
    Node focusRingB,
  }) _attachSharedVfxNodes(
    Node root,
    Node weaponNode,
    PhysicallyBasedMaterial glowMat,
  ) {
    final barrierMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF00F0FF), alphaOverride: 0.20)
      ..emissiveFactor = colorToHdrVec4(const Color(0xFF00E5FF), intensity: 0.60)
      ..alphaMode = AlphaMode.blend
      ..metallicFactor = 0.0
      ..roughnessFactor = 0.12;

    final blenderBarrier = NaviModelAssets.clonePart(
      'Vfx_BarrierDome',
      flipZForward: false,
      reskin: (matName, orig) {
        if (matName.startsWith('Inv_CyanAura')) return barrierMat;
        if (matName.startsWith('Inv_CyanGlow')) return glowMat;
        return orig;
      },
    );
    final Node barrierNode;
    if (blenderBarrier != null) {
      barrierNode = Node(name: 'barrier_dome')
        ..position = vm.Vector3(0, 0.0, 0)
        ..scale = vm.Vector3.all(1.80)
        ..visible = false;
      barrierNode.add(blenderBarrier);
    } else {
      barrierNode = Node(
        name: 'barrier_dome',
        mesh: Mesh(_sharedBarrierGeo, barrierMat),
      )
        ..position = vm.Vector3(0, 0.90, 0)
        ..visible = false;
    }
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
      mesh: Mesh(_sharedChargeShellGeo, chargeFullShellMat),
    )
      ..position = vm.Vector3(0, 0.05, 0)
      ..visible = false;
    root.add(chargeFullShellNode);

    final muzzleChargeNode = Node(name: 'muzzle_charge')
      ..position = vm.Vector3(0, -0.422, 0)
      ..visible = false;
    final muzzleOrbNode = Node(mesh: Mesh(_sharedMuzzleOrbGeo, muzzleCoreMat));
    muzzleChargeNode.add(muzzleOrbNode);
    final muzzleRingNode = Node(mesh: Mesh(_sharedMuzzleRingGeo, chargeRingMat))..visible = false;
    muzzleChargeNode.add(muzzleRingNode);

    final chargeGatherMotes = <Node>[];
    for (var i = 0; i < 12; i++) {
      final streak = Node(mesh: Mesh(_sharedStreakGeo, chargeGatherMat))..visible = false;
      muzzleChargeNode.add(streak);
      chargeGatherMotes.add(streak);
    }
    weaponNode.add(muzzleChargeNode);

    final focusRingA = Node(
      name: 'focus_ring_a',
      mesh: Mesh(_sharedFocusRingAGeo, glowMat),
    )
      ..position = vm.Vector3(0, 0.96, 0)
      ..visible = false;
    final focusRingB = Node(
      name: 'focus_ring_b',
      mesh: Mesh(_sharedFocusRingBGeo, chargeRingMat),
    )
      ..position = vm.Vector3(0, 0.96, 0)
      ..visible = false;
    root.add(focusRingA);
    root.add(focusRingB);

    return (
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
    );
  }

  static NaviRig _buildProceduralFallback(NetNaviProfile profile) {
    // ---- REALISTIC LAYERED PBR MATERIALS (crisp separation + lightweight WebGL2 shaders!) ----
    // On WebGL2 (`kIsWeb`), dual-lobe clearcoat is expensive per fragment; compensate with crisp
    // single-lobe roughness/specular so glossy anime armor & gold trim still shine identically!
    final primaryMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(profile.primaryColor)
      ..metallicFactor = (profile.metallic * 0.50).clamp(0.10, 0.48)
      ..roughnessFactor = (kIsWeb ? profile.roughness * 0.92 : profile.roughness + 0.04).clamp(0.20, 0.46)
      ..specular = kIsWeb ? 0.56 : 0.44
      ..clearcoat = kIsWeb ? 0.0 : 0.38
      ..clearcoatRoughness = 0.24;

    final primaryDeepMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(_scaleColor(profile.primaryColor, 0.50))
      ..metallicFactor = (profile.metallic * 0.48).clamp(0.12, 0.46)
      ..roughnessFactor = (profile.roughness + (kIsWeb ? 0.08 : 0.12)).clamp(0.24, 0.56)
      ..clearcoat = kIsWeb ? 0.0 : 0.28
      ..clearcoatRoughness = 0.28;

    final secondaryMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(profile.secondaryColor)
      ..metallicFactor = (profile.metallic * 0.85 + 0.24).clamp(0.42, 0.84)
      ..roughnessFactor = (profile.roughness * (kIsWeb ? 0.72 : 0.82)).clamp(0.14, 0.36)
      ..clearcoat = kIsWeb ? 0.0 : 0.44
      ..clearcoatRoughness = 0.16;

    // Matte-satin deep midnight navy technical bodysuit
    final carbonUndersuitMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF161930))
      ..metallicFactor = 0.06
      ..roughnessFactor = 0.48
      ..clearcoat = kIsWeb ? 0.0 : 0.06
      ..clearcoatRoughness = 0.52;

    // Machined dark gunmetal-titanium weapon core chassis & mechanical hardware
    final darkMachinedMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF252D40))
      ..metallicFactor = 0.86
      ..roughnessFactor = kIsWeb ? 0.22 : 0.26
      ..clearcoat = kIsWeb ? 0.0 : 0.28
      ..clearcoatRoughness = 0.18;

    // Swept dark anime hair/fin spikes at the lower rear of the helmet
    final hairFinMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF191D30))
      ..metallicFactor = 0.08
      ..roughnessFactor = 0.40
      ..clearcoat = kIsWeb ? 0.0 : 0.18
      ..clearcoatRoughness = 0.32;

    // Bright machined brushed cyber-titanium (barrel sleeves, heat-sink ribs, pivot pins, coils)
    final titaniumJointMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFFD6E2F0))
      ..metallicFactor = 0.90
      ..roughnessFactor = kIsWeb ? 0.16 : 0.18
      ..clearcoat = kIsWeb ? 0.0 : 0.34
      ..clearcoatRoughness = 0.14;

    // Warm luminous anime-figure skin (soft peach subsurface warmth keeps nose/cheek shadows warm apricot, never grey!)
    final faceSkinMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFFFFD5B4))
      ..metallicFactor = 0.0
      ..roughnessFactor = 0.70
      ..specular = 0.14
      ..emissiveFactor = colorToHdrVec4(const Color(0xFFE69872), intensity: 0.085);

    final smokedGlassMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF0A162C))
      ..metallicFactor = kIsWeb ? 0.24 : 0.14
      ..roughnessFactor = 0.06
      ..clearcoat = kIsWeb ? 0.0 : 0.96
      ..clearcoatRoughness = 0.03;

    // Crisp luminous bodysuit flank stripes, outer leg stripes, & twin helmet trims
    final stripeColor = Color.lerp(profile.glowColor, Colors.white, 0.18) ?? profile.glowColor;
    final suitStripeMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(stripeColor)
      ..metallicFactor = 0.08
      ..roughnessFactor = kIsWeb ? 0.20 : 0.24
      ..clearcoat = kIsWeb ? 0.0 : 0.54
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
      ..clearcoat = kIsWeb ? 0.0 : 0.65
      ..clearcoatRoughness = 0.10;

    final outsoleMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF141828))
      ..metallicFactor = 0.06
      ..roughnessFactor = 0.72;

    final armorMaterials = [primaryMat, primaryDeepMat, secondaryMat];
    final glowMaterials = [glowMat];

    final root = Node(name: 'navi_${profile.id}');
    final bodyPivot = Node(name: 'body_pivot');
    root.add(bodyPivot);

    final baseRingNode = Node(
      name: 'base_ring',
      mesh: Mesh(_sharedBaseRingGeo, glowMat),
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
          segments: 24,
        ),
        carbonUndersuitMat,
      ),
    )..position = vm.Vector3(0, 0.795, 0);
    bodyPivot.add(pelvis);

    // Articulated upper-body pivot at waist
    final torsoPivot = Node(name: 'torso_pivot')..position = vm.Vector3(0, 0.865, 0);
    bodyPivot.add(torsoPivot);

    // Batch all static torso, flank stripes, chest emblem, and chassis accents per material!
    final torso = Node(name: 'chest');
    torsoPivot.add(torso);
    final torsoBatch = MeshBatcher();

    torsoBatch.add(
      carbonUndersuitMat,
      SculptedGeometry.loftRaw(
        [
          LoftRing(
            y: -0.075,
            rx: 0.122 * torsoScaleX,
            rzFront: 0.081 * chestDepthScale,
            rzBack: 0.092 * chestDepthScale,
            zOffset: -0.004,
            superellipse: 2.04,
          ),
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
        segments: 26,
      ),
    );

    // Crisp curved cyan/glow SIDE TORSO STRIPES hugging the natural S-curve waist & flanks
    for (final side in [-1.0, 1.0]) {
      torsoBatch.add(
        suitStripeMat,
        SculptedGeometry.contourStripRaw(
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
          arcSegments: 6,
        ),
      );
    }

    // ---- ICONIC CIRCULAR RECESSED CHEST NAVI EMBLEM (merged into torsoBatch!) ----
    final emblemMat = _compose(
      position: vm.Vector3(0, 0.285, 0.118 * chestDepthScale),
      rotation: vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), -0.10),
    );
    final emblemScale = profile.chassis == ChassisStyle.techCore ? 1.14 : 1.0;

    // Bold contrasting metallic/gold outer circular ring
    torsoBatch.add(
      secondaryMat,
      SculptedGeometry.torusRaw(
        radius: 0.052 * emblemScale,
        tubeRadius: 0.011 * emblemScale,
        radialSegments: 22,
        tubularSegments: 10,
      ),
      transform: emblemMat *
          _compose(rotation: vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi / 2)),
    );
    // Dark recessed circular emblem well behind the glowing core
    torsoBatch.add(
      hairFinMat,
      SculptedGeometry.sphereRaw(radius: 0.046 * emblemScale, segments: 16, rings: 10),
      transform: emblemMat *
          _compose(position: vm.Vector3(0, 0, -0.004), scale: vm.Vector3(1.0, 1.0, 0.28)),
    );
    // Vivid glowing emblem core disc
    torsoBatch.add(
      glowMat,
      SculptedGeometry.sphereRaw(radius: 0.040 * emblemScale, segments: 18, rings: 10),
      transform: emblemMat *
          _compose(position: vm.Vector3(0, 0, 0.002), scale: vm.Vector3(1.0, 1.0, 0.34)),
    );
    // Crisp dark geometric Battle Network emblem segment lines over the glowing core
    final emblemLineRaw = SculptedGeometry.beveledPlateRaw(
      width: 0.0055 * emblemScale,
      height: 0.040 * emblemScale,
      depth: 0.006,
      bevel: 0.001,
      segments: 8,
    );
    for (final angle in [0.0, math.pi * 2 / 3, math.pi * 4 / 3]) {
      torsoBatch.add(
        hairFinMat,
        emblemLineRaw,
        transform: emblemMat *
            _compose(
              position: vm.Vector3(
                math.sin(angle) * 0.018 * emblemScale,
                math.cos(angle) * 0.018 * emblemScale,
                0.014,
              ),
              rotation: vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), -angle),
            ),
      );
    }
    // Small iconic inverted triangle accent badge directly beneath the circular emblem
    torsoBatch.add(
      suitStripeMat,
      SculptedGeometry.sweptBladeRaw(
        length: 0.036,
        rootChord: 0.030,
        tipChord: 0.004,
        thickness: 0.010,
      ),
      transform: emblemMat *
          _compose(
            position: vm.Vector3(0, -0.056 * emblemScale, -0.002),
            rotation: vm.Quaternion.euler(math.pi / 2, math.pi, 0),
          ),
    );

    // ---- CHASSIS-SPECIFIC SLEEK ACCENTS ----
    if (profile.chassis == ChassisStyle.aegis) {
      torsoBatch.add(
        primaryMat,
        SculptedGeometry.armorShellRaw(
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
          arcSegments: 14,
          heightSegments: 5,
        ),
        position: vm.Vector3(0, 0.325, 0.006),
      );
      torsoBatch.add(
        secondaryMat,
        SculptedGeometry.curvedBandRaw(
          radiusX: 0.116 * torsoScaleX,
          radiusZ: 0.086 * chestDepthScale,
          height: 0.028,
          thickness: 0.010,
          arcRadians: math.pi * 1.10,
          yCurveBow: -0.010,
          segments: 18,
        ),
        position: vm.Vector3(0, 0.010, 0.002),
      );
    } else if (profile.chassis == ChassisStyle.techCore) {
      torsoBatch.add(
        titaniumJointMat,
        SculptedGeometry.torusRaw(
          radius: 0.068,
          tubeRadius: 0.007,
          radialSegments: 22,
          tubularSegments: 8,
        ),
        transform: emblemMat *
            _compose(
              position: vm.Vector3(0, 0, -0.004),
              rotation: vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi / 2),
            ),
      );
      final ventRaw = SculptedGeometry.beveledPlateRaw(
        width: 0.016,
        height: 0.072,
        depth: 0.014,
        bevel: 0.003,
        segments: 10,
      );
      for (final side in [-1.0, 1.0]) {
        torsoBatch.add(
          glowMat,
          ventRaw,
          position: vm.Vector3(side * 0.095, 0.255, 0.094 * chestDepthScale),
          rotation: vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), side * 0.24),
        );
      }
    } else if (profile.chassis == ChassisStyle.phantom) {
      torsoBatch.add(
        primaryMat,
        SculptedGeometry.curvedBandRaw(
          radiusX: 0.084 * torsoScaleX,
          radiusZ: 0.076,
          height: 0.036,
          thickness: 0.009,
          arcRadians: math.pi * 1.35,
          yCurveBow: -0.014,
          segments: 18,
        ),
        position: vm.Vector3(0, 0.410, 0.002),
      );
      final accentRaw = SculptedGeometry.beveledPlateRaw(
        width: 0.010,
        height: 0.095,
        depth: 0.010,
        bevel: 0.002,
        segments: 8,
      );
      for (final side in [-1.0, 1.0]) {
        torsoBatch.add(
          suitStripeMat,
          accentRaw,
          position: vm.Vector3(side * 0.076, 0.210, 0.094 * chestDepthScale),
          rotation: vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), -side * 0.34),
        );
      }
    }
    torsoBatch.flushInto(torso, prefix: 'torso');

    // =========================================================================
    // 2. EXPRESSIVE ANIME HEAD, RECESSED CURVED EYES, SEAMLESS HELMET & SPIKES
    // =========================================================================
    final headNode = Node(name: 'head')..position = vm.Vector3(0, 0.556, 0.008);
    torsoPivot.add(headNode);
    final headBatch = MeshBatcher();

    // Slim smooth navy undersuit neck
    headBatch.add(
      carbonUndersuitMat,
      SculptedGeometry.loftRaw(
        const [
          LoftRing(y: -0.168, rx: 0.056, rzFront: 0.052, rzBack: 0.056, zOffset: -0.004, superellipse: 2.02),
          LoftRing(y: -0.118, rx: 0.045, rzFront: 0.044, rzBack: 0.048, zOffset: -0.002, superellipse: 2.02),
          LoftRing(y: -0.068, rx: 0.045, rzFront: 0.046, rzBack: 0.048, zOffset: 0.0, superellipse: 2.02),
        ],
        segments: 20,
      ),
    );

    // High-resolution C1-continuous analytical anime head sculpt (26 dense rings x 48 angular segments, 0 extra draw calls!):
    // authentic Battle Network statue proportions (compact cute jaw/chin, 15.5mm sculpted anime nose with sloped bridge
    // & underside shadow bevel, subtle philtrum/lip/chin contours, soft rounded cheeks & shallow orbital sockets).
    double smoothstep(double e0, double e1, double x) {
      final t = ((x - e0) / (e1 - e0)).clamp(0.0, 1.0);
      return t * t * (3.0 - 2.0 * t);
    }

    const headCenterY = 0.010;
    const headRyDown = 0.105; // compact youthful anime chin pole at y = -0.095
    const headRyUp = 0.124;   // smooth cranium pole at y = +0.134

    LoftRing buildAnimeFaceRing(double y) {
      final ny = ((y - headCenterY) / (y < headCenterY ? headRyDown : headRyUp))
          .clamp(-0.992, 0.992);
      final sr = math.sqrt(math.max(0.0, 1.0 - ny * ny));
      final pFront = ny < 0.0 ? 2.95 : 2.0;
      final srFront =
          math.pow(math.max(0.0, 1.0 - math.pow(ny.abs(), pFront).toDouble()), 1.0 / pFront).toDouble();
      final pX = ny < 0.0 ? 2.20 : 2.0;
      final srX =
          math.pow(math.max(0.0, 1.0 - math.pow(ny.abs(), pX).toDouble()), 1.0 / pX).toDouble();

      final jaw = 1.0 - smoothstep(-0.94, 0.14, ny);
      final foreheadTuck = smoothstep(0.032, 0.092, y);

      final rx = 0.118 * srX * (1.0 - 0.27 * jaw * jaw);
      final rzFront =
          0.114 * srFront * (1.0 - 0.08 * jaw * jaw) * (1.0 - 0.14 * foreheadTuck);
      final rzBack = 0.116 * sr * (1.0 - 0.16 * jaw);
      final zOffset =
          0.002 + 0.012 * (1.0 - smoothstep(-0.82, 0.24, ny)) - 0.007 * foreheadTuck;

      // Vertical Gaussian envelopes: delicate cute sculpted anime nose with soft warm underside shadow (no harsh bar!)
      final dyEye = (y - 0.002) / 0.042;
      final eyeEnv = math.exp(-dyEye * dyEye);

      final dyNose = y - (-0.025);
      final syNose = dyNose >= 0.0 ? 0.0185 : 0.0096;
      final noseEnv = math.exp(-(dyNose / syNose) * (dyNose / syNose));

      final dyBridge = (y - (-0.006)) / 0.020;
      final bridgeEnv = math.exp(-dyBridge * dyBridge);

      final dyPhiltrum = (y - (-0.039)) / 0.0075;
      final philtrumEnv = math.exp(-dyPhiltrum * dyPhiltrum);

      final dyUpperLip = (y - (-0.049)) / 0.0090;
      final upperLipEnv = math.exp(-dyUpperLip * dyUpperLip);

      final dyLowerLip = (y - (-0.061)) / 0.0090;
      final lowerLipEnv = math.exp(-dyLowerLip * dyLowerLip);

      final dyChinCleft = (y - (-0.070)) / 0.0080;
      final chinCleftEnv = math.exp(-dyChinCleft * dyChinCleft);

      final dyChin = (y - (-0.081)) / 0.013;
      final chinEnv = math.exp(-dyChin * dyChin);

      final dyCheek = (y - (-0.036)) / 0.028;
      final cheekEnv = math.exp(-dyCheek * dyCheek);

      final invRz = 1.0 / math.max(0.045, rzFront);

      return LoftRing(
        y: y,
        rx: rx,
        rzFront: rzFront,
        rzBack: rzBack,
        zOffset: zOffset,
        superellipse: 2.02,
        contourFn: (theta) {
          final a = theta > math.pi ? theta - math.pi * 2.0 : theta;
          if (a.abs() > 1.42) return 1.0;

          final dL = (a - 0.39) / 0.29;
          final dR = (a + 0.39) / 0.29;
          final eyeSocket = eyeEnv * (math.exp(-dL * dL) + math.exp(-dR * dR));

          final aNose = a / 0.115;
          final noseTip = noseEnv * math.exp(-aNose * aNose);

          final aBridge = a / 0.095;
          final noseBridge = bridgeEnv * math.exp(-aBridge * aBridge);

          final aPhil = a / 0.16;
          final philtrum = philtrumEnv * math.exp(-aPhil * aPhil);

          final aLip = a / 0.34;
          final upperLip = upperLipEnv * math.exp(-aLip * aLip);
          final lowerLip = lowerLipEnv * math.exp(-aLip * aLip);

          final aChin = a / 0.30;
          final chinCleft = chinCleftEnv * math.exp(-aChin * aChin);
          final chin = chinEnv * math.exp(-aChin * aChin);

          final cL = (a - 0.56) / 0.34;
          final cR = (a + 0.56) / 0.34;
          final cheek = cheekEnv * (math.exp(-cL * cL) + math.exp(-cR * cR));

          final deltaZ = -0.0034 * eyeSocket +
              0.0132 * noseTip +
              0.0040 * noseBridge -
              0.0014 * philtrum +
              0.0018 * upperLip +
              0.0020 * lowerLip -
              0.0014 * chinCleft +
              0.0024 * chin +
              0.0038 * cheek;
          return 1.0 + deltaZ * invRz;
        },
      );
    }

    const faceYs = <double>[
      -0.093,
      -0.088,
      -0.082,
      -0.075,
      -0.068,
      -0.062,
      -0.056,
      -0.050,
      -0.044,
      -0.038,
      -0.033,
      -0.029,
      -0.025,
      -0.020,
      -0.014,
      -0.007,
      0.001,
      0.010,
      0.020,
      0.030,
      0.040,
      0.052,
      0.068,
      0.088,
      0.106,
      0.122,
    ];

    headBatch.add(
      faceSkinMat,
      SculptedGeometry.loftRaw(
        [for (final y in faceYs) buildAnimeFaceRing(y)],
        segments: 48,
      ),
    );

    // Confident sleek anime smile crease (wider gentle MegaMan.EXE grin, cleanly spaced below nose!)
    final smileMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF8B523C))
      ..metallicFactor = 0.0
      ..roughnessFactor = 0.85
      ..emissiveFactor = colorToHdrVec4(const Color(0xFF6A3A28), intensity: 0.05);
    headBatch.add(
      smileMat,
      SculptedGeometry.curvedBandRaw(
        radiusX: 0.088,
        radiusZ: 0.1046,
        height: 0.0018,
        thickness: 0.0018,
        arcRadians: 0.48,
        yCurveBow: -0.0026,
        segments: 14,
      ),
      position: vm.Vector3(0, -0.0555, 0.0128),
    );

    // Bold, voluminous Battle Network helmet dome (cleanly tucked behind ear-caps so zero lower cheek tabs!)
    headBatch.add(
      primaryMat,
      SculptedGeometry.loftRaw(
        const [
          LoftRing(y: -0.054, rx: 0.086, rzFront: 0.018, rzBack: 0.094, zOffset: -0.022, superellipse: 2.04),
          LoftRing(y: -0.032, rx: 0.126, rzFront: 0.034, rzBack: 0.148, zOffset: -0.030, superellipse: 2.05, tiltZ: 0.012),
          LoftRing(y: 0.008, rx: 0.148, rzFront: 0.068, rzBack: 0.164, zOffset: -0.022, superellipse: 2.05, tiltZ: 0.008),
          LoftRing(y: 0.046, rx: 0.155, rzFront: 0.141, rzBack: 0.168, zOffset: -0.007, superellipse: 2.06, tiltZ: -0.002),
          LoftRing(y: 0.102, rx: 0.153, rzFront: 0.144, rzBack: 0.166, zOffset: -0.009, superellipse: 2.05),
          LoftRing(y: 0.156, rx: 0.128, rzFront: 0.122, rzBack: 0.142, zOffset: -0.011, superellipse: 2.04),
          LoftRing(y: 0.196, rx: 0.080, rzFront: 0.080, rzBack: 0.096, zOffset: -0.013, superellipse: 2.02),
          LoftRing(y: 0.214, rx: 0.032, rzFront: 0.036, rzBack: 0.044, zOffset: -0.014, superellipse: 2.0),
        ],
        segments: 32,
      ),
    );

    // Chiseled deep-navy central V-brow peak dipping sharply between the upper inner eyes (exact statue match!)
    if (profile.helmet != HelmetStyle.cyberVisor) {
      headBatch.add(
        carbonUndersuitMat,
        SculptedGeometry.armorShellRaw(
          radiusX: 0.134,
          radiusZ: 0.132,
          height: 0.036,
          thickness: 0.007,
          arcBottom: 0.06,
          arcMid: 0.38,
          arcTop: 0.78,
          bulgeMid: 0.001,
          bottomScale: 0.94,
          topScale: 1.05,
          yBowBottom: -0.011,
          yBowTop: 0.002,
          centerRidge: 0.0025,
          arcSegments: 14,
          heightSegments: 4,
        ),
        position: vm.Vector3(0, 0.034, -0.004),
      );
    }

    // Iconic Battle Network FOREHEAD SHIELD RECTANGLE (bold contrasting block directly above dark V-brow!)
    headBatch.add(
      secondaryMat,
      SculptedGeometry.domeArchBandRaw(
        radiusX: 0.158,
        radiusY: 0.178,
        radiusZFront: 0.148,
        radiusZBack: 0.178,
        thickness: 0.009,
        centerLat: 0.0,
        halfWidthStart: 0.230,
        halfWidthMid: 0.230,
        halfWidthEnd: 0.228,
        phiStart: -1.52,
        phiEnd: -1.14,
        yCenterOffset: 0.042,
        zCenterOffset: -0.009,
        lengthSegments: 8,
        widthSegments: 4,
      ),
    );

    // Bold contrasting CENTRAL CROWN BAND cleanly separated by the blue forehead groove & arching over the dome!
    headBatch.add(
      secondaryMat,
      SculptedGeometry.domeArchBandRaw(
        radiusX: 0.158,
        radiusY: 0.178,
        radiusZFront: 0.148,
        radiusZBack: 0.178,
        thickness: 0.010,
        centerLat: 0.0,
        halfWidthStart: 0.228,
        halfWidthMid: 0.215,
        halfWidthEnd: 0.170,
        phiStart: -0.96,
        phiEnd: 1.26,
        yCenterOffset: 0.042,
        zCenterOffset: -0.009,
        lengthSegments: 18,
        widthSegments: 4,
      ),
    );

    // TWIN BOLD RAISED BEVELED SIDE RIBS running all the way from the front brow edge over the dome!
    for (final side in [-1.0, 1.0]) {
      headBatch.add(
        suitStripeMat,
        SculptedGeometry.domeArchBandRaw(
          radiusX: 0.159,
          radiusY: 0.179,
          radiusZFront: 0.149,
          radiusZBack: 0.179,
          thickness: 0.011,
          centerLat: side * 0.46,
          halfWidthStart: 0.082,
          halfWidthMid: 0.080,
          halfWidthEnd: 0.064,
          phiStart: -1.52,
          phiEnd: 1.20,
          yCenterOffset: 0.042,
          zCenterOffset: -0.009,
          lengthSegments: 20,
          widthSegments: 4,
        ),
      );
    }

    // ---- LARGE SCULPTED ROUNDED DUAL-TONE EAR-CAPS FRAMING THE CHEEKS ----
    final earCollarRaw = SculptedGeometry.loftRaw(
      const [
        LoftRing(y: -0.024, rx: 0.070, rz: 0.074, superellipse: 2.06),
        LoftRing(y: 0.004, rx: 0.076, rz: 0.079, superellipse: 2.06),
        LoftRing(y: 0.024, rx: 0.069, rz: 0.071, superellipse: 2.05),
        LoftRing(y: 0.032, rx: 0.058, rz: 0.060, superellipse: 2.02),
      ],
      segments: 24,
    );
    final earDomeRaw = SculptedGeometry.sphereRaw(radius: 0.056, segments: 18, rings: 10);
    final earTrimRaw = SculptedGeometry.torusRaw(
      radius: 0.048,
      tubeRadius: 0.0045,
      radialSegments: 20,
      tubularSegments: 8,
    );
    for (final side in [-1.0, 1.0]) {
      final earMat = _compose(
        position: vm.Vector3(side * 0.137, 0.008, -0.005),
        rotation: vm.Quaternion.euler(0, 0, -side * (math.pi / 2 + 0.10)),
      );
      headBatch.add(secondaryMat, earCollarRaw, transform: earMat);
      headBatch.add(
        primaryDeepMat,
        earDomeRaw,
        transform: earMat *
            _compose(position: vm.Vector3(0, 0.024, 0), scale: vm.Vector3(1.0, 0.42, 1.0)),
      );
      headBatch.add(
        suitStripeMat,
        earTrimRaw,
        transform: earMat * _compose(position: vm.Vector3(0, 0.034, 0)),
      );
    }

    // ---- ICONIC SWEPT-BACK DARK ANIME HAIR SPIKES (exact upward-swept statue silhouette!) ----
    for (final side in [-1.0, 1.0]) {
      headBatch.add(
        hairFinMat,
        SculptedGeometry.animeSpikeRaw(
          length: 0.215,
          baseRadiusX: 0.025,
          baseRadiusZ: 0.032,
          curveX: side * 0.018,
          curveZ: -0.016,
          segments: 10,
        ),
        position: vm.Vector3(side * 0.088, -0.016, -0.104),
        rotation: vm.Quaternion.euler(side * 0.18, -1.36, -side * 0.62),
      );
      headBatch.add(
        hairFinMat,
        SculptedGeometry.animeSpikeRaw(
          length: 0.155,
          baseRadiusX: 0.019,
          baseRadiusZ: 0.024,
          curveX: side * 0.014,
          curveZ: -0.012,
          segments: 10,
        ),
        position: vm.Vector3(side * 0.082, -0.038, -0.106),
        rotation: vm.Quaternion.euler(side * 0.16, -1.48, -side * 0.72),
      );
    }
    headBatch.add(
      hairFinMat,
      SculptedGeometry.animeSpikeRaw(
        length: 0.125,
        baseRadiusX: 0.022,
        baseRadiusZ: 0.020,
        curveZ: -0.014,
        segments: 10,
      ),
      position: vm.Vector3(0, -0.034, -0.128),
      rotation: vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), -1.38),
    );

    // ---- RECESSED CURVED GLOSSY ANIME EYES OR CYBER VISOR ----
    if (profile.helmet == HelmetStyle.cyberVisor) {
      headBatch.add(
        smokedGlassMat,
        SculptedGeometry.armorShellRaw(
          radiusX: 0.134,
          radiusZ: 0.142,
          height: 0.062,
          thickness: 0.010,
          arcBottom: math.pi * 0.68,
          arcMid: math.pi * 0.74,
          arcTop: math.pi * 0.72,
          bulgeMid: 0.006,
          yBowBottom: -0.010,
          yBowTop: -0.004,
          centerRidge: 0.003,
          arcSegments: 16,
          heightSegments: 5,
        ),
        position: vm.Vector3(0, 0.002, 0.002),
      );
      headBatch.add(
        glowMat,
        SculptedGeometry.curvedBandRaw(
          radiusX: 0.140,
          radiusZ: 0.151,
          height: 0.014,
          thickness: 0.0045,
          arcRadians: math.pi * 0.56,
          yCurveBow: -0.006,
          segments: 18,
        ),
        position: vm.Vector3(0, 0.002, 0.006),
      );
    } else {
      final scleraMat = PhysicallyBasedMaterial()
        ..baseColorFactor = colorToLinearVec4(const Color(0xFFFCFDFF))
        ..metallicFactor = 0.0
        ..roughnessFactor = 0.22
        ..emissiveFactor = colorToHdrVec4(const Color(0xFFFFF8F2), intensity: 0.10);

      final irisMat = PhysicallyBasedMaterial()
        ..baseColorFactor = colorToLinearVec4(_scaleColor(profile.glowColor, 0.62))
        ..metallicFactor = 0.04
        ..roughnessFactor = 0.14
        ..clearcoat = kIsWeb ? 0.0 : 0.65
        ..clearcoatRoughness = 0.12
        ..emissiveFactor = colorToHdrVec4(profile.glowColor, intensity: 0.18);
      glowMaterials.add(irisMat);

      final pupilMat = PhysicallyBasedMaterial()
        ..baseColorFactor = colorToLinearVec4(const Color(0xFF0A1422))
        ..metallicFactor = 0.04
        ..roughnessFactor = 0.12
        ..clearcoat = kIsWeb ? 0.0 : 0.65
        ..clearcoatRoughness = 0.12;

      final lashMat = PhysicallyBasedMaterial()
        ..baseColorFactor = colorToLinearVec4(const Color(0xFF121524))
        ..metallicFactor = 0.02
        ..roughnessFactor = 0.60;

      // Multi-layered 4-tone Battle Network anime eyes: crisp outer sclera crescent, bold dark iris rim,
      // rich saturated mid-iris, luminous lower-iris bounce crescent, tall pupil, crisp visible upper eyelash & catchlights!
      final scleraRaw = SculptedGeometry.curvedOvalPatchRaw(
        radiusX: 0.0335,
        radiusY: 0.0385,
        curveRadiusX: 0.104,
        curveRadiusY: 0.158,
        rings: 3,
        segments: 18,
      );
      final irisLimbalRaw = SculptedGeometry.curvedOvalPatchRaw(
        radiusX: 0.0246,
        radiusY: 0.0342,
        curveRadiusX: 0.102,
        curveRadiusY: 0.156,
        rings: 3,
        segments: 16,
      );
      final irisRaw = SculptedGeometry.curvedOvalPatchRaw(
        radiusX: 0.0218,
        radiusY: 0.0310,
        curveRadiusX: 0.101,
        curveRadiusY: 0.155,
        rings: 3,
        segments: 16,
      );
      final irisLowerGlowRaw = SculptedGeometry.curvedOvalPatchRaw(
        radiusX: 0.0132,
        radiusY: 0.0082,
        curveRadiusX: 0.100,
        curveRadiusY: 0.154,
        rings: 2,
        segments: 12,
      );
      final pupilRaw = SculptedGeometry.curvedOvalPatchRaw(
        radiusX: 0.0114,
        radiusY: 0.0195,
        curveRadiusX: 0.099,
        curveRadiusY: 0.153,
        rings: 2,
        segments: 14,
      );
      final catchPrimaryRaw = SculptedGeometry.curvedOvalPatchRaw(
        radiusX: 0.0064,
        radiusY: 0.0098,
        curveRadiusX: 0.097,
        curveRadiusY: 0.150,
        rings: 1,
        segments: 8,
      );
      final catchSecondaryRaw = SculptedGeometry.curvedOvalPatchRaw(
        radiusX: 0.0030,
        radiusY: 0.0038,
        curveRadiusX: 0.097,
        curveRadiusY: 0.150,
        rings: 1,
        segments: 8,
      );
      final lashRaw = SculptedGeometry.curvedBandRaw(
        radiusX: 0.0345,
        radiusZ: 0.0195,
        height: 0.0065,
        thickness: 0.0040,
        arcRadians: math.pi * 0.88,
        yCurveBow: 0.0065,
        segments: 14,
      );

      for (final side in [-1.0, 1.0]) {
        final eyeMat = _compose(
          position: vm.Vector3(side * 0.0432, 0.000, 0.1112),
          rotation: vm.Quaternion.euler(side * 0.39, -0.045, -side * 0.04),
        );
        headBatch.add(scleraMat, scleraRaw, transform: eyeMat);
        headBatch.add(
          pupilMat,
          irisLimbalRaw,
          transform: eyeMat * _compose(position: vm.Vector3(-side * 0.0056, 0.0012, 0.0008)),
        );
        headBatch.add(
          irisMat,
          irisRaw,
          transform: eyeMat * _compose(position: vm.Vector3(-side * 0.0056, 0.0012, 0.0015)),
        );
        headBatch.add(
          glowMat,
          irisLowerGlowRaw,
          transform: eyeMat * _compose(position: vm.Vector3(-side * 0.0056, -0.0142, 0.0019)),
        );
        headBatch.add(
          pupilMat,
          pupilRaw,
          transform: eyeMat * _compose(position: vm.Vector3(-side * 0.0056, 0.0024, 0.0023)),
        );
        // Clearly visible crisp dark upper eyelash curve hugging the top arch of each eye!
        headBatch.add(
          lashMat,
          lashRaw,
          transform: eyeMat *
              _compose(
                position: vm.Vector3(side * 0.0015, 0.0250, -0.0145),
                rotation: vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), -side * 0.11),
              ),
        );
        headBatch.add(
          whiteCoreMat,
          catchPrimaryRaw,
          transform: eyeMat * _compose(position: vm.Vector3(-0.0092, 0.0122, 0.0033)),
        );
        headBatch.add(
          whiteCoreMat,
          catchSecondaryRaw,
          transform: eyeMat * _compose(position: vm.Vector3(0.0056, -0.0118, 0.0032)),
        );
      }
    }

    // ---- DISTINCT HELMET STYLE VARIATIONS ----
    switch (profile.helmet) {
      case HelmetStyle.aeroFin:
        headBatch.add(
          secondaryMat,
          SculptedGeometry.sweptBladeRaw(
            length: 0.11,
            rootChord: 0.056,
            tipChord: 0.018,
            thickness: 0.024,
            sweepZ: -0.06,
          ),
          position: vm.Vector3(0, 0.185, -0.055),
          rotation: vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), -1.22),
        );
      case HelmetStyle.samuraiCrest:
        final vFinRaw = SculptedGeometry.sweptBladeRaw(
          length: 0.21,
          rootChord: 0.044,
          tipChord: 0.010,
          thickness: 0.016,
          sweepZ: -0.05,
        );
        for (final side in [-1.0, 1.0]) {
          headBatch.add(
            accentCeramicMat,
            vFinRaw,
            position: vm.Vector3(side * 0.016, 0.088, 0.132),
            rotation: vm.Quaternion.euler(side * 0.22, -0.24, -side * 0.66),
          );
        }
        headBatch.add(
          glowMat,
          SculptedGeometry.sphereRaw(radius: 0.020, segments: 12, rings: 8),
          position: vm.Vector3(0, 0.082, 0.144),
          scale: vm.Vector3(0.85, 1.15, 0.55),
        );
      case HelmetStyle.cyberVisor:
        final antRaw = SculptedGeometry.sweptBladeRaw(
          length: 0.16,
          rootChord: 0.050,
          tipChord: 0.012,
          thickness: 0.016,
          sweepZ: -0.09,
        );
        for (final side in [-1.0, 1.0]) {
          headBatch.add(
            secondaryMat,
            antRaw,
            position: vm.Vector3(side * 0.062, 0.162, 0.020),
            rotation: vm.Quaternion.euler(0, -0.92, -side * 0.18),
          );
        }
        headBatch.add(
          primaryDeepMat,
          SculptedGeometry.curvedBandRaw(
            radiusX: 0.114,
            radiusZ: 0.124,
            height: 0.044,
            thickness: 0.012,
            arcRadians: math.pi * 0.56,
            topRadiusScale: 1.06,
            segments: 16,
          ),
          position: vm.Vector3(0, -0.072, 0.012),
        );
      case HelmetStyle.valkyrieCrown:
        final wingFinRaw = SculptedGeometry.sweptBladeRaw(
          length: 0.22,
          rootChord: 0.070,
          tipChord: 0.014,
          thickness: 0.016,
          sweepZ: -0.08,
        );
        for (final side in [-1.0, 1.0]) {
          headBatch.add(
            glowMat,
            wingFinRaw,
            position: vm.Vector3(side * 0.156, 0.032, -0.008),
            rotation: vm.Quaternion.euler(side * 0.18, -0.30, -side * 0.48),
          );
        }
        headBatch.add(
          accentCeramicMat,
          SculptedGeometry.curvedBandRaw(
            radiusX: 0.150,
            radiusZ: 0.152,
            height: 0.032,
            thickness: 0.011,
            arcRadians: math.pi * 0.54,
            yCurveBow: 0.018,
            segments: 16,
          ),
          position: vm.Vector3(0, 0.086, 0.004),
        );
      case HelmetStyle.stealthHood:
        headBatch.add(
          primaryDeepMat,
          SculptedGeometry.armorShellRaw(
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
            arcSegments: 16,
            heightSegments: 5,
          ),
          position: vm.Vector3(0, 0.115, 0.004),
        );
        headBatch.add(
          carbonUndersuitMat,
          SculptedGeometry.curvedBandRaw(
            radiusX: 0.116,
            radiusZ: 0.126,
            height: 0.064,
            thickness: 0.012,
            arcRadians: math.pi * 0.66,
            topRadiusScale: 1.04,
            yCurveBow: 0.010,
            segments: 16,
          ),
          position: vm.Vector3(0, -0.066, 0.010),
        );
    }
    headBatch.flushInto(headNode, prefix: 'head');

    // =========================================================================
    // 3. SLEEK SHOULDER CAPS, TAPERED ARMS, CRISP CUFFED GAUNTLETS, HANDS & WEAPONS
    // =========================================================================
    final shoulderX = 0.172 * torsoScaleX;
    final capScale = profile.chassis == ChassisStyle.aegis ? 1.08 : 1.0;

    final upperArmRaw = SculptedGeometry.loftRaw(
      const [
        LoftRing(y: -0.228, rx: 0.034, rzFront: 0.037, rzBack: 0.036, superellipse: 2.05),
        LoftRing(y: -0.155, rx: 0.039, rzFront: 0.044, rzBack: 0.042, zOffset: 0.002, superellipse: 2.05),
        LoftRing(y: -0.072, rx: 0.042, rzFront: 0.045, rzBack: 0.043, superellipse: 2.05),
        LoftRing(y: -0.008, rx: 0.038, rzFront: 0.040, rzBack: 0.039, superellipse: 2.05),
      ],
      segments: 20,
    );
    final elbowBallRaw = SculptedGeometry.sphereRaw(radius: 0.035, segments: 14, rings: 10);

    void attachSleekUpperArm(Node armPivot, double side) {
      final armBatch = MeshBatcher();
      armBatch.add(
        secondaryMat,
        SculptedGeometry.loftRaw(
          [
            LoftRing(
              y: -0.072 * capScale,
              rx: 0.049 * capScale,
              rzFront: 0.051 * capScale,
              rzBack: 0.050 * capScale,
              xOffset: side * 0.002,
              superellipse: 2.08,
              tiltX: -side * 0.010,
            ),
            LoftRing(
              y: -0.028 * capScale,
              rx: 0.054 * capScale,
              rzFront: 0.056 * capScale,
              rzBack: 0.054 * capScale,
              xOffset: side * 0.001,
              superellipse: 2.08,
              tiltX: -side * 0.011,
            ),
            LoftRing(
              y: 0.016 * capScale,
              rx: 0.052 * capScale,
              rzFront: 0.052 * capScale,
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
          segments: 20,
        ),
      );
      armBatch.add(carbonUndersuitMat, upperArmRaw);
      armBatch.add(carbonUndersuitMat, elbowBallRaw, position: vm.Vector3(0, -0.225, 0));
      armBatch.flushInto(armPivot, prefix: side < 0 ? 'l_arm' : 'r_arm');
    }

    // Batched sculpted humanoid gloved hand (palm + 4 curled fingers + thumb)
    void addStylizedGlovedFistToBatch(
      MeshBatcher batch,
      double side, {
      required vm.Vector3 handOffset,
    }) {
      final handMat = _compose(position: handOffset);
      batch.add(
        primaryMat,
        SculptedGeometry.loftRaw(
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
          segments: 16,
        ),
        transform: handMat,
      );

      const fingerLengths = [0.048, 0.052, 0.048, 0.040];
      const fingerZ = [0.028, 0.010, -0.008, -0.026];
      const fingerY = [-0.058, -0.060, -0.058, -0.054];
      for (var fi = 0; fi < 4; fi++) {
        final fLen = fingerLengths[fi];
        final fMat = handMat *
            _compose(
              position: vm.Vector3(side * 0.012, fingerY[fi], fingerZ[fi]),
              rotation: vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), -side * 0.36),
            );
        batch.add(
          primaryMat,
          SculptedGeometry.capsuleRaw(radius: 0.0115, height: fLen * 0.48, radialSegments: 8, capRings: 2),
          transform: fMat * _compose(position: vm.Vector3(0, -fLen * 0.24, 0)),
        );
        batch.add(
          primaryMat,
          SculptedGeometry.capsuleRaw(radius: 0.0105, height: fLen * 0.44, radialSegments: 8, capRings: 2),
          transform: fMat *
              _compose(
                position: vm.Vector3(-side * 0.014, -fLen * 0.56, 0),
                rotation: vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), -side * 0.85),
              ),
        );
      }

      final thumbMat = handMat *
          _compose(
            position: vm.Vector3(-side * 0.014, -0.032, 0.036),
            rotation: vm.Quaternion.euler(side * 0.32, -0.52, side * 0.48),
          );
      batch.add(
        primaryMat,
        SculptedGeometry.capsuleRaw(radius: 0.0135, height: 0.032, radialSegments: 8, capRings: 2),
        transform: thumbMat * _compose(position: vm.Vector3(0, -0.016, 0)),
      );
      batch.add(
        primaryMat,
        SculptedGeometry.capsuleRaw(radius: 0.0118, height: 0.024, radialSegments: 8, capRings: 2),
        transform: thumbMat *
            _compose(
              position: vm.Vector3(-side * 0.008, -0.036, 0.004),
              rotation: vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), side * 0.55),
            ),
      );
    }

    // Batched crisp chamfered cuffed forearm gauntlet
    void addCuffedGauntletToBatch(MeshBatcher batch, double side) {
      batch.add(
        primaryMat,
        SculptedGeometry.cuffCollarRaw(
          radiusX: 0.058,
          radiusZ: 0.060,
          height: 0.068,
          topFlare: 1.06,
          grooveDepth: 0.006,
          segments: 22,
        ),
        position: vm.Vector3(0, -0.044, 0),
      );
      batch.add(
        primaryMat,
        SculptedGeometry.loftRaw(
          const [
            LoftRing(y: -0.246, rx: 0.042, rzFront: 0.047, rzBack: 0.045, superellipse: 2.1),
            LoftRing(y: -0.160, rx: 0.052, rzFront: 0.056, rzBack: 0.054, superellipse: 2.1),
            LoftRing(y: -0.074, rx: 0.055, rzFront: 0.058, rzBack: 0.056, superellipse: 2.1),
          ],
          segments: 22,
        ),
      );
      batch.add(
        primaryDeepMat,
        SculptedGeometry.beveledPlateRaw(
          width: 0.010,
          height: 0.052,
          depth: 0.032,
          bevel: 0.003,
          superellipse: 3.4,
          segments: 10,
        ),
        position: vm.Vector3(side * 0.052, -0.138, 0.002),
      );
    }

    // ---- LEFT ARM ----
    final leftArmPivot = Node(name: 'left_arm')..position = vm.Vector3(-shoulderX, 0.358, 0.004);
    torsoPivot.add(leftArmPivot);
    attachSleekUpperArm(leftArmPivot, -1.0);

    final leftElbowPivot = Node(name: 'left_elbow')..position = vm.Vector3(0, -0.225, 0);
    leftArmPivot.add(leftElbowPivot);

    final leftForearmBatch = MeshBatcher();
    addCuffedGauntletToBatch(leftForearmBatch, -1.0);
    addStylizedGlovedFistToBatch(
      leftForearmBatch,
      -1.0,
      handOffset: vm.Vector3(0, -0.242, 0.002),
    );
    leftForearmBatch.flushInto(leftElbowPivot, prefix: 'l_forearm');

    // ---- RIGHT ARM (Symmetrical gloved gauntlet at rest; morphs to Mega Buster when firing/charging) ----
    final rightArmPivot = Node(name: 'right_arm')..position = vm.Vector3(shoulderX, 0.358, 0.004);
    torsoPivot.add(rightArmPivot);
    attachSleekUpperArm(rightArmPivot, 1.0);

    final rightElbowPivot = Node(name: 'right_elbow')..position = vm.Vector3(0, -0.225, 0);
    rightArmPivot.add(rightElbowPivot);

    final rightHandNode = Node(name: 'right_hand');
    rightElbowPivot.add(rightHandNode);
    final rightForearmBatch = MeshBatcher();
    addCuffedGauntletToBatch(rightForearmBatch, 1.0);
    addStylizedGlovedFistToBatch(
      rightForearmBatch,
      1.0,
      handOffset: vm.Vector3(0, -0.242, 0.002),
    );
    rightForearmBatch.flushInto(rightHandNode, prefix: 'r_forearm');

    final weaponNode = Node(name: 'weapon_rig')..position = vm.Vector3(0, -0.015, 0);
    rightElbowPivot.add(weaponNode);

    final busterMorphNode = Node(name: 'buster_morph')..visible = false;
    weaponNode.add(busterMorphNode);
    final busterBatch = MeshBatcher();
    busterBatch.add(
      primaryMat,
      SculptedGeometry.cuffCollarRaw(
        radiusX: 0.062,
        radiusZ: 0.064,
        height: 0.068,
        topFlare: 1.06,
        grooveDepth: 0.006,
        segments: 22,
      ),
      position: vm.Vector3(0, -0.032, 0),
    );
    busterBatch.add(
      darkMachinedMat,
      SculptedGeometry.loftRaw(
        const [
          LoftRing(y: -0.352, rx: 0.056, rz: 0.058, superellipse: 2.3, hardEdge: true),
          LoftRing(y: -0.300, rx: 0.068, rz: 0.070, superellipse: 2.2),
          LoftRing(y: -0.200, rx: 0.078, rz: 0.080, superellipse: 2.2),
          LoftRing(y: -0.115, rx: 0.074, rz: 0.076, superellipse: 2.2),
          LoftRing(y: -0.062, rx: 0.058, rz: 0.060, superellipse: 2.1),
        ],
        segments: 24,
      ),
    );
    final cowlRaw = SculptedGeometry.armorShellRaw(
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
      arcSegments: 14,
      heightSegments: 5,
    );
    for (final shroudAngle in [0.0, math.pi]) {
      busterBatch.add(
        primaryMat,
        cowlRaw,
        position: vm.Vector3(0, -0.202, 0),
        rotation: vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), shroudAngle),
      );
    }
    busterBatch.add(
      darkMachinedMat,
      SculptedGeometry.beveledPlateRaw(
        width: 0.020,
        height: 0.165,
        depth: 0.026,
        topWidthScale: 0.80,
        bevel: 0.004,
        superellipse: 2.8,
        segments: 10,
      ),
      position: vm.Vector3(0, -0.185, 0.092),
    );
    busterBatch.add(
      titaniumJointMat,
      SculptedGeometry.sweptBladeRaw(
        length: 0.155,
        rootChord: 0.032,
        tipChord: 0.010,
        thickness: 0.011,
        sweepZ: 0.014,
      ),
      position: vm.Vector3(0, -0.108, 0.096),
      rotation: vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi),
    );
    busterBatch.add(
      glowMat,
      SculptedGeometry.sphereRaw(radius: 0.0085, segments: 8, rings: 6),
      position: vm.Vector3(0, -0.264, 0.104),
    );
    final chamberRaw = SculptedGeometry.beveledPlateRaw(
      width: 0.012,
      height: 0.132,
      depth: 0.028,
      bevel: 0.003,
      superellipse: 2.8,
      segments: 8,
    );
    final filamentRaw = SculptedGeometry.beveledPlateRaw(
      width: 0.006,
      height: 0.114,
      depth: 0.010,
      bevel: 0.001,
      segments: 8,
    );
    final louverRaw = SculptedGeometry.beveledPlateRaw(
      width: 0.014,
      height: 0.011,
      depth: 0.044,
      bevel: 0.002,
      segments: 8,
    );
    for (final side in [-1.0, 1.0]) {
      busterBatch.add(glowMat, chamberRaw, position: vm.Vector3(side * 0.077, -0.198, 0));
      busterBatch.add(whiteCoreMat, filamentRaw, position: vm.Vector3(side * 0.082, -0.198, 0));
      for (final ribY in [-0.154, -0.198, -0.242]) {
        busterBatch.add(titaniumJointMat, louverRaw, position: vm.Vector3(side * 0.082, ribY, 0));
      }
    }
    busterBatch.add(
      secondaryMat,
      SculptedGeometry.loftRaw(
        const [
          LoftRing(y: -0.368, rx: 0.058, rz: 0.060, superellipse: 2.2, hardEdge: true),
          LoftRing(y: -0.352, rx: 0.069, rz: 0.071, superellipse: 2.2, hardEdge: true),
          LoftRing(y: -0.334, rx: 0.066, rz: 0.068, superellipse: 2.2),
        ],
        segments: 22,
      ),
    );
    busterBatch.add(
      titaniumJointMat,
      SculptedGeometry.loftRaw(
        const [
          LoftRing(y: -0.380, rx: 0.050, rz: 0.052, superellipse: 2.15, hardEdge: true),
          LoftRing(y: -0.356, rx: 0.053, rz: 0.055, superellipse: 2.15),
        ],
        segments: 20,
      ),
    );
    busterBatch.add(
      darkMachinedMat,
      SculptedGeometry.cylinderRaw(
        bottomRadius: 0.043,
        topRadius: 0.043,
        height: 0.022,
        radialSegments: 18,
      ),
      position: vm.Vector3(0, -0.371, 0),
    );
    busterBatch.add(
      glowMat,
      SculptedGeometry.sphereRaw(radius: 0.036, segments: 14, rings: 10),
      position: vm.Vector3(0, -0.373, 0),
      scale: vm.Vector3(1.0, 0.48, 1.0),
    );
    busterBatch.add(
      whiteCoreMat,
      SculptedGeometry.sphereRaw(radius: 0.020, segments: 10, rings: 8),
      position: vm.Vector3(0, -0.379, 0),
      scale: vm.Vector3(1.0, 0.40, 1.0),
    );
    busterBatch.flushInto(busterMorphNode, prefix: 'buster');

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
    final backBatch = MeshBatcher();

    void addCompactReferenceBackpackToBatch(MeshBatcher batch, {double scale = 1.0}) {
      batch.add(
        primaryDeepMat,
        SculptedGeometry.loftRaw(
          [
            LoftRing(y: -0.075 * scale, rx: 0.068 * scale, rzFront: 0.020 * scale, rzBack: 0.036 * scale, superellipse: 2.15),
            LoftRing(y: 0.015 * scale, rx: 0.082 * scale, rzFront: 0.024 * scale, rzBack: 0.044 * scale, superellipse: 2.15),
            LoftRing(y: 0.082 * scale, rx: 0.062 * scale, rzFront: 0.018 * scale, rzBack: 0.030 * scale, superellipse: 2.1),
          ],
          segments: 18,
        ),
      );
      final podRaw = SculptedGeometry.loftRaw(
        [
          LoftRing(y: -0.095 * scale, rx: 0.032 * scale, rz: 0.034 * scale, superellipse: 2.08),
          LoftRing(y: -0.035 * scale, rx: 0.038 * scale, rz: 0.040 * scale, superellipse: 2.08),
          LoftRing(y: 0.065 * scale, rx: 0.034 * scale, rz: 0.036 * scale, superellipse: 2.08),
          LoftRing(y: 0.112 * scale, rx: 0.024 * scale, rz: 0.026 * scale, superellipse: 2.05),
        ],
        segments: 16,
      );
      final topRimRaw = SculptedGeometry.torusRaw(
        radius: 0.024 * scale,
        tubeRadius: 0.005 * scale,
        radialSegments: 14,
        tubularSegments: 6,
      );
      final botRimRaw = SculptedGeometry.torusRaw(
        radius: 0.028 * scale,
        tubeRadius: 0.006 * scale,
        radialSegments: 14,
        tubularSegments: 6,
      );
      final jetCoreRaw = SculptedGeometry.sphereRaw(radius: 0.022 * scale, segments: 10, rings: 8);
      for (final side in [-1.0, 1.0]) {
        final podMat = _compose(
          position: vm.Vector3(side * 0.066 * scale, 0.018 * scale, -0.038 * scale),
          rotation: vm.Quaternion.euler(0, 0.22, -side * 0.20),
        );
        batch.add(primaryMat, podRaw, transform: podMat);
        batch.add(
          secondaryMat,
          topRimRaw,
          transform: podMat * _compose(position: vm.Vector3(0, 0.106 * scale, 0)),
        );
        batch.add(
          secondaryMat,
          botRimRaw,
          transform: podMat * _compose(position: vm.Vector3(0, -0.092 * scale, 0)),
        );
        batch.add(
          glowMat,
          jetCoreRaw,
          transform: podMat * _compose(position: vm.Vector3(0, -0.096 * scale, 0)),
        );
      }
    }

    switch (profile.backModule) {
      case BackModuleStyle.none:
        addCompactReferenceBackpackToBatch(backBatch, scale: 0.84);
      case BackModuleStyle.jetThrusters:
        addCompactReferenceBackpackToBatch(backBatch, scale: 1.06);
        final wingletRaw = SculptedGeometry.beveledPlateRaw(
          width: 0.014,
          height: 0.082,
          depth: 0.036,
          topWidthScale: 0.65,
          topDepthScale: 0.58,
          bevel: 0.003,
          superellipse: 2.6,
          segments: 10,
        );
        for (final side in [-1.0, 1.0]) {
          backBatch.add(
            secondaryMat,
            wingletRaw,
            position: vm.Vector3(side * 0.104, 0.022, -0.044),
            rotation: vm.Quaternion.euler(0, 0.22, -side * 0.20),
          );
        }
      case BackModuleStyle.holoWings:
        addCompactReferenceBackpackToBatch(backBatch, scale: 0.78);
        final wingMat = PhysicallyBasedMaterial()
          ..baseColorFactor = colorToLinearVec4(profile.glowColor, alphaOverride: 0.50)
          ..emissiveFactor = colorToHdrVec4(profile.glowColor, intensity: 0.72)
          ..alphaMode = AlphaMode.blend
          ..metallicFactor = 0.0
          ..roughnessFactor = 0.16;
        glowMaterials.add(wingMat);
        final upperWingRaw = SculptedGeometry.sweptBladeRaw(
          length: 0.56,
          rootChord: 0.14,
          tipChord: 0.024,
          thickness: 0.018,
          sweepZ: -0.12,
        );
        final lowerWingRaw = SculptedGeometry.sweptBladeRaw(
          length: 0.38,
          rootChord: 0.10,
          tipChord: 0.016,
          thickness: 0.014,
          sweepZ: -0.08,
        );
        for (final side in [-1.0, 1.0]) {
          backBatch.add(
            wingMat,
            upperWingRaw,
            position: vm.Vector3(side * 0.065, 0.055, -0.04),
            rotation: vm.Quaternion.euler(side * 0.24, -0.10, -side * 1.16),
          );
          backBatch.add(
            wingMat,
            lowerWingRaw,
            position: vm.Vector3(side * 0.058, -0.032, -0.04),
            rotation: vm.Quaternion.euler(side * 0.18, -0.08, -side * 1.46),
          );
        }
      case BackModuleStyle.dataHalo:
        backModuleNode.position = vm.Vector3(0, 0.35, -0.18);
        final haloRot = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi / 2);
        backBatch.add(
          secondaryMat,
          SculptedGeometry.torusRaw(radius: 0.32, tubeRadius: 0.015, radialSegments: 26, tubularSegments: 10),
          rotation: haloRot,
        );
        backBatch.add(
          glowMat,
          SculptedGeometry.torusRaw(radius: 0.28, tubeRadius: 0.010, radialSegments: 24, tubularSegments: 8),
          rotation: haloRot,
        );
        final crystalRaw = SculptedGeometry.sphereRaw(radius: 0.038, segments: 8, rings: 6);
        for (var i = 0; i < 4; i++) {
          final a = i * math.pi / 2;
          backBatch.add(
            accentCeramicMat,
            crystalRaw,
            position: vm.Vector3(math.cos(a) * 0.32, math.sin(a) * 0.32, 0),
          );
        }
      case BackModuleStyle.shieldCape:
        backModuleNode.position = vm.Vector3(0, 0.382, -0.084 * chestDepthScale);
        final capeFabricMat = PhysicallyBasedMaterial()
          ..baseColorFactor = colorToLinearVec4(profile.primaryColor)
          ..metallicFactor = 0.02
          ..roughnessFactor = 0.82
          ..clearcoat = 0.0;
        armorMaterials.add(capeFabricMat);

        // Deeply pleated draped cloth cape (24×12: ~50% fewer tris while keeping silky dramatic pleats!)
        backBatch.add(
          capeFabricMat,
          SculptedGeometry.drapedCapeRaw(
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
            widthSegments: 24,
            heightSegments: 12,
          ),
        );
        // Stitched metallic accent hem trim + shoulder collar clasp merged into 1 secondaryMat draw call!
        backBatch.add(
          secondaryMat,
          SculptedGeometry.drapedCapeHemTrimRaw(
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
            widthSegments: 24,
          ),
        );
        backBatch.add(
          secondaryMat,
          SculptedGeometry.curvedBandRaw(
            radiusX: 0.120 * torsoScaleX,
            radiusZ: 0.094 * chestDepthScale,
            height: 0.028,
            thickness: 0.009,
            arcRadians: math.pi * 1.18,
            yCurveBow: -0.008,
            segments: 18,
          ),
          position: vm.Vector3(0, 0.012, 0.082 * chestDepthScale),
          rotation: vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), math.pi),
        );
    }
    backBatch.flushInto(backModuleNode, prefix: 'back');

    // =========================================================================
    // 5. ANATOMICAL HUMANOID LEGS, OUTER STRIPES & SCULPTED ATHLETIC CYBER BOOTS
    // =========================================================================
    final kneeJointRaw = SculptedGeometry.sphereRaw(radius: 0.044, segments: 14, rings: 10);
    final bootCuffRaw = SculptedGeometry.cuffCollarRaw(
      radiusX: 0.072,
      radiusZ: 0.076,
      height: 0.084,
      topFlare: 1.07,
      grooveDepth: 0.007,
      segments: 24,
    );
    final bootUpperRaw = SculptedGeometry.loftRaw(
      const [
        LoftRing(y: -0.432, rx: 0.064, rzFront: 0.138, rzBack: 0.068, zOffset: 0.032, superellipse: 2.18, hardEdge: true),
        LoftRing(y: -0.410, rx: 0.064, rzFront: 0.134, rzBack: 0.070, zOffset: 0.030, superellipse: 2.10, frontRidge: 0.008),
        LoftRing(y: -0.386, rx: 0.058, rzFront: 0.112, rzBack: 0.066, zOffset: 0.022, superellipse: 2.08, tiltZ: -0.012),
        LoftRing(y: -0.358, rx: 0.050, rzFront: 0.072, rzBack: 0.058, zOffset: 0.010, superellipse: 2.06, tiltZ: -0.010),
        LoftRing(y: -0.318, rx: 0.046, rzFront: 0.052, rzBack: 0.050, zOffset: 0.002, superellipse: 2.05),
        LoftRing(y: -0.242, rx: 0.056, rzFront: 0.058, rzBack: 0.066, zOffset: -0.006, superellipse: 2.06, frontRidge: 0.005),
        LoftRing(y: -0.155, rx: 0.066, rzFront: 0.066, rzBack: 0.080, zOffset: -0.008, superellipse: 2.08, frontRidge: 0.006),
        LoftRing(y: -0.086, rx: 0.068, rzFront: 0.072, rzBack: 0.074, zOffset: -0.002, superellipse: 2.08),
      ],
      segments: 24,
    );
    final bootPanelRaw = SculptedGeometry.beveledPlateRaw(
      width: 0.038,
      height: 0.058,
      depth: 0.010,
      bevel: 0.003,
      superellipse: 3.4,
      segments: 10,
    );
    final ankleDiscRaw = SculptedGeometry.cylinderRaw(
      bottomRadius: 0.015,
      topRadius: 0.014,
      height: 0.008,
      radialSegments: 12,
    );
    final outsoleForefootRaw = SculptedGeometry.loftRaw(
      const [
        LoftRing(y: -0.450, rx: 0.064, rzFront: 0.084, rzBack: 0.064, zOffset: 0.086, superellipse: 2.25, tiltZ: 0.006, hardEdge: true),
        LoftRing(y: -0.431, rx: 0.065, rzFront: 0.086, rzBack: 0.066, zOffset: 0.086, superellipse: 2.22),
      ],
      segments: 20,
    );
    final outsoleArchRaw = SculptedGeometry.beveledPlateRaw(
      width: 0.104,
      height: 0.014,
      depth: 0.068,
      bevel: 0.003,
      superellipse: 2.4,
      segments: 10,
    );
    final outsoleHeelRaw = SculptedGeometry.loftRaw(
      const [
        LoftRing(y: -0.450, rx: 0.058, rzFront: 0.042, rzBack: 0.046, zOffset: 0.008, superellipse: 2.25, hardEdge: true),
        LoftRing(y: -0.431, rx: 0.060, rzFront: 0.044, rzBack: 0.048, zOffset: 0.008, superellipse: 2.22),
      ],
      segments: 18,
    );

    ({Node hip, Node knee}) buildLeg(String name, double side) {
      final hip = Node(name: name)..position = vm.Vector3(side * 0.080, 0.785, -0.004);
      final hipBatch = MeshBatcher();

      hipBatch.add(
        carbonUndersuitMat,
        SculptedGeometry.loftRaw(
          [
            const LoftRing(y: -0.340, rx: 0.044, rzFront: 0.050, rzBack: 0.045, zOffset: 0.004, superellipse: 2.04),
            const LoftRing(y: -0.265, rx: 0.049, rzFront: 0.056, rzBack: 0.050, zOffset: 0.006, superellipse: 2.04),
            LoftRing(y: -0.155, rx: 0.058, rzFront: 0.068, rzBack: 0.062, xOffset: side * 0.002, zOffset: 0.006, superellipse: 2.04, frontRidge: 0.006),
            LoftRing(y: -0.040, rx: 0.065, rzFront: 0.074, rzBack: 0.078, xOffset: side * 0.002, zOffset: -0.002, superellipse: 2.04),
            LoftRing(y: 0.046, rx: 0.064, rzFront: 0.074, rzBack: 0.078, xOffset: -side * 0.004, zOffset: -0.004, superellipse: 2.04),
          ],
          segments: 22,
        ),
      );
      hipBatch.add(carbonUndersuitMat, kneeJointRaw, position: vm.Vector3(0, -0.335, 0.004));
      hipBatch.add(
        suitStripeMat,
        SculptedGeometry.contourStripRaw(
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
          arcSegments: 5,
        ),
      );
      hipBatch.flushInto(hip, prefix: '${name}_thigh');

      // Articulated knee pivot parenting the batched continuous sculpted athletic cyber boot
      final knee = Node(name: '${name}_knee')..position = vm.Vector3(0, -0.335, 0.004);
      hip.add(knee);
      final kneeBatch = MeshBatcher();

      kneeBatch.add(primaryMat, bootCuffRaw, position: vm.Vector3(0, -0.048, -0.002));
      kneeBatch.add(primaryMat, bootUpperRaw);
      kneeBatch.add(
        primaryDeepMat,
        bootPanelRaw,
        position: vm.Vector3(side * 0.030, -0.152, 0.056),
        rotation: vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), side * 0.48),
      );
      kneeBatch.add(
        titaniumJointMat,
        ankleDiscRaw,
        position: vm.Vector3(side * 0.047, -0.332, 0.002),
        rotation: vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), -side * math.pi / 2),
      );
      kneeBatch.add(outsoleMat, outsoleForefootRaw);
      kneeBatch.add(outsoleMat, outsoleArchRaw, position: vm.Vector3(0, -0.437, 0.024));
      kneeBatch.add(outsoleMat, outsoleHeelRaw);
      kneeBatch.flushInto(knee, prefix: '${name}_boot');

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

    final blenderBarrier = NaviModelAssets.clonePart(
      'Vfx_BarrierDome',
      flipZForward: false,
      reskin: (matName, orig) {
        if (matName.startsWith('Inv_CyanAura')) return barrierMat;
        if (matName.startsWith('Inv_CyanGlow')) return glowMat;
        return orig;
      },
    );
    final Node barrierNode;
    if (blenderBarrier != null) {
      barrierNode = Node(name: 'barrier_dome')
        ..position = vm.Vector3(0, 0.0, 0)
        ..scale = vm.Vector3.all(1.80)
        ..visible = false;
      barrierNode.add(blenderBarrier);
    } else {
      barrierNode = Node(
        name: 'barrier_dome',
        mesh: Mesh(_sharedBarrierGeo, barrierMat),
      )
        ..position = vm.Vector3(0, 0.90, 0)
        ..visible = false;
    }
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
      mesh: Mesh(_sharedChargeShellGeo, chargeFullShellMat),
    )
      ..position = vm.Vector3(0, 0.05, 0)
      ..visible = false;
    root.add(chargeFullShellNode);

    // Buster muzzle charge anchor: radial energy streaks pull straight into the barrel tip!
    final muzzleChargeNode = Node(name: 'muzzle_charge')
      ..position = vm.Vector3(0, -0.422, 0)
      ..visible = false;
    final muzzleOrbNode = Node(mesh: Mesh(_sharedMuzzleOrbGeo, muzzleCoreMat));
    muzzleChargeNode.add(muzzleOrbNode);
    final muzzleRingNode = Node(mesh: Mesh(_sharedMuzzleRingGeo, chargeRingMat))..visible = false;
    muzzleChargeNode.add(muzzleRingNode);

    // 12 sleek elongated energy streaks sucked straight inward into the buster muzzle
    final chargeGatherMotes = <Node>[];
    for (var i = 0; i < 12; i++) {
      final streak = Node(mesh: Mesh(_sharedStreakGeo, chargeGatherMat))..visible = false;
      muzzleChargeNode.add(streak);
      chargeGatherMotes.add(streak);
    }
    weaponNode.add(muzzleChargeNode);

    final focusRingA = Node(
      name: 'focus_ring_a',
      mesh: Mesh(_sharedFocusRingAGeo, glowMat),
    )
      ..position = vm.Vector3(0, 0.96, 0)
      ..visible = false;
    final focusRingB = Node(
      name: 'focus_ring_b',
      mesh: Mesh(_sharedFocusRingBGeo, chargeRingMat),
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
      rightHandNode: rightHandNode,
      busterMorphNode: busterMorphNode,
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
