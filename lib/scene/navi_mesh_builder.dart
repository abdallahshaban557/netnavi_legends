import 'dart:math' as math;
import 'package:flutter_scene/scene.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vector_math/vector_math.dart' as vm;
import 'package:netnavi_legends/models/assistant_models.dart';
import 'package:netnavi_legends/models/navi_models.dart';

/// Holds live references to an articulated 3D NetNavi node hierarchy so the
/// game loop can smoothly animate breathing, dashing, buster shots, blade
/// swings, charging aura, barriers, hit flashes, and PET assistant emotes.
class NaviRig {
  NaviRig({
    required this.root,
    required this.bodyPivot,
    required this.headNode,
    required this.leftArmPivot,
    required this.rightArmPivot,
    required this.leftLegPivot,
    required this.rightLegPivot,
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
  final Node headNode;
  final Node leftArmPivot;
  final Node rightArmPivot;
  final Node leftLegPivot;
  final Node rightLegPivot;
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

  /// Updates the articulated 3D pose for combat or assistant presentation.
  void animate({
    required double time,
    double busterRecoil = 0.0,
    double swordSwing = 0.0,
    double hitFlash = 0.0,
    double chargeRatio = 0.0,
    bool hasBarrier = false,
    bool isReflector = false,
    double moveDash = 0.0,
    double dashDirX = 0.0,
    NaviEmote emote = NaviEmote.idle,
    double emoteTimer = 0.0,
    bool defeated = false,
  }) {
    if (defeated) {
      bodyPivot.position = vm.Vector3(0, 0.2, 0);
      bodyPivot.rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), 0.75);
      bodyPivot.scale = vm.Vector3.all(0.75);
      barrierNode.visible = false;
      chargeAuraNode.visible = false;
      return;
    }

    // Base cyber hover & breathing bob
    final bob = math.sin(time * 3.6) * 0.045;
    final dashHop = math.sin(moveDash * math.pi) * 0.16;
    final celebrateHop = emote == NaviEmote.celebrate && emoteTimer > 0
        ? math.sin(emoteTimer * 10.0).abs() * 0.18
        : 0.0;

    bodyPivot.position = vm.Vector3(0, bob + dashHop + celebrateHop, 0);
    bodyPivot.scale = vm.Vector3.all(1.0);

    // Subtle heroic lean into dashes or hits
    final tiltZ = (-dashDirX * moveDash * 0.24) +
        (hitFlash > 0 ? math.sin(time * 55) * 0.14 * hitFlash : 0.0);
    final tiltX = hitFlash > 0 ? -0.22 * hitFlash : 0.03 * math.sin(time * 2.2);
    bodyPivot.rotation = vm.Quaternion.euler(0, tiltX, tiltZ);

    // Head subtle look & scan motion
    double headYaw = math.sin(time * 1.4) * 0.14;
    double headPitch = math.sin(time * 2.0) * 0.05;
    if (emote == NaviEmote.scan && emoteTimer > 0) {
      headYaw = math.sin(time * 6.0) * 0.48;
      headPitch = -0.10;
    } else if (emote == NaviEmote.wave && emoteTimer > 0) {
      headYaw = 0.18;
      headPitch = -0.06;
    }
    headNode.rotation = vm.Quaternion.euler(headYaw, headPitch, 0);

    // Right arm (weapon arm): aim forward during buster shot, slash during sword
    if (swordSwing > 0.01) {
      final swingAngle = -1.3 + (1.0 - swordSwing) * 2.5;
      rightArmPivot.rotation = vm.Quaternion.euler(swingAngle, -1.25, -0.35);
    } else if (busterRecoil > 0.01 || chargeRatio > 0.05) {
      final kick = -1.45 - busterRecoil * 0.22;
      rightArmPivot.rotation = vm.Quaternion.euler(0, kick, 0.05);
    } else if (emote == NaviEmote.charge && emoteTimer > 0) {
      rightArmPivot.rotation = vm.Quaternion.euler(0.25, -1.35, 0.15);
    } else {
      rightArmPivot.rotation = vm.Quaternion.euler(
        0,
        -0.25 + math.sin(time * 3.6) * 0.08,
        0.10,
      );
    }

    // Left arm: wave / guard / balance
    if (emote == NaviEmote.wave && emoteTimer > 0) {
      final waveOsc = math.sin(time * 14.0) * 0.35;
      leftArmPivot.rotation = vm.Quaternion.euler(0, -0.3, -2.55 + waveOsc);
    } else if (emote == NaviEmote.celebrate && emoteTimer > 0) {
      leftArmPivot.rotation = vm.Quaternion.euler(0, -0.2, -2.7);
      rightArmPivot.rotation = vm.Quaternion.euler(0, -0.2, 2.7);
    } else if (emote == NaviEmote.focusSync) {
      leftArmPivot.rotation = vm.Quaternion.euler(0.35, -0.85, -0.3);
      rightArmPivot.rotation = vm.Quaternion.euler(-0.35, -0.85, 0.3);
    } else {
      leftArmPivot.rotation = vm.Quaternion.euler(
        0,
        0.20 - math.sin(time * 3.6) * 0.08,
        -0.12,
      );
    }

    // Legs subtle athletic stance / dash stride
    final legSwing = moveDash * 0.42;
    leftLegPivot.rotation = vm.Quaternion.euler(0, legSwing, -0.05);
    rightLegPivot.rotation = vm.Quaternion.euler(0, -legSwing, 0.05);

    // Back module gentle animation (thruster pulse / halo spin / wings flutter)
    if (backModuleNode.name == 'back_halo') {
      backModuleNode.rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), time * 1.8);
    } else if (backModuleNode.name == 'back_wings') {
      final wingPulse = 1.0 + math.sin(time * 4.5) * 0.06;
      backModuleNode.scale = vm.Vector3(wingPulse, 1.0, 1.0);
    }

    // Base cyber ring spin
    baseRingNode.rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), time * 1.4);

    // Barrier dome
    barrierNode.visible = hasBarrier || isReflector;
    if (barrierNode.visible) {
      final pulse = 1.0 + math.sin(time * 8.0) * 0.04;
      barrierNode.scale = vm.Vector3.all(pulse);
      barrierNode.rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), time * 2.2);
    }

    // Charge aura
    chargeAuraNode.visible = chargeRatio > 0.08;
    if (chargeAuraNode.visible) {
      final auraScale = 0.55 + chargeRatio * 0.75 + math.sin(time * 22.0) * 0.08;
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

    // Hit flash highlight on root node (uses flutter_scene native outline/emissive)
    if (hitFlash > 0.05) {
      final flashVec = vm.Vector4(3.2 * hitFlash, 0.8 * hitFlash, 0.8 * hitFlash, 1.0);
      for (final m in armorMaterials) {
        m.emissiveFactor = flashVec;
      }
    } else {
      final zero = vm.Vector4(0, 0, 0, 1);
      for (final m in armorMaterials) {
        m.emissiveFactor = zero;
      }
    }

    // Pulse emissive core slightly brighter when charging or celebrating
    final glowBoost = 2.0 + chargeRatio * 2.5 + (emote == NaviEmote.focusSync ? 1.2 : 0.0);
    final hdr = colorToHdrVec4(baseGlowColor, intensity: glowBoost);
    for (final gm in glowMaterials) {
      gm.emissiveFactor = hdr;
    }
  }
}

