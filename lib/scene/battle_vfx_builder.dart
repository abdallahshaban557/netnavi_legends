import 'dart:math' as math;
import 'package:flutter_scene/scene.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vector_math/vector_math.dart' as vm;
import 'package:netnavi_legends/models/navi_models.dart';
import 'package:netnavi_legends/scene/sculpted_geometry.dart';

/// Builds distinct, recognizable 3D attack models and temporary hand-mounted
/// weapon overlays (arm cannons, energy swords, tidal waves, flame pillars,
/// lightning bolts, tornadoes, cluster bombs, falling meteors, and hyper-beams).
class BattleVfxBuilder {
  static PhysicallyBasedMaterial _gunmetal() => PhysicallyBasedMaterial()
    ..baseColorFactor = colorToLinearVec4(const Color(0xFF39465C))
    ..metallicFactor = 0.88
    ..roughnessFactor = 0.28
    ..clearcoat = 0.35
    ..clearcoatRoughness = 0.2;

  static PhysicallyBasedMaterial _darkSteel() => PhysicallyBasedMaterial()
    ..baseColorFactor = colorToLinearVec4(const Color(0xFF182235))
    ..metallicFactor = 0.72
    ..roughnessFactor = 0.38;

  static PhysicallyBasedMaterial _emissive(
    Color color, {
    double intensity = 1.25,
    double alpha = 1.0,
  }) {
    final mat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(color, alphaOverride: alpha)
      ..emissiveFactor = colorToHdrVec4(color, intensity: intensity)
      ..metallicFactor = 0.1
      ..roughnessFactor = 0.18;
    if (alpha < 0.99) {
      mat.alphaMode = AlphaMode.blend;
    }
    return mat;
  }

  // ===========================================================================
  // 1. HAND-MOUNTED TEMPORARY WEAPON OVERLAYS (attach to `rig.weaponNode`)
  // ===========================================================================