/// Procedurally constructs a stylized, articulated 3D NetNavi in `flutter_scene`
/// from any [NetNaviProfile] — no external `.glb` needed, instant live edits!
class NaviMeshBuilder {
  static NaviRig build(NetNaviProfile profile) {
    final primaryMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(profile.primaryColor)
      ..metallicFactor = profile.metallic
      ..roughnessFactor = profile.roughness;

    final secondaryMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(profile.secondaryColor)
      ..metallicFactor = (profile.metallic * 0.85).clamp(0.1, 0.95)
      ..roughnessFactor = (profile.roughness + 0.14).clamp(0.15, 0.9);

    final darkJointMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF141B2D))
      ..metallicFactor = 0.55
      ..roughnessFactor = 0.48;

    final faceSkinMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFFF3D2B8))
      ..metallicFactor = 0.05
      ..roughnessFactor = 0.62;

    final glowMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(profile.glowColor)
      ..metallicFactor = 0.1
      ..roughnessFactor = 0.2
      ..emissiveFactor = colorToHdrVec4(profile.glowColor, intensity: 2.3);

    final accentWhiteMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFFE6F0FA))
      ..metallicFactor = 0.35
      ..roughnessFactor = 0.25;

    final armorMaterials = [primaryMat, secondaryMat];
    final glowMaterials = [glowMat];

    final root = Node(name: 'navi_${profile.id}');
    final bodyPivot = Node(name: 'body_pivot');
    root.add(bodyPivot);

    // Subtle underfoot glowing cyber-data ring
    final baseRingNode = Node(
      name: 'base_ring',
      mesh: Mesh(
        TorusGeometry(radius: 0.44, tubeRadius: 0.022, radialSegments: 24, tubularSegments: 10),
        glowMat,
      ),
    )..position = vm.Vector3(0, 0.04, 0);
    root.add(baseRingNode);

    // ---- TORSO & PELVIS ----
    final torsoScaleX = switch (profile.chassis) {
      ChassisStyle.aegis => 1.22,
      ChassisStyle.phantom => 0.86,
      ChassisStyle.striker => 1.0,
      ChassisStyle.techCore => 1.06,
    };

    final pelvis = Node(
      name: 'pelvis',
      mesh: Mesh(CuboidGeometry(vm.Vector3(0.36 * torsoScaleX, 0.16, 0.24)), secondaryMat),
    )..position = vm.Vector3(0, 0.62, 0);
    bodyPivot.add(pelvis);

    // Glowing belt buckle
    pelvis.add(
      Node(
        mesh: Mesh(CuboidGeometry(vm.Vector3(0.11, 0.08, 0.06)), glowMat),
      )..position = vm.Vector3(0, 0.0, 0.13),
    );

    final waist = Node(
      mesh: Mesh(
        CylinderGeometry(bottomRadius: 0.14 * torsoScaleX, topRadius: 0.17 * torsoScaleX, height: 0.18, radialSegments: 16),
        darkJointMat,
      ),
    )..position = vm.Vector3(0, 0.76, 0);
    bodyPivot.add(waist);

    final chest = Node(
      name: 'chest',
      mesh: Mesh(
        CuboidGeometry(vm.Vector3(0.46 * torsoScaleX, 0.36, 0.28)),
        primaryMat,
      ),
    )..position = vm.Vector3(0, 0.98, 0);
    bodyPivot.add(chest);

    // Chest armor detail & Navi Emblem Core
    if (profile.chassis == ChassisStyle.aegis) {
      // Heavy angled collar & armored breastplate
      chest.add(
        Node(
          mesh: Mesh(CuboidGeometry(vm.Vector3(0.56, 0.14, 0.34)), secondaryMat),
        )..position = vm.Vector3(0, 0.14, 0.01),
      );
      chest.add(
        Node(
          mesh: Mesh(CuboidGeometry(vm.Vector3(0.24, 0.18, 0.06)), glowMat),
        )..position = vm.Vector3(0, 0.0, 0.16),
      );
    } else if (profile.chassis == ChassisStyle.techCore) {
      // Exposed glowing circular cyber reactor
      chest.add(
        Node(
          mesh: Mesh(TorusGeometry(radius: 0.11, tubeRadius: 0.025, radialSegments: 20, tubularSegments: 10), secondaryMat),
        )
          ..position = vm.Vector3(0, 0.02, 0.15)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi / 2),
      );
      chest.add(
        Node(
          mesh: Mesh(SphereGeometry(radius: 0.085, segments: 16, rings: 12), glowMat),
        )..position = vm.Vector3(0, 0.02, 0.15),
      );
    } else {
      // Classic MegaMan-style glowing emblem disc on chest
      chest.add(
        Node(
          mesh: Mesh(
            CylinderGeometry(bottomRadius: 0.095, topRadius: 0.095, height: 0.05, radialSegments: 18),
            glowMat,
          ),
        )
          ..position = vm.Vector3(0, 0.02, 0.15)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi / 2),
      );
      // Side cyber trim strips
      chest.add(
        Node(
          mesh: Mesh(CuboidGeometry(vm.Vector3(0.06, 0.24, 0.30)), secondaryMat),
        )..position = vm.Vector3(-0.19 * torsoScaleX, 0.0, 0.0),
      );
      chest.add(
        Node(
          mesh: Mesh(CuboidGeometry(vm.Vector3(0.06, 0.24, 0.30)), secondaryMat),
        )..position = vm.Vector3(0.19 * torsoScaleX, 0.0, 0.0),
      );
    }

    // ---- HEAD & CUSTOM HELMET ----
    final headNode = Node(name: 'head')..position = vm.Vector3(0, 1.34, 0);
    bodyPivot.add(headNode);

    // Neck
    headNode.add(
      Node(
        mesh: Mesh(CylinderGeometry(bottomRadius: 0.08, topRadius: 0.075, height: 0.12, radialSegments: 14), darkJointMat),
      )..position = vm.Vector3(0, -0.14, 0),
    );

    // Inner head sphere (face)
    headNode.add(
      Node(
        mesh: Mesh(SphereGeometry(radius: 0.19, segments: 20, rings: 14), faceSkinMat),
      )..position = vm.Vector3(0, 0.0, 0.02),
    );

    // Outer armored helmet shell
    headNode.add(
      Node(
        mesh: Mesh(SphereGeometry(radius: 0.225, segments: 22, rings: 16), primaryMat),
      )..position = vm.Vector3(0, 0.03, -0.025),
    );

    // Iconic ear-pods on left & right of helmet
    for (final side in [-1.0, 1.0]) {
      headNode.add(
        Node(
          mesh: Mesh(CylinderGeometry(bottomRadius: 0.085, topRadius: 0.07, height: 0.07, radialSegments: 16), secondaryMat),
        )
          ..position = vm.Vector3(side * 0.215, 0.01, -0.01)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), math.pi / 2),
      );
      headNode.add(
        Node(
          mesh: Mesh(CylinderGeometry(bottomRadius: 0.048, topRadius: 0.048, height: 0.025, radialSegments: 14), glowMat),
        )
          ..position = vm.Vector3(side * 0.252, 0.01, -0.01)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), math.pi / 2),
      );
    }

    // Glowing eyes or visor depending on HelmetStyle
    if (profile.helmet == HelmetStyle.cyberVisor ||
        profile.helmet == HelmetStyle.samuraiCrest) {
      // Sleek glowing wraparound visor
      headNode.add(
        Node(
          mesh: Mesh(CuboidGeometry(vm.Vector3(0.32, 0.075, 0.12)), glowMat),
        )..position = vm.Vector3(0, 0.02, 0.175),
      );
    } else {
      // Expressive glowing cyber eyes
      for (final side in [-1.0, 1.0]) {
        headNode.add(
          Node(
            mesh: Mesh(CuboidGeometry(vm.Vector3(0.068, 0.055, 0.03)), glowMat),
          )..position = vm.Vector3(side * 0.072, 0.015, 0.20),
        );
      }
    }

    // Custom Helmet Crest geometry
    switch (profile.helmet) {
      case HelmetStyle.aeroFin:
        // Classic MegaMan central forehead ridge & brow trim
        headNode.add(
          Node(
            mesh: Mesh(CuboidGeometry(vm.Vector3(0.075, 0.11, 0.34)), secondaryMat),
          )..position = vm.Vector3(0, 0.21, 0.01),
        );
        headNode.add(
          Node(
            mesh: Mesh(CuboidGeometry(vm.Vector3(0.045, 0.065, 0.08)), glowMat),
          )..position = vm.Vector3(0, 0.13, 0.19),
        );
      case HelmetStyle.samuraiCrest:
        // ProtoMan-style tall V-fin crest
        for (final side in [-1.0, 1.0]) {
          headNode.add(
            Node(
              mesh: Mesh(CuboidGeometry(vm.Vector3(0.045, 0.28, 0.06)), accentWhiteMat),
            )
              ..position = vm.Vector3(side * 0.11, 0.24, 0.15)
              ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), -side * 0.55),
          );
        }
        headNode.add(
          Node(
            mesh: Mesh(SphereGeometry(radius: 0.045, segments: 12, rings: 10), glowMat),
          )..position = vm.Vector3(0, 0.15, 0.19),
        );
      case HelmetStyle.cyberVisor:
        // Sleek swept sensor fin + chin guard
        headNode.add(
          Node(
            mesh: Mesh(WedgeGeometry(vm.Vector3(0.09, 0.14, 0.34)), secondaryMat),
          )..position = vm.Vector3(0, 0.18, -0.02),
        );
        headNode.add(
          Node(
            mesh: Mesh(CuboidGeometry(vm.Vector3(0.24, 0.07, 0.10)), secondaryMat),
          )..position = vm.Vector3(0, -0.10, 0.16),
        );
      case HelmetStyle.valkyrieCrown:
        // Swept twin glowing ear-wings
        for (final side in [-1.0, 1.0]) {
          headNode.add(
            Node(
              mesh: Mesh(CuboidGeometry(vm.Vector3(0.04, 0.26, 0.14)), glowMat),
            )
              ..position = vm.Vector3(side * 0.24, 0.16, -0.04)
              ..rotation = vm.Quaternion.euler(0, -0.35, -side * 0.45),
          );
        }
        headNode.add(
          Node(
            mesh: Mesh(CuboidGeometry(vm.Vector3(0.14, 0.07, 0.07)), accentWhiteMat),
          )..position = vm.Vector3(0, 0.16, 0.18),
        );
      case HelmetStyle.stealthHood:
        // Angular hooded cowl + glowing ninja mouth guard
        headNode.add(
          Node(
            mesh: Mesh(CuboidGeometry(vm.Vector3(0.42, 0.11, 0.42)), secondaryMat),
          )..position = vm.Vector3(0, 0.18, -0.01),
        );
        headNode.add(
          Node(
            mesh: Mesh(CuboidGeometry(vm.Vector3(0.22, 0.09, 0.12)), darkJointMat),
          )..position = vm.Vector3(0, -0.08, 0.15),
        );
    }

    // ---- ARMS & CUSTOM WEAPON RIG ----
    final shoulderX = 0.31 * torsoScaleX;
    final pauldronSize = profile.chassis == ChassisStyle.aegis ? 0.155 : 0.115;

    // Left Arm (off-hand)
    final leftArmPivot = Node(name: 'left_arm')..position = vm.Vector3(-shoulderX, 1.08, 0);
    bodyPivot.add(leftArmPivot);
    leftArmPivot.add(
      Node(mesh: Mesh(SphereGeometry(radius: pauldronSize, segments: 16, rings: 12), primaryMat)),
    );
    leftArmPivot.add(
      Node(mesh: Mesh(CapsuleGeometry(radius: 0.068, height: 0.16, radialSegments: 14), darkJointMat))
        ..position = vm.Vector3(0, -0.18, 0),
    );
    leftArmPivot.add(
      Node(mesh: Mesh(CylinderGeometry(bottomRadius: 0.095, topRadius: 0.072, height: 0.24, radialSegments: 16), primaryMat))
        ..position = vm.Vector3(0, -0.39, 0),
    );
    if (profile.weapon == WeaponStyle.twinGauntlets) {
      leftArmPivot.add(
        Node(mesh: Mesh(CuboidGeometry(vm.Vector3(0.18, 0.20, 0.18)), secondaryMat))
          ..position = vm.Vector3(0, -0.52, 0.02),
      );
      leftArmPivot.add(
        Node(mesh: Mesh(CuboidGeometry(vm.Vector3(0.19, 0.06, 0.19)), glowMat))
          ..position = vm.Vector3(0, -0.56, 0.02),
      );
    } else {
      leftArmPivot.add(
        Node(mesh: Mesh(SphereGeometry(radius: 0.078, segments: 14, rings: 10), secondaryMat))
          ..position = vm.Vector3(0, -0.54, 0),
      );
    }

    // Right Arm (Primary Weapon Arm!)
    final rightArmPivot = Node(name: 'right_arm')..position = vm.Vector3(shoulderX, 1.08, 0);
    bodyPivot.add(rightArmPivot);
    rightArmPivot.add(
      Node(mesh: Mesh(SphereGeometry(radius: pauldronSize, segments: 16, rings: 12), primaryMat)),
    );
    rightArmPivot.add(
      Node(mesh: Mesh(CapsuleGeometry(radius: 0.068, height: 0.16, radialSegments: 14), darkJointMat))
        ..position = vm.Vector3(0, -0.18, 0),
    );

    final weaponNode = Node(name: 'weapon_rig')..position = vm.Vector3(0, -0.38, 0);
    rightArmPivot.add(weaponNode);

    switch (profile.weapon) {
      case WeaponStyle.plasmaBuster:
        // Iconic Mega Buster cannon sleeve + glowing muzzle ring!
        weaponNode.add(
          Node(
            mesh: Mesh(
              CylinderGeometry(bottomRadius: 0.105, topRadius: 0.135, height: 0.36, radialSegments: 18),
              primaryMat,
            ),
          )..position = vm.Vector3(0, -0.06, 0),
        );
        weaponNode.add(
          Node(
            mesh: Mesh(
              TorusGeometry(radius: 0.105, tubeRadius: 0.022, radialSegments: 18, tubularSegments: 10),
              glowMat,
            ),
          )..position = vm.Vector3(0, -0.24, 0),
        );
        weaponNode.add(
          Node(
            mesh: Mesh(SphereGeometry(radius: 0.068, segments: 14, rings: 10), glowMat),
          )..position = vm.Vector3(0, -0.24, 0),
        );
      case WeaponStyle.beamBlade:
        // Armored emitter hilt + long luminous plasma saber!
        weaponNode.add(
          Node(
            mesh: Mesh(CylinderGeometry(bottomRadius: 0.095, topRadius: 0.08, height: 0.24, radialSegments: 16), secondaryMat),
          ),
        );
        weaponNode.add(
          Node(
            mesh: Mesh(CuboidGeometry(vm.Vector3(0.055, 0.68, 0.13)), glowMat),
          )..position = vm.Vector3(0, -0.44, 0.04),
        );
      case WeaponStyle.twinGauntlets:
        weaponNode.add(
          Node(
            mesh: Mesh(CylinderGeometry(bottomRadius: 0.095, topRadius: 0.075, height: 0.22, radialSegments: 16), primaryMat),
          ),
        );
        weaponNode.add(
          Node(
            mesh: Mesh(CuboidGeometry(vm.Vector3(0.18, 0.20, 0.18)), secondaryMat),
          )..position = vm.Vector3(0, -0.14, 0.02),
        );
        weaponNode.add(
          Node(
            mesh: Mesh(CuboidGeometry(vm.Vector3(0.19, 0.06, 0.19)), glowMat),
          )..position = vm.Vector3(0, -0.18, 0.02),
        );
      case WeaponStyle.railCannon:
        // Twin elongated glowing rail barrels
        weaponNode.add(
          Node(
            mesh: Mesh(CuboidGeometry(vm.Vector3(0.16, 0.28, 0.18)), secondaryMat),
          ),
        );
        for (final side in [-1.0, 1.0]) {
          weaponNode.add(
            Node(
              mesh: Mesh(CuboidGeometry(vm.Vector3(0.045, 0.48, 0.055)), primaryMat),
            )..position = vm.Vector3(side * 0.055, -0.28, 0.02),
          );
        }
        weaponNode.add(
          Node(
            mesh: Mesh(CuboidGeometry(vm.Vector3(0.04, 0.44, 0.04)), glowMat),
          )..position = vm.Vector3(0, -0.28, 0.02),
        );
    }

    // ---- BACK MODULE ----
    final backModuleNode = Node(
      name: switch (profile.backModule) {
        BackModuleStyle.dataHalo => 'back_halo',
        BackModuleStyle.holoWings => 'back_wings',
        _ => 'back_module',
      },
    )..position = vm.Vector3(0, 1.02, -0.21);
    bodyPivot.add(backModuleNode);

    switch (profile.backModule) {
      case BackModuleStyle.none:
        backModuleNode.add(
          Node(mesh: Mesh(CuboidGeometry(vm.Vector3(0.22, 0.20, 0.08)), secondaryMat)),
        );
      case BackModuleStyle.jetThrusters:
        for (final side in [-1.0, 1.0]) {
          final pod = Node(
            mesh: Mesh(
              CylinderGeometry(bottomRadius: 0.085, topRadius: 0.055, height: 0.34, radialSegments: 14),
              secondaryMat,
            ),
          )
            ..position = vm.Vector3(side * 0.16, 0.04, -0.05)
            ..rotation = vm.Quaternion.euler(0, 0.24, -side * 0.18);
          backModuleNode.add(pod);
          pod.add(
            Node(mesh: Mesh(SphereGeometry(radius: 0.055, segments: 12, rings: 8), glowMat))
              ..position = vm.Vector3(0, -0.17, 0),
          );
        }
      case BackModuleStyle.holoWings:
        final wingMat = PhysicallyBasedMaterial()
          ..baseColorFactor = colorToLinearVec4(profile.glowColor, alphaOverride: 0.55)
          ..emissiveFactor = colorToHdrVec4(profile.glowColor, intensity: 1.9)
          ..alphaMode = AlphaMode.blend
          ..metallicFactor = 0.0
          ..roughnessFactor = 0.2;
        glowMaterials.add(wingMat);
        for (final side in [-1.0, 1.0]) {
          backModuleNode.add(
            Node(mesh: Mesh(CuboidGeometry(vm.Vector3(0.55, 0.16, 0.035)), wingMat))
              ..position = vm.Vector3(side * 0.38, 0.14, -0.04)
              ..rotation = vm.Quaternion.euler(side * 0.25, 0, side * 0.32),
          );
          backModuleNode.add(
            Node(mesh: Mesh(CuboidGeometry(vm.Vector3(0.38, 0.11, 0.03)), wingMat))
              ..position = vm.Vector3(side * 0.30, -0.06, -0.04)
              ..rotation = vm.Quaternion.euler(side * 0.2, 0, side * 0.08),
          );
        }
      case BackModuleStyle.dataHalo:
        backModuleNode.position = vm.Vector3(0, 1.15, -0.24);
        backModuleNode.add(
          Node(
            mesh: Mesh(
              TorusGeometry(radius: 0.36, tubeRadius: 0.025, radialSegments: 24, tubularSegments: 10),
              glowMat,
            ),
          )..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi / 2),
        );
        for (var i = 0; i < 4; i++) {
          final a = i * math.pi / 2;
          backModuleNode.add(
            Node(mesh: Mesh(IcosphereGeometry(radius: 0.055, subdivisions: 0), accentWhiteMat))
              ..position = vm.Vector3(math.cos(a) * 0.36, math.sin(a) * 0.36, 0),
          );
        }
      case BackModuleStyle.shieldCape:
        backModuleNode.add(
          Node(mesh: Mesh(CuboidGeometry(vm.Vector3(0.52, 0.68, 0.045)), secondaryMat))
            ..position = vm.Vector3(0, -0.24, -0.06)
            ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), 0.22),
        );
        backModuleNode.add(
          Node(mesh: Mesh(CuboidGeometry(vm.Vector3(0.46, 0.05, 0.055)), glowMat))
            ..position = vm.Vector3(0, -0.52, -0.12)
            ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), 0.22),
        );
    }

    // ---- LEGS & ICONIC MEGA-BOOTS ----
    Node buildLeg(String name, double side) {
      final hip = Node(name: name)..position = vm.Vector3(side * 0.135, 0.56, 0);
      // Thigh
      hip.add(
        Node(mesh: Mesh(CapsuleGeometry(radius: 0.075, height: 0.18, radialSegments: 14), darkJointMat))
          ..position = vm.Vector3(0, -0.14, 0),
      );
      // Armored flared greave boot
      hip.add(
        Node(
          mesh: Mesh(
            CylinderGeometry(bottomRadius: 0.125, topRadius: 0.088, height: 0.30, radialSegments: 16),
            primaryMat,
          ),
        )..position = vm.Vector3(0, -0.37, 0.01),
      );
      // Foot base
      hip.add(
        Node(mesh: Mesh(CuboidGeometry(vm.Vector3(0.18, 0.09, 0.28)), secondaryMat))
          ..position = vm.Vector3(0, -0.51, 0.05),
      );
      // Knee accent trim
      hip.add(
        Node(mesh: Mesh(CuboidGeometry(vm.Vector3(0.09, 0.07, 0.06)), glowMat))
          ..position = vm.Vector3(0, -0.25, 0.09),
      );
      return hip;
    }

    final leftLegPivot = buildLeg('left_leg', -1.0);
    final rightLegPivot = buildLeg('right_leg', 1.0);
    bodyPivot.add(leftLegPivot);
    bodyPivot.add(rightLegPivot);

    // ---- TRANSPARENT BARRIER DOME & CHARGE AURA ----
    final barrierMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF00F0FF), alphaOverride: 0.28)
      ..emissiveFactor = colorToHdrVec4(const Color(0xFF00E5FF), intensity: 1.6)
      ..alphaMode = AlphaMode.blend
      ..metallicFactor = 0.0
      ..roughnessFactor = 0.15;

    final barrierNode = Node(
      name: 'barrier_dome',
      mesh: Mesh(IcosphereGeometry(radius: 0.92, subdivisions: 1), barrierMat),
    )
      ..position = vm.Vector3(0, 0.88, 0)
      ..visible = false;
    root.add(barrierNode);

    final auraMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(profile.element.glowColor, alphaOverride: 0.50)
      ..emissiveFactor = colorToHdrVec4(profile.element.glowColor, intensity: 3.0)
      ..alphaMode = AlphaMode.blend
      ..metallicFactor = 0.0
      ..roughnessFactor = 0.1;

    final chargeAuraNode = Node(name: 'charge_aura')
      ..position = vm.Vector3(0, 0.85, 0)
      ..visible = false;
    chargeAuraNode.add(
      Node(mesh: Mesh(TorusGeometry(radius: 0.55, tubeRadius: 0.03, radialSegments: 24, tubularSegments: 10), auraMat)),
    );
    chargeAuraNode.add(
      Node(mesh: Mesh(TorusGeometry(radius: 0.42, tubeRadius: 0.025, radialSegments: 20, tubularSegments: 8), auraMat))
        ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi / 2),
    );
    root.add(chargeAuraNode);

    // Focus Sync orbiting rings (shown in PET Assistant Focus Mode)
    final focusRingA = Node(
      name: 'focus_ring_a',
      mesh: Mesh(TorusGeometry(radius: 0.82, tubeRadius: 0.022, radialSegments: 28, tubularSegments: 10), glowMat),
    )
      ..position = vm.Vector3(0, 0.92, 0)
      ..visible = false;
    final focusRingB = Node(
      name: 'focus_ring_b',
      mesh: Mesh(TorusGeometry(radius: 0.68, tubeRadius: 0.018, radialSegments: 24, tubularSegments: 10), auraMat),
    )
      ..position = vm.Vector3(0, 0.92, 0)
      ..visible = false;
    root.add(focusRingA);
    root.add(focusRingB);

    return NaviRig(
      root: root,
      bodyPivot: bodyPivot,
      headNode: headNode,
      leftArmPivot: leftArmPivot,
      rightArmPivot: rightArmPivot,
      leftLegPivot: leftLegPivot,
      rightLegPivot: rightLegPivot,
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