  /// Heavy sculpted Arm-Mounted Cannon wrapping the Navi's weapon forearm
  /// along local `-Y` so Cannon / HiCannon visibly fires from a real cannon!
  static Node buildArmCannonOverlay(Color accent, {bool heavy = false}) {
    final root = Node(name: 'vfx_hand_cannon');
    final steel = _gunmetal();
    final dark = _darkSteel();
    final glow = _emissive(accent, intensity: 1.45);
    final s = heavy ? 1.22 : 1.0;

    // Armored cylindrical-beveled cannon shroud & tapered barrel
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            [
              LoftRing(y: -0.68 * s, rx: 0.115 * s, rz: 0.115 * s, superellipse: 3.0, hardEdge: true),
              LoftRing(y: -0.62 * s, rx: 0.095 * s, rz: 0.095 * s, superellipse: 3.0, hardEdge: true),
              LoftRing(y: -0.44 * s, rx: 0.112 * s, rz: 0.112 * s, superellipse: 3.2),
              LoftRing(y: -0.24 * s, rx: 0.155 * s, rz: 0.155 * s, superellipse: 3.4, hardEdge: true),
              LoftRing(y: -0.02 * s, rx: 0.145 * s, rz: 0.145 * s, superellipse: 3.2),
            ],
            segments: 20,
          ),
          steel,
        ),
      ),
    );

    // Side recoil stabilizer rails
    for (final side in [-1.0, 1.0]) {
      root.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.032 * s,
              height: 0.42 * s,
              depth: 0.065 * s,
              bevel: 0.006,
            ),
            dark,
          ),
        )..position = vm.Vector3(side * 0.135 * s, -0.34 * s, 0),
      );
    }

    // Glowing energy barrel rings
    for (final yOff in [-0.30 * s, -0.52 * s]) {
      root.add(
        Node(
          mesh: Mesh(
            TorusGeometry(radius: 0.118 * s, tubeRadius: 0.018 * s, radialSegments: 20, tubularSegments: 8),
            glow,
          ),
        )..position = vm.Vector3(0, yOff, 0),
      );
    }

    // Bright glowing muzzle bore & flash ring at cannon tip
    root.add(
      Node(
        mesh: Mesh(SphereGeometry(radius: 0.088 * s, segments: 14, rings: 10), _emissive(Colors.white, intensity: 1.6)),
      )..position = vm.Vector3(0, -0.69 * s, 0),
    );
    root.add(
      Node(
        mesh: Mesh(
          TorusGeometry(radius: 0.17 * s, tubeRadius: 0.022 * s, radialSegments: 20, tubularSegments: 8),
          _emissive(accent, intensity: 1.5, alpha: 0.8),
        ),
      )..position = vm.Vector3(0, -0.70 * s, 0),
    );

    return root;
  }

  /// Hand-mounted glowing Energy Sword for WideSword, LongSword, & CyberBlade!
  static Node buildArmSwordOverlay(Color accent, {double length = 1.05}) {
    final root = Node(name: 'vfx_hand_sword');
    final steel = _gunmetal();
    final bladeMat = _emissive(accent, intensity: 1.4, alpha: 0.82);
    final coreMat = _emissive(Colors.white, intensity: 1.6);

    // Metallic sword hilt emitter
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.beveledPlate(
            width: 0.14,
            height: 0.24,
            depth: 0.16,
            bevel: 0.012,
          ),
          steel,
        ),
      )..position = vm.Vector3(0, -0.14, 0.02),
    );

    // Flared cross-guard emitter prongs
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.beveledPlate(
            width: 0.24,
            height: 0.055,
            depth: 0.20,
            bevel: 0.010,
          ),
          _darkSteel(),
        ),
      )..position = vm.Vector3(0, -0.26, 0.02),
    );

    // Outer translucent diamond-foil energy blade
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.sweptBlade(
            length: length,
            rootChord: 0.22,
            tipChord: 0.04,
            thickness: 0.048,
            sweepZ: 0.08,
          ),
          bladeMat,
        ),
      )
        ..position = vm.Vector3(0, -0.26, 0.04)
        ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi),
    );

    // Inner blazing white-hot plasma edge core
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.sweptBlade(
            length: length * 0.92,
            rootChord: 0.10,
            tipChord: 0.018,
            thickness: 0.022,
            sweepZ: 0.06,
          ),
          coreMat,
        ),
      )
        ..position = vm.Vector3(0, -0.26, 0.04)
        ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi),
    );

    return root;
  }

  /// Hand-mounted multi-ring laser emitter for NeoLaser!
  static Node buildArmLaserEmitterOverlay(Color accent) {
    final root = Node(name: 'vfx_hand_laser');
    final steel = _gunmetal();
    final glow = _emissive(accent, intensity: 1.6);

    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: -0.58, rx: 0.18, rz: 0.18, superellipse: 2.6, hardEdge: true),
              LoftRing(y: -0.42, rx: 0.11, rz: 0.11, superellipse: 2.8),
              LoftRing(y: -0.04, rx: 0.14, rz: 0.14, superellipse: 3.0),
            ],
            segments: 20,
          ),
          steel,
        ),
      ),
    );
    for (final yOff in [-0.36, -0.48, -0.58]) {
      root.add(
        Node(
          mesh: Mesh(
            TorusGeometry(radius: 0.16, tubeRadius: 0.018, radialSegments: 20, tubularSegments: 8),
            glow,
          ),
        )..position = vm.Vector3(0, yOff, 0),
      );
    }
    return root;
  }

  // ===========================================================================
  // 2. DISTINCT 3D PROJECTILES & ATTACK MODELS
  // ===========================================================================

  /// Aerodynamic sculpted Cannon / HiCannon shell with tapered warhead,
  /// glowing plasma ring, and fiery exhaust tail cone!
  static Node buildCannonShell(Color accent, {bool heavy = false, required double dir}) {
    final root = Node(name: 'vfx_cannon_shell');
    final s = heavy ? 1.28 : 1.0;

    // Sculpted warhead oriented along +Y, then rotated to point along `dir` (+X or -X)
    final body = Node()
      ..rotation = vm.Quaternion.axisAngle(
        vm.Vector3(0, 0, 1),
        dir > 0 ? -math.pi / 2 : math.pi / 2,
      );
    root.add(body);

    // Metallic tapered artillery shell nose
    body.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            [
              LoftRing(y: -0.18 * s, rx: 0.13 * s, rz: 0.13 * s, hardEdge: true),
              LoftRing(y: 0.06 * s, rx: 0.145 * s, rz: 0.145 * s),
              LoftRing(y: 0.24 * s, rx: 0.095 * s, rz: 0.095 * s),
              LoftRing(y: 0.34 * s, rx: 0.020 * s, rz: 0.020 * s),
            ],
            segments: 18,
          ),
          _gunmetal(),
        ),
      ),
    );
    // Glowing collar band
    body.add(
      Node(
        mesh: Mesh(
          TorusGeometry(radius: 0.15 * s, tubeRadius: 0.026 * s, radialSegments: 18, tubularSegments: 8),
          _emissive(accent, intensity: 1.55),
        ),
      )..position = vm.Vector3(0, 0.02 * s, 0),
    );
    // Fiery propellant tail cone trailing behind the shell
    body.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            [
              LoftRing(y: -0.58 * s, rx: 0.015 * s, rz: 0.015 * s),
              LoftRing(y: -0.34 * s, rx: 0.095 * s, rz: 0.095 * s),
              LoftRing(y: -0.16 * s, rx: 0.125 * s, rz: 0.125 * s),
            ],
            segments: 14,
          ),
          _emissive(heavy ? const Color(0xFFFFEA00) : accent, intensity: 1.5, alpha: 0.78),
        ),
      ),
    );
    return root;
  }

  /// Curved glowing Crescent Sword Slash Arc (replaces the flat cuboid brick!).
  static Node buildSlashCrescent(
    Color color, {
    required double dir,
    double scale = 1.0,
    bool cross = false,
  }) {
    final root = Node(name: 'vfx_slash_crescent');
    final outerMat = _emissive(color, intensity: 1.35, alpha: 0.78);
    final innerMat = _emissive(Colors.white, intensity: 1.65, alpha: 0.90);

    // Rotate so curvedBand's `+Z` apex faces along `dir` (+X or -X)
    final yaw = dir > 0 ? math.pi / 2 : -math.pi / 2;

    final primaryArc = Node()
      ..rotation = vm.Quaternion.euler(yaw, 0, 0.18);
    primaryArc.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.curvedBand(
            radiusX: 1.05 * scale,
            radiusZ: 0.62 * scale,
            height: 0.18 * scale,
            thickness: 0.24 * scale,
            arcRadians: math.pi * 0.85,
            segments: 20,
          ),
          outerMat,
        ),
      ),
    );
    primaryArc.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.curvedBand(
            radiusX: 1.08 * scale,
            radiusZ: 0.65 * scale,
            height: 0.06 * scale,
            thickness: 0.08 * scale,
            arcRadians: math.pi * 0.82,
            segments: 18,
          ),
          innerMat,
        ),
      ),
    );
    root.add(primaryArc);

    if (cross) {
      // Intersecting diagonal slash arc for CyberBlade!
      final crossArc = Node()
        ..rotation = vm.Quaternion.euler(yaw, 0, -0.58);
      crossArc.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.curvedBand(
              radiusX: 1.15 * scale,
              radiusZ: 0.72 * scale,
              height: 0.16 * scale,
              thickness: 0.22 * scale,
              arcRadians: math.pi * 0.85,
              segments: 20,
            ),
            outerMat,
          ),
        ),
      );
      root.add(crossArc);
    }

    return root;
  }

  /// Multi-layered blazing FireTower pillar with white-gold core & magma rings!
  static Node buildFireTower() {
    final root = Node(name: 'vfx_fire_tower');
    // Outer crimson-orange flame spire
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: 0.0, rx: 0.46, rz: 0.46, superellipse: 1.6, frontRidge: 0.08, backRidge: 0.08),
              LoftRing(y: 0.55, rx: 0.40, rz: 0.40, superellipse: 1.5, xOffset: 0.05),
              LoftRing(y: 1.15, rx: 0.28, rz: 0.28, superellipse: 1.4, xOffset: -0.04, zOffset: 0.04),
              LoftRing(y: 1.75, rx: 0.14, rz: 0.14, superellipse: 1.4, xOffset: 0.03),
              LoftRing(y: 2.15, rx: 0.02, rz: 0.02),
            ],
            segments: 14,
          ),
          _emissive(const Color(0xFFFF5722), intensity: 1.35, alpha: 0.80),
        ),
      ),
    );
    // White-gold blazing inner flame core
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: 0.05, rx: 0.24, rz: 0.24, superellipse: 1.8),
              LoftRing(y: 0.75, rx: 0.20, rz: 0.20, superellipse: 1.6),
              LoftRing(y: 1.50, rx: 0.04, rz: 0.04),
            ],
            segments: 12,
          ),
          _emissive(const Color(0xFFFFEA00), intensity: 1.6),
        ),
      ),
    );
    // Swirling base ember rings
    for (final (y, r, tilt) in [(0.22, 0.54, 0.16), (0.68, 0.44, -0.22)]) {
      root.add(
        Node(
          mesh: Mesh(
            TorusGeometry(radius: r, tubeRadius: 0.038, radialSegments: 18, tubularSegments: 8),
            _emissive(const Color(0xFFFF9100), intensity: 1.4, alpha: 0.85),
          ),
        )
          ..position = vm.Vector3(0, y, 0)
          ..rotation = vm.Quaternion.euler(0, tilt, tilt),
      );
    }
    return root;
  }

  /// Sculpted curling AquaWave tidal wall with translucent water body & white foam crest!
  static Node buildAquaWave({required double dir}) {
    final root = Node(name: 'vfx_aqua_wave');
    final waterMat = _emissive(const Color(0xFF00B8FF), intensity: 0.95, alpha: 0.74);
    final deepWaterMat = _emissive(const Color(0xFF0066CC), intensity: 0.75, alpha: 0.84);
    final foamMat = _emissive(const Color(0xFFE8FAFF), intensity: 1.35, alpha: 0.92);

    // Orient wave crest to curl forward along `dir` (+X or -X)
    final waveGroup = Node()
      ..rotation = vm.Quaternion.axisAngle(
        vm.Vector3(0, 1, 0),
        dir > 0 ? math.pi / 2 : -math.pi / 2,
      );
    root.add(waveGroup);

    // Swept curling wave face (wide across Z, curling forward along local +Z!)
    waveGroup.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: 0.0, rx: 0.62, rzFront: 0.34, rzBack: 0.42, zOffset: -0.05, superellipse: 3.0),
              LoftRing(y: 0.38, rx: 0.58, rzFront: 0.28, rzBack: 0.32, zOffset: -0.10, superellipse: 2.8),
              LoftRing(y: 0.78, rx: 0.55, rzFront: 0.24, rzBack: 0.24, zOffset: 0.02, superellipse: 2.6),
              LoftRing(y: 1.08, rx: 0.52, rzFront: 0.28, rzBack: 0.14, zOffset: 0.22, superellipse: 2.4, frontRidge: 0.10),
              LoftRing(y: 0.96, rx: 0.48, rzFront: 0.12, rzBack: 0.08, zOffset: 0.44, superellipse: 2.2),
            ],
            segments: 18,
          ),
          waterMat,
        ),
      ),
    );
    // Deep surging wave base
    waveGroup.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.beveledPlate(
            width: 1.24,
            height: 0.24,
            depth: 0.72,
            bevel: 0.04,
            superellipse: 2.8,
          ),
          deepWaterMat,
        ),
      )..position = vm.Vector3(0, 0.12, -0.04),
    );
    // Bright white sea-foam curl along the leading crest lip
    waveGroup.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.beveledPlate(
            width: 1.06,
            height: 0.16,
            depth: 0.22,
            bevel: 0.04,
            superellipse: 2.2,
          ),
          foamMat,
        ),
      )..position = vm.Vector3(0, 1.04, 0.36),
    );

    return root;
  }

  /// Sleek chamfered cyber-hockey AirHoc disc with glowing outer rim & metallic hub!
  static Node buildAirHocDisc() {
    final root = Node(name: 'vfx_air_hoc');
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: -0.07, rx: 0.30, rz: 0.30),
              LoftRing(y: -0.04, rx: 0.35, rz: 0.35, hardEdge: true),
              LoftRing(y: 0.04, rx: 0.35, rz: 0.35, hardEdge: true),
              LoftRing(y: 0.07, rx: 0.28, rz: 0.28),
            ],
            segments: 20,
          ),
          _darkSteel(),
        ),
      ),
    );
    root.add(
      Node(
        mesh: Mesh(
          TorusGeometry(radius: 0.36, tubeRadius: 0.042, radialSegments: 22, tubularSegments: 10),
          _emissive(const Color(0xFFFFEA00), intensity: 1.45),
        ),
      ),
    );
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: 0.05, rx: 0.14, rz: 0.14),
              LoftRing(y: 0.09, rx: 0.10, rz: 0.10),
            ],
            segments: 14,
          ),
          _emissive(const Color(0xFFFFD600), intensity: 1.3),
        ),
      ),
    );
    return root;
  }

  /// Jagged zig-zag Lightning Bolt striking down from the sky for ElecPulse / VoltStorm!
  static Node buildLightningBolt(Color color) {
    final root = Node(name: 'vfx_lightning');
    final outer = _emissive(color, intensity: 1.6, alpha: 0.85);
    final core = _emissive(Colors.white, intensity: 1.8);

    // 4 angled zig-zag segments descending from y = 4.2 to y = 0.0
    final segments = [
      (pos: vm.Vector3(0.08, 3.65, 0.05), tiltZ: 0.28, tiltX: -0.10, len: 1.15),
      (pos: vm.Vector3(-0.14, 2.60, -0.06), tiltZ: -0.34, tiltX: 0.14, len: 1.15),
      (pos: vm.Vector3(0.14, 1.55, 0.06), tiltZ: 0.30, tiltX: -0.12, len: 1.15),
      (pos: vm.Vector3(-0.04, 0.52, 0.0), tiltZ: -0.22, tiltX: 0.08, len: 1.10),
    ];

    for (final s in segments) {
      root.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.16,
              height: s.len,
              depth: 0.16,
              bevel: 0.03,
              superellipse: 1.5,
            ),
            outer,
          ),
        )
          ..position = s.pos
          ..rotation = vm.Quaternion.euler(0, s.tiltX, s.tiltZ),
      );
      root.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.065,
              height: s.len * 1.02,
              depth: 0.065,
              bevel: 0.015,
            ),
            core,
          ),
        )
          ..position = s.pos
          ..rotation = vm.Quaternion.euler(0, s.tiltX, s.tiltZ),
      );
    }

    // Ground electric shockwave ring
    root.add(
      Node(
        mesh: Mesh(
          TorusGeometry(radius: 0.56, tubeRadius: 0.045, radialSegments: 20, tubularSegments: 8),
          outer,
        ),
      )..position = vm.Vector3(0, 0.12, 0),
    );
    return root;
  }

  /// Spinning emerald WoodTornado cyclone funnel with orbiting razor leaf blades!
  static Node buildWoodTornado() {
    final root = Node(name: 'vfx_wood_tornado');
    // Swirling tapered green wind funnel
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: 0.0, rx: 0.14, rz: 0.14),
              LoftRing(y: 0.55, rx: 0.28, rz: 0.28, xOffset: 0.05),
              LoftRing(y: 1.15, rx: 0.44, rz: 0.44, xOffset: -0.05),
              LoftRing(y: 1.75, rx: 0.58, rz: 0.58, xOffset: 0.04),
              LoftRing(y: 2.25, rx: 0.68, rz: 0.68),
            ],
            segments: 18,
          ),
          _emissive(const Color(0xFF00E676), intensity: 0.95, alpha: 0.52),
        ),
      ),
    );

    // 4 sharp orbiting razor leaf blades spiraling up the cyclone!
    final leafMat = _emissive(const Color(0xFF69F0AE), intensity: 1.35);
    for (var i = 0; i < 4; i++) {
      final a = i * math.pi / 2;
      final r = 0.26 + i * 0.11;
      final y = 0.35 + i * 0.46;
      root.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.sweptBlade(
              length: 0.48,
              rootChord: 0.16,
              tipChord: 0.02,
              thickness: 0.024,
              sweepZ: 0.06,
            ),
            leafMat,
          ),
        )
          ..position = vm.Vector3(math.cos(a) * r, y, math.sin(a) * r)
          ..rotation = vm.Quaternion.euler(a, 0.55, 1.15),
      );
    }

    // Wind spiral rings
    for (final (y, r) in [(0.45, 0.34), (1.15, 0.50), (1.85, 0.66)]) {
      root.add(
        Node(
          mesh: Mesh(
            TorusGeometry(radius: r, tubeRadius: 0.024, radialSegments: 20, tubularSegments: 8),
            _emissive(const Color(0xFF00FF9C), intensity: 1.25, alpha: 0.78),
          ),
        )
          ..position = vm.Vector3(0, y, 0)
          ..rotation = vm.Quaternion.euler(0, 0.18, -0.14),
      );
    }

    return root;
  }

  /// Lobbed spherical metallic CrackerBomb cluster charge!
  static Node buildCrackerBomb() {
    final root = Node(name: 'vfx_cracker_bomb');
    root.add(
      Node(mesh: Mesh(SphereGeometry(radius: 0.24, segments: 16, rings: 12), _darkSteel())),
    );
    root.add(
      Node(
        mesh: Mesh(
          TorusGeometry(radius: 0.24, tubeRadius: 0.036, radialSegments: 18, tubularSegments: 8),
          _emissive(const Color(0xFFFF5722), intensity: 1.5),
        ),
      ),
    );
    root.add(
      Node(
        mesh: Mesh(
          TorusGeometry(radius: 0.24, tubeRadius: 0.036, radialSegments: 18, tubularSegments: 8),
          _emissive(const Color(0xFFFFAB00), intensity: 1.4),
        ),
      )..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi / 2),
    );
    return root;
  }

  /// Falling blazing Orbital Meteor with jagged molten rock & reentry comet tail!
  static Node buildMeteor() {
    final root = Node(name: 'vfx_meteor');
    final rockMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF3E1C14))
      ..emissiveFactor = colorToHdrVec4(const Color(0xFFFF3D00), intensity: 0.95)
      ..roughnessFactor = 0.75;
    root.add(
      Node(mesh: Mesh(IcosphereGeometry(radius: 0.34, subdivisions: 1), rockMat)),
    );
    // Fiery reentry comet tail trailing upward behind the meteor
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: 0.0, rx: 0.36, rz: 0.36),
              LoftRing(y: 0.65, rx: 0.24, rz: 0.24),
              LoftRing(y: 1.45, rx: 0.04, rz: 0.04),
            ],
            segments: 14,
          ),
          _emissive(const Color(0xFFFF6D00), intensity: 1.55, alpha: 0.78),
        ),
      ),
    );
    return root;
  }

  /// Multi-layered NeoLaser hyper-beam (white-hot core + magenta sheath + focusing rings)!
  static Node buildNeoLaserBeam(Color color, {required double dir, double length = 7.6}) {
    final root = Node(name: 'vfx_neo_laser');
    final beamAxis = Node()
      ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), math.pi / 2);
    root.add(beamAxis);

    // Outer translucent plasma sheath
    beamAxis.add(
      Node(
        mesh: Mesh(
          CylinderGeometry(bottomRadius: 0.28, topRadius: 0.28, height: length, radialSegments: 18),
          _emissive(color, intensity: 1.35, alpha: 0.62),
        ),
      ),
    );
    // White-hot inner core beam
    beamAxis.add(
      Node(
        mesh: Mesh(
          CylinderGeometry(bottomRadius: 0.11, topRadius: 0.11, height: length, radialSegments: 14),
          _emissive(Colors.white, intensity: 1.85),
        ),
      ),
    );
    // Concentric accelerator rings spaced down the beam
    for (var i = -2; i <= 2; i++) {
      beamAxis.add(
        Node(
          mesh: Mesh(
            TorusGeometry(radius: 0.38, tubeRadius: 0.028, radialSegments: 20, tubularSegments: 8),
            _emissive(color, intensity: 1.5, alpha: 0.85),
          ),
        )..position = vm.Vector3(0, i * (length * 0.17), 0),
      );
    }
    return root;
  }

  /// Descending AreaGrab cyber-territory spear slamming into a claimed panel!
  static Node buildAreaGrabSpear(Color color) {
    final root = Node(name: 'vfx_area_grab');
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.sweptBlade(
            length: 1.55,
            rootChord: 0.28,
            tipChord: 0.03,
            thickness: 0.07,
          ),
          _emissive(color, intensity: 1.45, alpha: 0.88),
        ),
      )
        ..position = vm.Vector3(0, 1.55, 0)
        ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi),
    );
    root.add(
      Node(
        mesh: Mesh(
          TorusGeometry(radius: 0.52, tubeRadius: 0.035, radialSegments: 20, tubularSegments: 8),
          _emissive(color, intensity: 1.35, alpha: 0.82),
        ),
      )..position = vm.Vector3(0, 0.08, 0),
    );
    return root;
  }
}
