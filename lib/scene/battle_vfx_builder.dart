import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter_scene/scene.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vector_math/vector_math.dart' as vm;
import 'package:netnavi_legends/models/navi_models.dart';
import 'package:netnavi_legends/scene/sculpted_geometry.dart';

/// Builds distinct, recognizable 3D attack models and temporary hand-mounted
/// weapon overlays (arm cannons, energy swords, prism laser emitters, tidal
/// waves, flame pillars, lightning bolts, tornadoes, cluster bombs, falling
/// meteors, and hyper-beams) in a crisp, realistic satin-gloss Battle Network
/// anime 3D aesthetic.
class BattleVfxBuilder {
  // ===========================================================================
  // REALISTIC SATIN-GLOSS BATTLE NETWORK PBR MATERIAL PALETTE
  // ===========================================================================

  static PhysicallyBasedMaterial _satinArmor(
    Color color, {
    double metallic = 0.24,
    double roughness = 0.22,
    double clearcoat = 0.68,
    double clearcoatRoughness = 0.13,
  }) =>
      PhysicallyBasedMaterial()
        ..baseColorFactor = colorToLinearVec4(color)
        ..metallicFactor = metallic
        ..roughnessFactor = roughness
        ..clearcoat = clearcoat
        ..clearcoatRoughness = clearcoatRoughness;

  /// Signature MegaMan.EXE vibrant royal/cobalt painted gauntlet armor blue.
  static PhysicallyBasedMaterial _cobaltBlue() => _satinArmor(
        const Color(0xFF2279EE),
        metallic: 0.24,
        roughness: 0.22,
        clearcoat: 0.74,
        clearcoatRoughness: 0.12,
      );

  /// High-gloss ceramic anime pearl white for contrast armor shrouds & guards.
  static PhysicallyBasedMaterial _pearlWhite() => _satinArmor(
        const Color(0xFFF2F7FF),
        metallic: 0.16,
        roughness: 0.18,
        clearcoat: 0.78,
        clearcoatRoughness: 0.10,
      );

  /// Rich specular anodized Battle Network gold for collars, fins & trim bands.
  static PhysicallyBasedMaterial _cyberGold() => _satinArmor(
        const Color(0xFFFFC114),
        metallic: 0.56,
        roughness: 0.20,
        clearcoat: 0.74,
        clearcoatRoughness: 0.12,
      );

  /// Clean brushed aerospace titanium for vents, bore sleeves & mechanical hubs.
  static PhysicallyBasedMaterial _brushedTitanium() => _satinArmor(
        const Color(0xFFC8D4E6),
        metallic: 0.86,
        roughness: 0.22,
        clearcoat: 0.36,
        clearcoatRoughness: 0.18,
      );

  /// Deep anodized satin cyber-navy for recessed heat sinks, grooves & panels.
  static PhysicallyBasedMaterial _deepNavy() => _satinArmor(
        const Color(0xFF181E42),
        metallic: 0.22,
        roughness: 0.38,
        clearcoat: 0.26,
        clearcoatRoughness: 0.24,
      );

  /// Crisp glossy sky-cyan accent trim matching Battle Network suit stripes.
  static PhysicallyBasedMaterial _skyCyan() => _satinArmor(
        const Color(0xFF50D8FA),
        metallic: 0.22,
        roughness: 0.20,
        clearcoat: 0.68,
        clearcoatRoughness: 0.13,
      );

  static PhysicallyBasedMaterial _emissive(
    Color color, {
    double intensity = 1.40,
    double alpha = 1.0,
  }) {
    final mat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(color, alphaOverride: alpha)
      ..emissiveFactor = colorToHdrVec4(color, intensity: intensity)
      ..metallicFactor = 0.05
      ..roughnessFactor = 0.12;
    if (alpha < 0.99) {
      mat.alphaMode = AlphaMode.blend;
    }
    return mat;
  }

  static PhysicallyBasedMaterial _brightCore({
    double intensity = 2.05,
    double alpha = 1.0,
  }) =>
      _emissive(Colors.white, intensity: intensity, alpha: alpha);

  static Color _mixColor(Color a, Color b, double t) =>
      Color.lerp(a, b, t) ?? a;

  /// Returns a quaternion that rotates local `+Y` `(0, 1, 0)` directly onto [dir].
  static vm.Quaternion _quatFromUp(vm.Vector3 dir) {
    final n = dir.normalized();
    if (n.y > 0.9999) return vm.Quaternion.identity();
    if (n.y < -0.9999) {
      return vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi);
    }
    final axis = vm.Vector3(n.z, 0.0, -n.x).normalized();
    final angle = math.acos(n.y.clamp(-1.0, 1.0));
    return vm.Quaternion.axisAngle(axis, angle);
  }

  /// Builds a razor-tapered stylized anime crescent wave whose radial width and
  /// height taper smoothly to true needle points at both tips (`t = 0` and
  /// `t = 1`), centered on `+Z` (`theta = 0`) with verified CCW outward winding.
  static MeshGeometry _taperedCrescentGeo({
    required double radiusX,
    required double radiusZ,
    required double maxHeight,
    required double maxRadialWidth,
    double arcRadians = math.pi * 0.88,
    int segments = 28,
  }) {
    final positions = <double>[];
    final texCoords = <double>[];
    final indices = <int>[];

    int pushVert(vm.Vector3 p, double u, double v) {
      final idx = positions.length ~/ 3;
      positions
        ..add(p.x)
        ..add(p.y)
        ..add(p.z);
      texCoords
        ..add(u)
        ..add(v);
      return idx;
    }

    final halfArc = arcRadians * 0.5;
    vm.Vector3 tipAt(double a) =>
        vm.Vector3(math.sin(a) * radiusX, 0.0, math.cos(a) * radiusZ);

    final startTip = pushVert(tipAt(-halfArc), 0.0, 0.5);
    final rings = <List<int>>[];

    // Interior cross-section rings (4 vertices each: lead, top, trail, bot)
    for (var i = 1; i < segments; i++) {
      final t = i / segments;
      final a = -halfArc + t * arcRadians;
      final s = math.sin(a);
      final c = math.cos(a);
      final env = math.pow(math.sin(t * math.pi), 0.78).toDouble();
      final w = maxRadialWidth * env;
      final h = maxHeight * env;

      final rxLead = radiusX;
      final rzLead = radiusZ;
      final rxRidge = math.max(0.01, radiusX - w * 0.30);
      final rzRidge = math.max(0.01, radiusZ - w * 0.30);
      final rxTrail = math.max(0.01, radiusX - w);
      final rzTrail = math.max(0.01, radiusZ - w);

      rings.add([
        pushVert(vm.Vector3(s * rxLead, 0.0, c * rzLead), t, 0.0),
        pushVert(vm.Vector3(s * rxRidge, h * 0.5, c * rzRidge), t, 0.33),
        pushVert(vm.Vector3(s * rxTrail, 0.0, c * rzTrail), t, 0.66),
        pushVert(vm.Vector3(s * rxRidge, -h * 0.5, c * rzRidge), t, 1.0),
      ]);
    }

    final endTip = pushVert(tipAt(halfArc), 1.0, 0.5);

    // Start tip cone -> first interior ring (verified outward CCW)
    final first = rings.first;
    for (var k = 0; k < 4; k++) {
      final kn = (k + 1) % 4;
      indices
        ..add(startTip)
        ..add(first[k])
        ..add(first[kn]);
    }

    // Interior body quads between consecutive cross-section rings
    for (var i = 0; i < rings.length - 1; i++) {
      final r0 = rings[i];
      final r1 = rings[i + 1];
      for (var k = 0; k < 4; k++) {
        final kn = (k + 1) % 4;
        indices
          ..add(r0[k])
          ..add(r1[k])
          ..add(r1[kn])
          ..add(r0[k])
          ..add(r1[kn])
          ..add(r0[kn]);
      }
    }

    // Last interior ring -> end tip cone (verified outward CCW)
    final last = rings.last;
    for (var k = 0; k < 4; k++) {
      final kn = (k + 1) % 4;
      indices
        ..add(last[k])
        ..add(endTip)
        ..add(last[kn]);
    }

    return MeshGeometry.fromArrays(
      positions: Float32List.fromList(positions),
      texCoords: Float32List.fromList(texCoords),
      indices: indices,
      retainCpuData: false,
    );
  }

  /// Builds a razor-sleek Cyber Katana / Energy Beam Saber blade extending
  /// along `+Y`: uniform slim faceted blade for ~74% of its length, curving
  /// cleanly to an angled katana kissaki tip over the final 26%.
  static MeshGeometry _cyberKatanaBladeGeo({
    required double length,
    required double chord,
    required double thickness,
  }) {
    final halfT = thickness * 0.5;
    final frontC = chord * 0.58;
    final backC = chord * 0.42;
    return SculptedGeometry.loft(
      [
        LoftRing(
          y: 0.0,
          rx: halfT,
          rzFront: frontC,
          rzBack: backC,
          superellipse: 1.32,
        ),
        LoftRing(
          y: length * 0.42,
          rx: halfT * 0.96,
          rzFront: frontC * 1.02,
          rzBack: backC * 0.98,
          zOffset: 0.010,
          superellipse: 1.28,
        ),
        LoftRing(
          y: length * 0.74,
          rx: halfT * 0.88,
          rzFront: frontC * 0.94,
          rzBack: backC * 0.92,
          zOffset: 0.018,
          superellipse: 1.24,
        ),
        LoftRing(
          y: length * 0.90,
          rx: halfT * 0.56,
          rzFront: frontC * 0.48,
          rzBack: backC * 0.64,
          zOffset: 0.008,
          superellipse: 1.20,
        ),
        LoftRing(
          y: length,
          rx: math.max(0.002, halfT * 0.16),
          rzFront: 0.006,
          rzBack: 0.008,
          zOffset: -backC * 0.42,
          superellipse: 1.15,
        ),
      ],
      segments: 12,
    );
  }

  // Cached Buster shot geometries so rapid-fire shots incur zero GPU uploads
  static final MeshGeometry _tapCoreGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: -0.24, rx: 0.008, rz: 0.008),
      LoftRing(y: -0.06, rx: 0.042, rz: 0.042),
      LoftRing(y: 0.09, rx: 0.056, rz: 0.056),
      LoftRing(y: 0.21, rx: 0.010, rz: 0.010),
    ],
    segments: 12,
  );
  static final MeshGeometry _tapShellGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: -0.34, rx: 0.010, rz: 0.010),
      LoftRing(y: -0.10, rx: 0.072, rz: 0.072),
      LoftRing(y: 0.08, rx: 0.094, rz: 0.094),
      LoftRing(y: 0.24, rx: 0.014, rz: 0.014),
    ],
    segments: 14,
  );
  static final MeshGeometry _chargedCoreGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: -0.46, rx: 0.012, rz: 0.012),
      LoftRing(y: -0.16, rx: 0.098, rz: 0.098),
      LoftRing(y: 0.10, rx: 0.145, rz: 0.145),
      LoftRing(y: 0.28, rx: 0.102, rz: 0.102),
      LoftRing(y: 0.37, rx: 0.018, rz: 0.018),
    ],
    segments: 16,
  );
  static final MeshGeometry _chargedShellGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: -0.66, rx: 0.016, rz: 0.016),
      LoftRing(y: -0.24, rx: 0.155, rz: 0.155),
      LoftRing(y: 0.08, rx: 0.228, rz: 0.228),
      LoftRing(y: 0.28, rx: 0.165, rz: 0.165),
      LoftRing(y: 0.42, rx: 0.024, rz: 0.024),
    ],
    segments: 18,
  );
  static final MeshGeometry _chargedWakeFinGeo = SculptedGeometry.sweptBlade(
    length: 0.44,
    rootChord: 0.15,
    tipChord: 0.012,
    thickness: 0.026,
    sweepZ: 0.075,
  );
  static final MeshGeometry _deletionBubbleGeo = SphereGeometry(
    radius: 1.0,
    segments: 14,
    rings: 10,
  );

  /// Crisp chamfered double-band Battle Network forearm cuff collar matching
  /// the character's gauntlets (`SculptedGeometry.cuffCollar`), wrapping
  /// `weaponNode` seamlessly near `y = 0`.
  static void _addForearmCuff(
    Node parent, {
    required PhysicallyBasedMaterial primaryMat,
    required PhysicallyBasedMaterial trimMat,
    double scale = 1.0,
  }) {
    final navy = _deepNavy();
    final titanium = _brushedTitanium();

    // Crisp chamfered flat-walled stepped double cuff (no puffy donuts!)
    parent.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.cuffCollar(
            radiusX: 0.146 * scale,
            radiusZ: 0.146 * scale,
            height: 0.138 * scale,
            topFlare: 1.06,
            grooveDepth: 0.011 * scale,
            segments: 26,
          ),
          primaryMat,
        ),
      )..position = vm.Vector3(0, -0.072 * scale, 0),
    );
    // Clean recessed midnight-navy seam ring nested inside the cuff divider
    parent.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            [
              LoftRing(y: -0.080 * scale, rx: 0.139 * scale, rz: 0.139 * scale, superellipse: 2.15),
              LoftRing(y: -0.064 * scale, rx: 0.139 * scale, rz: 0.139 * scale, superellipse: 2.15),
            ],
            segments: 24,
            capBottom: false,
            capTop: false,
          ),
          navy,
        ),
      ),
    );
    // Machined brushed-titanium cuff lock collar + contrasting accent trim lip
    parent.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            [
              LoftRing(y: -0.156 * scale, rx: 0.138 * scale, rz: 0.138 * scale, superellipse: 2.15, hardEdge: true),
              LoftRing(y: -0.138 * scale, rx: 0.142 * scale, rz: 0.142 * scale, superellipse: 2.15, hardEdge: true),
            ],
            segments: 24,
          ),
          trimMat,
        ),
      ),
    );
    parent.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            [
              LoftRing(y: -0.168 * scale, rx: 0.132 * scale, rz: 0.132 * scale, superellipse: 2.15, hardEdge: true),
              LoftRing(y: -0.154 * scale, rx: 0.136 * scale, rz: 0.136 * scale, superellipse: 2.15),
            ],
            segments: 24,
          ),
          titanium,
        ),
      ),
    );
  }

  // ===========================================================================
  // 1. HAND-MOUNTED TEMPORARY WEAPON OVERLAYS (attach to `rig.weaponNode`)
  // ===========================================================================

  /// Cinematic Battle Network Mega-Cannon morphing smoothly from a crisp
  /// double-band forearm cuff collar along local `-Y`: layered split armor
  /// shrouds, machined titanium cooling louvers over glowing plasma chambers,
  /// dorsal targeting crest, stepped muzzle brake & bright glowing barrel core
  /// (`heavy` adds swept dual barrel fins, exposed twin charge coils & lower
  /// recoil stabilizer blade).
  static Node buildArmCannonOverlay(Color accent, {bool heavy = false}) {
    final root = Node(name: 'vfx_hand_cannon');
    final s = heavy ? 1.18 : 1.0;

    final cobalt = _cobaltBlue();
    final pearl = _pearlWhite();
    final gold = _cyberGold();
    final titanium = _brushedTitanium();
    final navy = _deepNavy();
    final housingMat = heavy
        ? _satinArmor(
            _mixColor(const Color(0xFF1F74EE), accent, 0.24),
            metallic: 0.28,
            roughness: 0.20,
            clearcoat: 0.76,
          )
        : cobalt;
    final glow = _emissive(accent, intensity: 1.65);
    final coreMat = _brightCore(intensity: 2.10);

    // 1. Crisp chamfered forearm cuff collar matching the Navi's gauntlets
    _addForearmCuff(
      root,
      primaryMat: heavy ? pearl : cobalt,
      trimMat: heavy ? gold : _skyCyan(),
      scale: s,
    );

    // 2. Inner anodized cyber-navy mechanical barrel core (recessed beneath shrouds)
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            [
              LoftRing(y: -0.620 * s, rx: 0.098 * s, rz: 0.098 * s, superellipse: 2.15, hardEdge: true),
              LoftRing(y: -0.545 * s, rx: 0.116 * s, rz: 0.116 * s, superellipse: 2.15),
              LoftRing(y: -0.375 * s, rx: 0.138 * s, rz: 0.138 * s, superellipse: 2.15),
              LoftRing(y: -0.240 * s, rx: 0.140 * s, rz: 0.140 * s, superellipse: 2.15),
              LoftRing(y: -0.155 * s, rx: 0.128 * s, rz: 0.128 * s, superellipse: 2.15),
            ],
            segments: 24,
          ),
          navy,
        ),
      ),
    );

    // 3. Layered upper & lower compound-curved glossy armor shrouds
    //    (leaves real 3D recessed lateral heat-sink vents along ±X!)
    for (final shroudAngle in [0.0, math.pi]) {
      root.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.armorShell(
              radiusX: 0.148 * s,
              radiusZ: 0.152 * s,
              height: 0.435 * s,
              thickness: 0.022 * s,
              arcBottom: math.pi * 0.62,
              arcMid: math.pi * 0.76,
              arcTop: math.pi * 0.68,
              bulgeMid: 0.020 * s,
              bottomScale: 0.74,
              topScale: 0.90,
              yBowBottom: -0.020 * s,
              yBowTop: 0.016 * s,
              centerRidge: 0.018 * s,
              arcSegments: 16,
              heightSegments: 8,
            ),
            housingMat,
          ),
        )
          ..position = vm.Vector3(0, -0.378 * s, 0)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), shroudAngle),
      );
    }

    // 4. Recessed glowing lateral plasma chambers + machined titanium vent louvers (±X)
    for (final side in [-1.0, 1.0]) {
      // Glowing plasma capacitor bar deep inside the lateral vent slot
      root.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.018 * s,
              height: 0.27 * s,
              depth: 0.036 * s,
              bevel: 0.004 * s,
              superellipse: 2.4,
            ),
            glow,
          ),
        )..position = vm.Vector3(side * 0.138 * s, -0.365 * s, 0),
      );
      // Blazing thin white plasma core filament inside the glowing vent
      root.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.010 * s,
              height: 0.22 * s,
              depth: 0.014 * s,
              bevel: 0.002 * s,
            ),
            coreMat,
          ),
        )..position = vm.Vector3(side * 0.145 * s, -0.365 * s, 0),
      );
      // 3 crisp machined brushed-titanium cooling louver slats bridging the slot
      for (final ventY in [-0.285 * s, -0.365 * s, -0.445 * s]) {
        root.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.beveledPlate(
                width: 0.022 * s,
                height: 0.022 * s,
                depth: 0.072 * s,
                bevel: 0.004 * s,
                superellipse: 3.4,
              ),
              titanium,
            ),
          )
            ..position = vm.Vector3(side * 0.148 * s, ventY, 0)
            ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), side * 0.22),
        );
      }
    }

    // 5. Sleek dorsal targeting rail & optical sight hood (+Z)
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.beveledPlate(
            width: 0.052 * s,
            height: 0.31 * s,
            depth: 0.028 * s,
            topWidthScale: 0.78,
            bevel: 0.005 * s,
            superellipse: 2.8,
          ),
          pearl,
        ),
      )..position = vm.Vector3(0, -0.355 * s, 0.156 * s),
    );
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.beveledPlate(
            width: 0.026 * s,
            height: 0.056 * s,
            depth: 0.022 * s,
            bevel: 0.004 * s,
          ),
          titanium,
        ),
      )..position = vm.Vector3(0, -0.525 * s, 0.140 * s),
    );
    // Tiny glowing target-lock optical lens on the dorsal sight
    root.add(
      Node(
        mesh: Mesh(SphereGeometry(radius: 0.015 * s, segments: 12, rings: 8), glow),
      )
        ..position = vm.Vector3(0, -0.550 * s, 0.146 * s)
        ..scale = vm.Vector3(1.1, 0.55, 0.8),
    );

    // 6. Contrasting stepped muzzle brake collar + brushed-titanium inner bore sleeve
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            [
              LoftRing(y: -0.692 * s, rx: 0.114 * s, rz: 0.114 * s, superellipse: 2.12, hardEdge: true),
              LoftRing(y: -0.674 * s, rx: 0.130 * s, rz: 0.130 * s, superellipse: 2.12, hardEdge: true),
              LoftRing(y: -0.616 * s, rx: 0.132 * s, rz: 0.132 * s, superellipse: 2.12, hardEdge: true),
              LoftRing(y: -0.590 * s, rx: 0.118 * s, rz: 0.118 * s, superellipse: 2.12),
            ],
            segments: 24,
          ),
          heavy ? gold : pearl,
        ),
      ),
    );
    // Machined titanium inner muzzle ring & deep-navy recessed bore throat
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            [
              LoftRing(y: -0.712 * s, rx: 0.098 * s, rz: 0.098 * s, superellipse: 2.08, hardEdge: true),
              LoftRing(y: -0.684 * s, rx: 0.106 * s, rz: 0.106 * s, superellipse: 2.08, hardEdge: true),
            ],
            segments: 22,
          ),
          titanium,
        ),
      ),
    );
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            [
              LoftRing(y: -0.716 * s, rx: 0.084 * s, rz: 0.084 * s, superellipse: 2.05),
              LoftRing(y: -0.680 * s, rx: 0.086 * s, rz: 0.086 * s, superellipse: 2.05),
            ],
            segments: 20,
          ),
          navy,
        ),
      ),
    );

    // 7. Bright glowing barrel plasma core (accent halo-free bore glow + white-hot center)
    root.add(
      Node(
        mesh: Mesh(
          SphereGeometry(radius: 0.080 * s, segments: 16, rings: 12),
          glow,
        ),
      )
        ..position = vm.Vector3(0, -0.700 * s, 0)
        ..scale = vm.Vector3(1.0, 0.50, 1.0),
    );
    root.add(
      Node(
        mesh: Mesh(
          SphereGeometry(radius: 0.054 * s, segments: 14, rings: 10),
          coreMat,
        ),
      )
        ..position = vm.Vector3(0, -0.714 * s, 0)
        ..scale = vm.Vector3(1.0, 0.54, 1.0),
    );

    // 8. Heavy HiCannon upgrade: dual swept barrel fins, twin segmented plasma
    //    charge coils & sleek underslung stabilizer vane
    if (heavy) {
      for (final side in [-1.0, 1.0]) {
        // Sleek swept gold barrel fin projecting cleanly radially along ±X
        root.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.sweptBlade(
                length: 0.38 * s,
                rootChord: 0.118 * s,
                tipChord: 0.030 * s,
                thickness: 0.022 * s,
                sweepZ: 0.032 * s,
              ),
              gold,
            ),
          )
            ..position = vm.Vector3(side * 0.172 * s, -0.22 * s, 0)
            ..rotation = vm.Quaternion.euler(
              side * math.pi / 2,
              math.pi,
              0,
            ),
        );
        // Glossy pearl accent leading rib nestled along each barrel fin
        root.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.sweptBlade(
                length: 0.24 * s,
                rootChord: 0.052 * s,
                tipChord: 0.014 * s,
                thickness: 0.026 * s,
                sweepZ: 0.018 * s,
              ),
              pearl,
            ),
          )
            ..position = vm.Vector3(side * 0.166 * s, -0.25 * s, 0)
            ..rotation = vm.Quaternion.euler(
              side * math.pi / 2,
              math.pi,
              0,
            ),
        );

        // Glowing twin upper charge coils with machined titanium coil rings
        final coilX = side * 0.118 * s;
        final coilZ = 0.108 * s;
        root.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.loft(
                [
                  LoftRing(y: -0.575 * s, rx: 0.030 * s, rz: 0.030 * s, superellipse: 2.0),
                  LoftRing(y: -0.540 * s, rx: 0.037 * s, rz: 0.037 * s, superellipse: 2.0),
                  LoftRing(y: -0.270 * s, rx: 0.037 * s, rz: 0.037 * s, superellipse: 2.0),
                  LoftRing(y: -0.235 * s, rx: 0.030 * s, rz: 0.030 * s, superellipse: 2.0),
                ],
                segments: 16,
              ),
              glow,
            ),
          )..position = vm.Vector3(coilX, 0, coilZ),
        );
        // Blazing white inner plasma core filament inside each charge coil
        root.add(
          Node(
            mesh: Mesh(
              CylinderGeometry(
                bottomRadius: 0.016 * s,
                topRadius: 0.016 * s,
                height: 0.26 * s,
                radialSegments: 12,
              ),
              coreMat,
            ),
          )..position = vm.Vector3(coilX, -0.405 * s, coilZ + 0.015 * s),
        );
        // Segmented brushed-titanium induction bands + pearl mounting caps
        for (final bandY in [-0.335 * s, -0.405 * s, -0.475 * s]) {
          root.add(
            Node(
              mesh: Mesh(
                SculptedGeometry.loft(
                  [
                    LoftRing(y: bandY - 0.010 * s, rx: 0.043 * s, rz: 0.043 * s, superellipse: 2.2),
                    LoftRing(y: bandY + 0.010 * s, rx: 0.043 * s, rz: 0.043 * s, superellipse: 2.2),
                  ],
                  segments: 14,
                ),
                titanium,
              ),
            )..position = vm.Vector3(coilX, 0, coilZ),
          );
        }
        for (final capY in [-0.250 * s, -0.560 * s]) {
          root.add(
            Node(
              mesh: Mesh(
                SculptedGeometry.loft(
                  [
                    LoftRing(y: capY - 0.022 * s, rx: 0.046 * s, rz: 0.046 * s, superellipse: 2.2, hardEdge: true),
                    LoftRing(y: capY + 0.022 * s, rx: 0.046 * s, rz: 0.046 * s, superellipse: 2.2, hardEdge: true),
                  ],
                  segments: 16,
                ),
                pearl,
              ),
            )..position = vm.Vector3(coilX, 0, coilZ),
          );
        }
      }

      // Sleek underslung titanium stabilizer vane (-Z) balancing heavy cannon profile
      root.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.sweptBlade(
              length: 0.30 * s,
              rootChord: 0.085 * s,
              tipChord: 0.022 * s,
              thickness: 0.024 * s,
              sweepZ: 0.025 * s,
            ),
            titanium,
          ),
        )
          ..position = vm.Vector3(0, -0.28 * s, -0.155 * s)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi),
      );
    }

    return root;
  }

  /// Sleek cuffed wrist-mounted Battle Network Cyber Sword hilt with machined
  /// emitter housing, sculpted winglet handguard, metallic root projector spine,
  /// and tri-layer razor-sharp stylized anime energy blade!
  static Node buildArmSwordOverlay(Color accent, {double length = 1.05}) {
    final root = Node(name: 'vfx_hand_sword');
    final cobalt = _cobaltBlue();
    final pearl = _pearlWhite();
    final gold = _cyberGold();
    final titanium = _brushedTitanium();
    final navy = _deepNavy();
    final outerBladeMat = _emissive(accent, intensity: 1.50, alpha: 0.62);
    final midBladeMat = _emissive(
      _mixColor(accent, Colors.white, 0.32),
      intensity: 1.78,
      alpha: 0.88,
    );
    final coreMat = _brightCore(intensity: 2.15);
    final gemMat = _emissive(accent, intensity: 1.70);

    // 1. Crisp chamfered forearm cuff collar
    _addForearmCuff(
      root,
      primaryMat: cobalt,
      trimMat: gold,
    );

    // 2. Layered wrist emitter sleeve (navy core + sculpted glossy pearl outer shell)
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: -0.268, rx: 0.094, rz: 0.114, superellipse: 2.2),
              LoftRing(y: -0.205, rx: 0.112, rz: 0.128, superellipse: 2.15),
              LoftRing(y: -0.155, rx: 0.124, rz: 0.132, superellipse: 2.1),
            ],
            segments: 22,
          ),
          navy,
        ),
      ),
    );
    for (final zAngle in [0.0, math.pi]) {
      root.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.armorShell(
              radiusX: 0.124,
              radiusZ: 0.136,
              height: 0.115,
              thickness: 0.018,
              arcBottom: math.pi * 0.64,
              arcMid: math.pi * 0.74,
              arcTop: math.pi * 0.70,
              bulgeMid: 0.010,
              centerRidge: 0.014,
              arcSegments: 14,
              heightSegments: 5,
            ),
            pearl,
          ),
        )
          ..position = vm.Vector3(0, -0.208, 0)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), zAngle),
      );
    }

    // Recessed glowing lateral energy conduits + machined titanium capacitor ribs
    for (final side in [-1.0, 1.0]) {
      root.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.016,
              height: 0.084,
              depth: 0.022,
              bevel: 0.003,
            ),
            gemMat,
          ),
        )..position = vm.Vector3(side * 0.118, -0.208, 0.0),
      );
      for (final ribY in [-0.184, -0.232]) {
        root.add(
          Node(
            mesh: Mesh(
              SculptedGeometry.beveledPlate(
                width: 0.018,
                height: 0.016,
                depth: 0.048,
                bevel: 0.003,
              ),
              titanium,
            ),
          )..position = vm.Vector3(side * 0.122, ribY, 0.0),
        );
      }
    }

    // 3. Compact forward-swept Cyber Katana crossguard (no wide rabbit-ear spikes!)
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: -0.314, rx: 0.108, rz: 0.146, superellipse: 2.3, frontRidge: 0.018, backRidge: 0.012, hardEdge: true),
              LoftRing(y: -0.282, rx: 0.128, rz: 0.162, superellipse: 2.3, frontRidge: 0.022, backRidge: 0.016, hardEdge: true),
              LoftRing(y: -0.252, rx: 0.104, rz: 0.134, superellipse: 2.2),
            ],
            segments: 24,
          ),
          gold,
        ),
      ),
    );
    // Compact forward-swept glossy pearl guard fins hugging the emitter direction
    for (final zDir in [-1.0, 1.0]) {
      root.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.sweptBlade(
              length: 0.135,
              rootChord: 0.056,
              tipChord: 0.014,
              thickness: 0.028,
              sweepZ: zDir * 0.018,
            ),
            pearl,
          ),
        )
          ..position = vm.Vector3(0, -0.288, zDir * 0.122)
          ..rotation = vm.Quaternion.axisAngle(
            vm.Vector3(1, 0, 0),
            zDir > 0 ? math.pi * 0.84 : -math.pi * 0.84,
          ),
      );
      // Glowing faceted power crystal inset on both guard faces
      root.add(
        Node(
          mesh: Mesh(SphereGeometry(radius: 0.026, segments: 14, rings: 10), gemMat),
        )
          ..position = vm.Vector3(0, -0.282, zDir * 0.165)
          ..scale = vm.Vector3(0.85, 1.12, 0.42),
      );
      root.add(
        Node(
          mesh: Mesh(SphereGeometry(radius: 0.013, segments: 10, rings: 8), coreMat),
        )
          ..position = vm.Vector3(0, -0.282, zDir * 0.172)
          ..scale = vm.Vector3(0.75, 1.05, 0.35),
      );
    }

    // Forward-angled Cyber Katana blade pivot so blade aims cleanly along the strike
    // and never stabs vertically into the arena floor!
    final bladeLen = (length * 0.72).clamp(0.68, 1.08);
    final bladePivot = Node(name: 'vfx_sword_blade')
      ..position = vm.Vector3(0, -0.304, 0.020)
      ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi - 0.42);
    root.add(bladePivot);

    // Brushed-titanium emitter aperture & short tapered metallic projector spine
    bladePivot.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.beveledPlate(
            width: 0.062,
            height: 0.026,
            depth: 0.175,
            bevel: 0.005,
            superellipse: 2.4,
          ),
          titanium,
        ),
      )..position = vm.Vector3(0, 0.008, 0),
    );
    bladePivot.add(
      Node(
        mesh: Mesh(
          _cyberKatanaBladeGeo(length: 0.18, chord: 0.088, thickness: 0.044),
          titanium,
        ),
      ),
    );

    // Luminous plasma ignition flare right where the energy katana erupts
    bladePivot.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: 0.0, rx: 0.030, rzFront: 0.102, rzBack: 0.076, superellipse: 1.45),
              LoftRing(y: 0.11, rx: 0.022, rzFront: 0.082, rzBack: 0.062, superellipse: 1.4),
            ],
            segments: 14,
          ),
          coreMat,
        ),
      ),
    );

    // Tri-layer razor-sleek Cyber Katana energy blade (uniform slim body + kissaki tip)
    bladePivot.add(
      Node(
        mesh: Mesh(
          _cyberKatanaBladeGeo(length: bladeLen, chord: 0.155, thickness: 0.042),
          outerBladeMat,
        ),
      ),
    );
    bladePivot.add(
      Node(
        mesh: Mesh(
          _cyberKatanaBladeGeo(length: bladeLen * 0.98, chord: 0.112, thickness: 0.026),
          midBladeMat,
        ),
      ),
    );
    bladePivot.add(
      Node(
        mesh: Mesh(
          _cyberKatanaBladeGeo(length: bladeLen * 0.95, chord: 0.062, thickness: 0.015),
          coreMat,
        ),
      ),
    );

    return root;
  }

  /// Sleek cuffed Prism/Laser Cannon accelerator emitter with layered glossy
  /// housing, brushed-titanium capacitor core, smooth sculpted twin focusing
  /// prongs + micro-vanes, and radiant white-hot focal crystal at barrel tip
  /// (zero floating halo torus rings).
  static Node buildArmLaserEmitterOverlay(Color accent) {
    final root = Node(name: 'vfx_hand_laser');
    final cobalt = _cobaltBlue();
    final pearl = _pearlWhite();
    final gold = _cyberGold();
    final titanium = _brushedTitanium();
    final navy = _deepNavy();
    final glow = _emissive(accent, intensity: 1.70);
    final auraMat = _emissive(accent, intensity: 1.55, alpha: 0.54);
    final coreMat = _brightCore(intensity: 2.25);

    // 1. Crisp chamfered forearm cuff collar
    _addForearmCuff(
      root,
      primaryMat: cobalt,
      trimMat: pearl,
    );

    // 2. Inner brushed-titanium capacitor barrel + layered glossy pearl shrouds
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: -0.460, rx: 0.102, rz: 0.102, superellipse: 2.15, hardEdge: true),
              LoftRing(y: -0.395, rx: 0.126, rz: 0.122, superellipse: 2.15),
              LoftRing(y: -0.260, rx: 0.138, rz: 0.134, superellipse: 2.15),
              LoftRing(y: -0.155, rx: 0.128, rz: 0.128, superellipse: 2.12),
            ],
            segments: 24,
          ),
          titanium,
        ),
      ),
    );
    for (final shroudAngle in [0.0, math.pi]) {
      root.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.armorShell(
              radiusX: 0.146,
              radiusZ: 0.142,
              height: 0.275,
              thickness: 0.020,
              arcBottom: math.pi * 0.62,
              arcMid: math.pi * 0.74,
              arcTop: math.pi * 0.68,
              bulgeMid: 0.016,
              bottomScale: 0.80,
              topScale: 0.90,
              centerRidge: 0.014,
              arcSegments: 16,
              heightSegments: 6,
            ),
            pearl,
          ),
        )
          ..position = vm.Vector3(0, -0.300, 0)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), shroudAngle),
      );
    }

    // Contrasting glossy gold prism-lock collar ring + 4 flush titanium clamp lugs
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: -0.482, rx: 0.114, rz: 0.114, superellipse: 2.15, hardEdge: true),
              LoftRing(y: -0.442, rx: 0.134, rz: 0.130, superellipse: 2.15, hardEdge: true),
              LoftRing(y: -0.412, rx: 0.128, rz: 0.124, superellipse: 2.15),
            ],
            segments: 24,
          ),
          gold,
        ),
      ),
    );

    // Recessed navy & glowing accent energy channels on dorsal/ventral (+Z/-Z) faces
    for (final zSide in [-1.0, 1.0]) {
      root.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.056,
              height: 0.22,
              depth: 0.022,
              bevel: 0.004,
            ),
            navy,
          ),
        )..position = vm.Vector3(0, -0.295, zSide * 0.142),
      );
      root.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.024,
              height: 0.18,
              depth: 0.014,
              bevel: 0.003,
            ),
            glow,
          ),
        )..position = vm.Vector3(0, -0.295, zSide * 0.151),
      );
      // Compact brushed-titanium dorsal/ventral micro-focusing vanes framing focal zone
      root.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.sweptBlade(
              length: 0.16,
              rootChord: 0.055,
              tipChord: 0.014,
              thickness: 0.020,
              sweepZ: 0.024,
            ),
            titanium,
          ),
        )
          ..position = vm.Vector3(0, -0.445, zSide * 0.112)
          ..rotation = vm.Quaternion.euler(
            zSide > 0 ? 0.0 : math.pi,
            math.pi,
            0,
          ),
      );
    }

    // 3. Smooth sculpted twin primary focusing prongs (±X) cradling the focal crystal
    for (final side in [-1.0, 1.0]) {
      // Sculpted outer glossy cobalt prong housing curving gracefully inward
      root.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.loft(
              [
                LoftRing(y: -0.710, rx: 0.016, rz: 0.026, xOffset: side * 0.086, superellipse: 1.8),
                LoftRing(y: -0.625, rx: 0.026, rz: 0.048, xOffset: side * 0.120, superellipse: 2.1),
                LoftRing(y: -0.498, rx: 0.036, rz: 0.062, xOffset: side * 0.136, superellipse: 2.2),
                LoftRing(y: -0.375, rx: 0.038, rz: 0.064, xOffset: side * 0.128, superellipse: 2.2),
              ],
              segments: 16,
            ),
            cobalt,
          ),
        ),
      );
      // Glowing inner laser-rail lining each prong + thin blazing white plasma edge
      root.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.016,
              height: 0.22,
              depth: 0.026,
              bevel: 0.003,
            ),
            glow,
          ),
        )
          ..position = vm.Vector3(side * 0.098, -0.552, 0)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), side * 0.15),
      );
      // Sleek gold accent fin along the outer edge of each prong
      root.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.014,
              height: 0.19,
              depth: 0.030,
              bevel: 0.003,
            ),
            gold,
          ),
        )
          ..position = vm.Vector3(side * 0.148, -0.520, 0)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), side * 0.14),
      );
      // Glowing plasma focus bridge linking inner rail straight into the focal crystal
      root.add(
        Node(
          mesh: Mesh(
            CylinderGeometry(
              bottomRadius: 0.010,
              topRadius: 0.010,
              height: 0.075,
              radialSegments: 8,
            ),
            coreMat,
          ),
        )
          ..position = vm.Vector3(side * 0.068, -0.585, 0)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), math.pi / 2),
      );
    }

    // 4. Radiant white-hot faceted focal crystal suspended cleanly between prongs
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: -0.678, rx: 0.008, rz: 0.008, superellipse: 1.2),
              LoftRing(y: -0.585, rx: 0.058, rz: 0.058, superellipse: 1.2, hardEdge: true),
              LoftRing(y: -0.492, rx: 0.008, rz: 0.008, superellipse: 1.2),
            ],
            segments: 6,
          ),
          coreMat,
        ),
      ),
    );
    // Tight translucent accent prism aura hugging the crystal facets
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: -0.706, rx: 0.012, rz: 0.012, superellipse: 1.3),
              LoftRing(y: -0.585, rx: 0.086, rz: 0.086, superellipse: 1.3, hardEdge: true),
              LoftRing(y: -0.464, rx: 0.012, rz: 0.012, superellipse: 1.3),
            ],
            segments: 6,
          ),
          auraMat,
        ),
      ),
    );

    return root;
  }

  // ===========================================================================
  // 2. DISTINCT 3D PROJECTILES & ATTACK MODELS
  // ===========================================================================

  /// Classic GBA Mega Man Battle Network glowing digital deletion bubble
  /// (glossy translucent outer plasma bubble shell + incandescent white inner
  /// core highlight + specular glint; zero halo torus rings).
  static Node buildDeletionBubble(
    Color accentColor, {
    required double radius,
    bool whiteHot = false,
  }) {
    final root = Node(name: 'vfx_deletion_bubble');
    final outerColor = whiteHot
        ? const Color(0xFFE8FAFF)
        : _mixColor(accentColor, Colors.white, 0.18);
    final outerMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(
        outerColor,
        alphaOverride: whiteHot ? 0.68 : 0.54,
      )
      ..emissiveFactor = colorToHdrVec4(
        outerColor,
        intensity: whiteHot ? 1.85 : 1.42,
      )
      ..metallicFactor = 0.08
      ..roughnessFactor = 0.10
      ..clearcoat = 0.90
      ..clearcoatRoughness = 0.07
      ..alphaMode = AlphaMode.blend;
    final coreMat = _brightCore(
      intensity: whiteHot ? 2.25 : 1.95,
      alpha: 0.90,
    );

    // Glossy translucent luminous plasma bubble shell
    root.add(
      Node(mesh: Mesh(_deletionBubbleGeo, outerMat))
        ..scale = vm.Vector3.all(radius),
    );
    // Bright incandescent white-hot inner plasma core
    root.add(
      Node(mesh: Mesh(_deletionBubbleGeo, coreMat))
        ..position = vm.Vector3(0, radius * 0.10, -radius * 0.08)
        ..scale = vm.Vector3.all(radius * (whiteHot ? 0.54 : 0.44)),
    );
    // Crisp glossy off-center bubble specular highlight glint
    root.add(
      Node(mesh: Mesh(_deletionBubbleGeo, coreMat))
        ..position = vm.Vector3(-radius * 0.30, radius * 0.34, -radius * 0.30)
        ..scale = vm.Vector3.all(radius * 0.20),
    );
    return root;
  }

  /// Multi-layered Buster plasma dart / charged Mega Buster energy lance
  /// (blazing white-hot elongated core, sculpted translucent plasma shock-shell,
  /// and swept aerodynamic wake fins on charged/overdrive shots; zero halo rings).
  static Node buildBusterShot(
    Color color, {
    required double dir,
    bool charged = false,
    bool overdrive = false,
  }) {
    final root = Node(name: charged ? 'vfx_charged_buster' : 'vfx_buster_shot');
    final body = Node()
      ..rotation = vm.Quaternion.axisAngle(
        vm.Vector3(0, 0, 1),
        dir > 0 ? -math.pi / 2 : math.pi / 2,
      );
    root.add(body);

    final isHeavy = charged || overdrive;
    final scale = overdrive ? 1.16 : 1.0;
    if (scale != 1.0) {
      body.scale = vm.Vector3.all(scale);
    }

    final coreMat = _brightCore(intensity: isHeavy ? 2.25 : 2.0);
    final shellMat = _emissive(
      color,
      intensity: isHeavy ? 1.65 : 1.35,
      alpha: isHeavy ? 0.56 : 0.64,
    );

    if (!isHeavy) {
      // Sleek high-velocity plasma needle dart for tap shots
      body.add(Node(mesh: Mesh(_tapShellGeo, shellMat)));
      body.add(Node(mesh: Mesh(_tapCoreGeo, coreMat)));
      return root;
    }

    // Badass charged Buster / EX Overdrive multi-layered plasma lance
    final finMat = _emissive(
      _mixColor(color, Colors.white, 0.32),
      intensity: 1.75,
      alpha: 0.78,
    );
    body.add(Node(mesh: Mesh(_chargedShellGeo, shellMat)));
    body.add(Node(mesh: Mesh(_chargedCoreGeo, coreMat)));
    for (var i = 0; i < 4; i++) {
      final a = i * math.pi / 2 + math.pi / 4;
      body.add(
        Node(mesh: Mesh(_chargedWakeFinGeo, finMat))
          ..position = vm.Vector3(math.sin(a) * 0.13, -0.06, math.cos(a) * 0.13)
          ..rotation = vm.Quaternion.euler(a, math.pi, 0),
      );
    }
    return root;
  }

  /// Low-profile cyber-grid tile-hit impact shock flare (replaces opaque giant
  /// pillar cones with crisp panel-edge shock bars, ground cross-star flash,
  /// and slender rising translucent energy streaks that never obscure fighters).
  static Node buildTileImpactFlare(Color color) {
    final root = Node(name: 'vfx_tile_impact');
    final outerMat = _emissive(color, intensity: 1.60, alpha: 0.66);
    final coreMat = _brightCore(intensity: 2.15, alpha: 0.92);

    // Crisp low-profile glowing perimeter frame hugging the struck panel
    const halfSpan = 0.54;
    for (final side in [-1.0, 1.0]) {
      root.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: halfSpan * 2.0,
              height: 0.055,
              depth: 0.055,
              bevel: 0.010,
            ),
            outerMat,
          ),
        )..position = vm.Vector3(0, 0.04, side * halfSpan),
      );
      root.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.055,
              height: 0.055,
              depth: halfSpan * 2.0,
              bevel: 0.010,
            ),
            outerMat,
          ),
        )..position = vm.Vector3(side * halfSpan, 0.04, 0),
      );
    }

    // Crisp white-hot ground cross-star flash right on the panel center
    for (final rotY in [math.pi / 4, -math.pi / 4]) {
      root.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.96,
              height: 0.032,
              depth: 0.095,
              bevel: 0.008,
              superellipse: 1.35,
            ),
            coreMat,
          ),
        )
          ..position = vm.Vector3(0, 0.06, 0)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), rotY),
      );
    }

    // 4 slender rising translucent plasma spark streaks (no bulky opaque cylinders!)
    final streakSpecs = [
      (x: -0.32, z: -0.26, h: 0.72, r: 0.026),
      (x: 0.30, z: 0.24, h: 0.86, r: 0.028),
      (x: -0.24, z: 0.32, h: 0.62, r: 0.024),
      (x: 0.28, z: -0.30, h: 0.78, r: 0.026),
    ];
    for (final st in streakSpecs) {
      root.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.loft(
              [
                LoftRing(y: 0.04, rx: st.r * 0.45, rz: st.r * 0.45),
                LoftRing(y: st.h * 0.38, rx: st.r, rz: st.r),
                LoftRing(y: st.h, rx: 0.006, rz: 0.006),
              ],
              segments: 8,
            ),
            outerMat,
          ),
        )..position = vm.Vector3(st.x, 0, st.z),
      );
      root.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.loft(
              [
                LoftRing(y: 0.06, rx: st.r * 0.25, rz: st.r * 0.25),
                LoftRing(y: st.h * 0.36, rx: st.r * 0.48, rz: st.r * 0.48),
                LoftRing(y: st.h * 0.86, rx: 0.004, rz: 0.004),
              ],
              segments: 8,
            ),
            coreMat,
          ),
        )..position = vm.Vector3(st.x, 0, st.z),
      );
    }

    return root;
  }

  /// High-impact glossy Battle Network Cannon / HiCannon shell with two-tone
  /// machined warhead, plasma-tipped gold nose cone, glowing drive collar,
  /// swept stabilizer fins with luminous edges, and tri-layer Mach thruster!
  static Node buildCannonShell(Color accent, {bool heavy = false, required double dir}) {
    final root = Node(name: 'vfx_cannon_shell');
    final s = heavy ? 1.28 : 1.0;

    final bodyMat = heavy ? _pearlWhite() : _cobaltBlue();
    final gold = _cyberGold();
    final titanium = _brushedTitanium();
    final navy = _deepNavy();
    final glowMat = _emissive(accent, intensity: 1.70);
    final tailOuterMat = _emissive(
      heavy ? const Color(0xFFFF6D00) : accent,
      intensity: 1.50,
      alpha: 0.64,
    );
    final tailMidMat = _emissive(
      heavy ? const Color(0xFFFFEA00) : _mixColor(accent, Colors.white, 0.35),
      intensity: 1.75,
      alpha: 0.86,
    );
    final coreMat = _brightCore(intensity: 2.15);

    // Sculpted warhead oriented along +Y, rotated to point along `dir` (+X or -X)
    final body = Node()
      ..rotation = vm.Quaternion.axisAngle(
        vm.Vector3(0, 0, 1),
        dir > 0 ? -math.pi / 2 : math.pi / 2,
      );
    root.add(body);

    // Smooth glossy tapered shell body + machined titanium rear drive skirt
    body.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            [
              LoftRing(y: -0.19 * s, rx: 0.118 * s, rz: 0.118 * s, superellipse: 2.08, hardEdge: true),
              LoftRing(y: -0.11 * s, rx: 0.136 * s, rz: 0.136 * s, superellipse: 2.08, hardEdge: true),
            ],
            segments: 20,
          ),
          titanium,
        ),
      ),
    );
    body.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            [
              LoftRing(y: -0.11 * s, rx: 0.146 * s, rz: 0.146 * s, superellipse: 2.08, hardEdge: true),
              LoftRing(y: 0.02 * s, rx: 0.156 * s, rz: 0.156 * s, superellipse: 2.08),
              LoftRing(y: 0.16 * s, rx: 0.136 * s, rz: 0.136 * s, superellipse: 2.08, hardEdge: true),
              LoftRing(y: 0.24 * s, rx: 0.092 * s, rz: 0.092 * s, superellipse: 2.08),
            ],
            segments: 22,
          ),
          bodyMat,
        ),
      ),
    );
    // Contrasting glossy gold ballistic nose cone + incandescent plasma nose tip
    body.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            [
              LoftRing(y: 0.16 * s, rx: 0.138 * s, rz: 0.138 * s, superellipse: 2.08),
              LoftRing(y: 0.28 * s, rx: 0.084 * s, rz: 0.084 * s, superellipse: 2.08),
              LoftRing(y: 0.36 * s, rx: 0.032 * s, rz: 0.032 * s, superellipse: 2.0),
            ],
            segments: 20,
          ),
          gold,
        ),
      ),
    );
    body.add(
      Node(
        mesh: Mesh(SphereGeometry(radius: 0.036 * s, segments: 12, rings: 8), coreMat),
      )
        ..position = vm.Vector3(0, 0.365 * s, 0)
        ..scale = vm.Vector3(0.95, 1.35, 0.95),
    );

    // Crisp recessed navy seam collar + vivid glowing plasma drive band
    body.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            [
              LoftRing(y: -0.055 * s, rx: 0.162 * s, rz: 0.162 * s, superellipse: 2.08),
              LoftRing(y: 0.015 * s, rx: 0.162 * s, rz: 0.162 * s, superellipse: 2.08),
            ],
            segments: 20,
          ),
          navy,
        ),
      ),
    );
    body.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            [
              LoftRing(y: -0.042 * s, rx: 0.170 * s, rz: 0.170 * s, superellipse: 2.08),
              LoftRing(y: 0.002 * s, rx: 0.170 * s, rz: 0.170 * s, superellipse: 2.08),
            ],
            segments: 20,
          ),
          glowMat,
        ),
      ),
    );

    // 4 sleek radial stabilizer tail fins with glowing trailing energy edges
    for (var i = 0; i < 4; i++) {
      final angle = i * math.pi / 2 + math.pi / 4;
      final sinA = math.sin(angle);
      final cosA = math.cos(angle);
      body.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.sweptBlade(
              length: (heavy ? 0.20 : 0.145) * s,
              rootChord: 0.14 * s,
              tipChord: 0.030 * s,
              thickness: 0.020 * s,
              sweepZ: 0.050 * s,
            ),
            heavy ? gold : _skyCyan(),
          ),
        )
          ..position = vm.Vector3(sinA * 0.112 * s, -0.10 * s, cosA * 0.112 * s)
          ..rotation = vm.Quaternion.euler(angle, math.pi / 2, 0),
      );
      body.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.sweptBlade(
              length: (heavy ? 0.18 : 0.13) * s,
              rootChord: 0.045 * s,
              tipChord: 0.012 * s,
              thickness: 0.012 * s,
              sweepZ: 0.048 * s,
            ),
            glowMat,
          ),
        )
          ..position = vm.Vector3(sinA * 0.118 * s, -0.145 * s, cosA * 0.118 * s)
          ..rotation = vm.Quaternion.euler(angle, math.pi / 2, 0),
      );
    }

    // Tri-layer high-velocity plasma thruster plume (outer shock + mid jet + white needle)
    body.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            [
              LoftRing(y: -0.74 * s, rx: 0.014 * s, rz: 0.014 * s),
              LoftRing(y: -0.44 * s, rx: 0.120 * s, rz: 0.120 * s),
              LoftRing(y: -0.18 * s, rx: 0.132 * s, rz: 0.132 * s),
            ],
            segments: 16,
          ),
          tailOuterMat,
        ),
      ),
    );
    body.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            [
              LoftRing(y: -0.58 * s, rx: 0.012 * s, rz: 0.012 * s),
              LoftRing(y: -0.34 * s, rx: 0.082 * s, rz: 0.082 * s),
              LoftRing(y: -0.18 * s, rx: 0.098 * s, rz: 0.098 * s),
            ],
            segments: 14,
          ),
          tailMidMat,
        ),
      ),
    );
    body.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            [
              LoftRing(y: -0.42 * s, rx: 0.009 * s, rz: 0.009 * s),
              LoftRing(y: -0.25 * s, rx: 0.048 * s, rz: 0.048 * s),
              LoftRing(y: -0.17 * s, rx: 0.062 * s, rz: 0.062 * s),
            ],
            segments: 12,
          ),
          coreMat,
        ),
      ),
    );

    return root;
  }

  /// Razor-sharp stylized anime Crescent Sword Slash Arc tapering smoothly to
  /// true needle points at both tips (translucent colored plasma wake + vivid
  /// mid edge + blazing white-hot cutting core; zero blunt blocky ends).
  static Node buildSlashCrescent(
    Color color, {
    required double dir,
    double scale = 1.0,
    bool cross = false,
  }) {
    final root = Node(name: 'vfx_slash_crescent');
    final outerMat = _emissive(color, intensity: 1.50, alpha: 0.56);
    final midMat = _emissive(
      _mixColor(color, Colors.white, 0.36),
      intensity: 1.78,
      alpha: 0.86,
    );
    final innerMat = _brightCore(intensity: 2.25, alpha: 0.98);

    // Rotate so crescent's `+Z` apex leads cleanly along `dir` (+X or -X)
    final yaw = dir > 0 ? math.pi / 2 : -math.pi / 2;

    void addLayeredArc(double roll, double arcScale) {
      final arcNode = Node()..rotation = vm.Quaternion.euler(yaw, 0, roll);
      // Wide outer translucent aerodynamic plasma wake tapering to needle tips
      arcNode.add(
        Node(
          mesh: Mesh(
            _taperedCrescentGeo(
              radiusX: 1.08 * arcScale,
              radiusZ: 0.68 * arcScale,
              maxHeight: 0.16 * arcScale,
              maxRadialWidth: 0.44 * arcScale,
              arcRadians: math.pi * 0.92,
              segments: 28,
            ),
            outerMat,
          ),
        ),
      );
      // Crisp bright mid-energy blade trail
      arcNode.add(
        Node(
          mesh: Mesh(
            _taperedCrescentGeo(
              radiusX: 1.11 * arcScale,
              radiusZ: 0.71 * arcScale,
              maxHeight: 0.095 * arcScale,
              maxRadialWidth: 0.24 * arcScale,
              arcRadians: math.pi * 0.88,
              segments: 26,
            ),
            midMat,
          ),
        ),
      );
      // Razor-thin blazing white-hot leading cutting edge
      arcNode.add(
        Node(
          mesh: Mesh(
            _taperedCrescentGeo(
              radiusX: 1.13 * arcScale,
              radiusZ: 0.73 * arcScale,
              maxHeight: 0.044 * arcScale,
              maxRadialWidth: 0.095 * arcScale,
              arcRadians: math.pi * 0.84,
              segments: 24,
            ),
            innerMat,
          ),
        ),
      );
      root.add(arcNode);
    }

    addLayeredArc(0.18, scale);
    if (cross) {
      // Intersecting diagonal razor-tapered anime X-slash arc!
      addLayeredArc(-0.56, scale * 1.06);
    }

    return root;
  }

  /// Dramatic multi-layered anime FireTower inferno pillar with 4 spiraling
  /// sculpted flame licks, molten golden-amber mid vortex, blazing white-gold
  /// core spire, and radiant caldera base!
  static Node buildFireTower() {
    final root = Node(name: 'vfx_fire_tower');
    final outerFlame = _emissive(const Color(0xFFFF4D15), intensity: 1.50, alpha: 0.76);
    final midFlame = _emissive(const Color(0xFFFFB300), intensity: 1.72, alpha: 0.88);
    final hotCore = _emissive(const Color(0xFFFFFAE0), intensity: 2.15);

    // Outer dynamic vermilion-orange stylized flame vortex spire
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: 0.0, rx: 0.52, rz: 0.52, superellipse: 1.65, frontRidge: 0.09, backRidge: 0.09),
              LoftRing(y: 0.54, rx: 0.44, rz: 0.44, superellipse: 1.55, xOffset: 0.07),
              LoftRing(y: 1.16, rx: 0.31, rz: 0.31, superellipse: 1.48, xOffset: -0.06, zOffset: 0.05),
              LoftRing(y: 1.78, rx: 0.16, rz: 0.16, superellipse: 1.42, xOffset: 0.04),
              LoftRing(y: 2.32, rx: 0.02, rz: 0.02),
            ],
            segments: 16,
          ),
          outerFlame,
        ),
      ),
    );
    // Mid golden-amber flame vortex layer
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: 0.04, rx: 0.35, rz: 0.35, superellipse: 1.72),
              LoftRing(y: 0.70, rx: 0.28, rz: 0.28, superellipse: 1.62, xOffset: -0.05, zOffset: -0.04),
              LoftRing(y: 1.38, rx: 0.17, rz: 0.17, superellipse: 1.52, xOffset: 0.04),
              LoftRing(y: 1.94, rx: 0.02, rz: 0.02),
            ],
            segments: 14,
          ),
          midFlame,
        ),
      ),
    );
    // Blazing white-gold inner plasma flame spire
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: 0.06, rx: 0.20, rz: 0.20, superellipse: 1.8),
              LoftRing(y: 0.76, rx: 0.145, rz: 0.145, superellipse: 1.7),
              LoftRing(y: 1.52, rx: 0.02, rz: 0.02),
            ],
            segments: 12,
          ),
          hotCore,
        ),
      ),
    );

    // 4 sculpted curling anime flame tongues spiraling up the outer vortex
    for (var i = 0; i < 4; i++) {
      final a = i * (math.pi / 2);
      final r = 0.44 - i * 0.038;
      final y = 0.18 + i * 0.32;
      root.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.sweptBlade(
              length: 0.78,
              rootChord: 0.24,
              tipChord: 0.02,
              thickness: 0.052,
              sweepZ: 0.16,
            ),
            i.isEven ? midFlame : outerFlame,
          ),
        )
          ..position = vm.Vector3(math.cos(a) * r, y, math.sin(a) * r)
          ..rotation = vm.Quaternion.euler(a + 0.52, 0.30, -0.24),
      );
    }

    // Radiant molten caldera flare base
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: 0.0, rx: 0.62, rz: 0.62, superellipse: 2.0),
              LoftRing(y: 0.18, rx: 0.44, rz: 0.44, superellipse: 1.8),
            ],
            segments: 18,
          ),
          midFlame,
        ),
      ),
    );
    return root;
  }

  /// Luminous curling anime AquaWave tidal surge with translucent turquoise
  /// wave tube, deep sapphire surging keel, glowing inner refraction ribbon,
  /// sculpted white sea-foam crest & dynamic forward spray wings!
  static Node buildAquaWave({required double dir}) {
    final root = Node(name: 'vfx_aqua_wave');
    final waterMat = _emissive(const Color(0xFF00C8FF), intensity: 1.10, alpha: 0.72);
    final deepWaterMat = _emissive(const Color(0xFF0E68EC), intensity: 0.88, alpha: 0.86);
    final highlightMat = _emissive(const Color(0xFF7AF6FF), intensity: 1.40, alpha: 0.82);
    final foamMat = _emissive(const Color(0xFFF4FEFF), intensity: 1.65, alpha: 0.95);

    // Orient wave crest to curl forward along `dir` (+X or -X)
    final waveGroup = Node()
      ..rotation = vm.Quaternion.axisAngle(
        vm.Vector3(0, 1, 0),
        dir > 0 ? math.pi / 2 : -math.pi / 2,
      );
    root.add(waveGroup);

    // Swept curling translucent tsunami arch
    waveGroup.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: 0.0, rx: 0.66, rzFront: 0.38, rzBack: 0.44, zOffset: -0.06, superellipse: 2.4),
              LoftRing(y: 0.38, rx: 0.62, rzFront: 0.30, rzBack: 0.34, zOffset: -0.10, superellipse: 2.3),
              LoftRing(y: 0.80, rx: 0.58, rzFront: 0.26, rzBack: 0.24, zOffset: 0.05, superellipse: 2.2),
              LoftRing(y: 1.15, rx: 0.55, rzFront: 0.29, rzBack: 0.14, zOffset: 0.26, superellipse: 2.1, frontRidge: 0.12),
              LoftRing(y: 1.00, rx: 0.50, rzFront: 0.12, rzBack: 0.08, zOffset: 0.50, superellipse: 2.0),
            ],
            segments: 20,
          ),
          waterMat,
        ),
      ),
    );
    // Rich sapphire-blue rounded surging base keel
    waveGroup.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: 0.0, rx: 0.70, rzFront: 0.42, rzBack: 0.46, zOffset: -0.04, superellipse: 2.4),
              LoftRing(y: 0.25, rx: 0.62, rzFront: 0.34, rzBack: 0.36, zOffset: -0.06, superellipse: 2.3),
              LoftRing(y: 0.40, rx: 0.52, rzFront: 0.18, rzBack: 0.20, zOffset: -0.08, superellipse: 2.2),
            ],
            segments: 20,
          ),
          deepWaterMat,
        ),
      ),
    );
    // Crisp bright aqua-cyan light-refraction ribbon inside the wave curl
    waveGroup.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.beveledPlate(
            width: 1.08,
            height: 0.10,
            depth: 0.22,
            bevel: 0.03,
            superellipse: 2.0,
          ),
          highlightMat,
        ),
      )..position = vm.Vector3(0, 0.88, 0.28),
    );
    // Sculpted white sea-foam curl along the leading crest lip + 5 spray blades
    waveGroup.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.beveledPlate(
            width: 1.12,
            height: 0.16,
            depth: 0.24,
            bevel: 0.04,
            superellipse: 2.0,
          ),
          foamMat,
        ),
      )..position = vm.Vector3(0, 1.10, 0.40),
    );
    for (final xOff in [-0.42, -0.21, 0.0, 0.21, 0.42]) {
      waveGroup.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.sweptBlade(
              length: xOff == 0.0 ? 0.34 : 0.26,
              rootChord: 0.15,
              tipChord: 0.02,
              thickness: 0.048,
              sweepZ: 0.07,
            ),
            foamMat,
          ),
        )
          ..position = vm.Vector3(xOff, 1.08, 0.44)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), 1.88),
      );
    }
    // Swept lateral surf wake wings flanking the lower base
    for (final side in [-1.0, 1.0]) {
      waveGroup.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.sweptBlade(
              length: 0.42,
              rootChord: 0.22,
              tipChord: 0.02,
              thickness: 0.055,
              sweepZ: -0.10,
            ),
            highlightMat,
          ),
        )
          ..position = vm.Vector3(side * 0.62, 0.18, 0.12)
          ..rotation = vm.Quaternion.euler(side * 0.45, -1.10, side * 0.35),
      );
    }

    return root;
  }

  /// Sleek high-tech Battle Network AirHoc disc with glossy cobalt saucer,
  /// brushed-titanium rotor hub, integrated glowing electric-gold bumper rim,
  /// blazing white-gold gyro core, and 4 angled glowing cyan turbo-vanes!
  static Node buildAirHocDisc() {
    final root = Node(name: 'vfx_air_hoc');
    final cobalt = _cobaltBlue();
    final pearl = _pearlWhite();
    final titanium = _brushedTitanium();
    final navy = _deepNavy();
    final rimGlow = _emissive(const Color(0xFFFFE600), intensity: 1.65);
    final cyanTrim = _emissive(const Color(0xFF00E5FF), intensity: 1.50);
    final coreMat = _brightCore(intensity: 2.05);

    // Smooth glossy chamfered cobalt saucer body
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: -0.078, rx: 0.29, rz: 0.29, superellipse: 2.05),
              LoftRing(y: -0.042, rx: 0.358, rz: 0.358, superellipse: 2.05, hardEdge: true),
              LoftRing(y: 0.042, rx: 0.358, rz: 0.358, superellipse: 2.05, hardEdge: true),
              LoftRing(y: 0.078, rx: 0.29, rz: 0.29, superellipse: 2.05),
            ],
            segments: 24,
          ),
          cobalt,
        ),
      ),
    );
    // Glossy pearl upper deck + brushed-titanium turbine ring + navy inner well
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: 0.070, rx: 0.255, rz: 0.255, superellipse: 2.05),
              LoftRing(y: 0.090, rx: 0.225, rz: 0.225, superellipse: 2.05, hardEdge: true),
            ],
            segments: 22,
          ),
          pearl,
        ),
      ),
    );
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: 0.086, rx: 0.195, rz: 0.195, superellipse: 2.05),
              LoftRing(y: 0.100, rx: 0.175, rz: 0.175, superellipse: 2.05, hardEdge: true),
            ],
            segments: 20,
          ),
          titanium,
        ),
      ),
    );
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: 0.094, rx: 0.145, rz: 0.145, superellipse: 2.05),
              LoftRing(y: 0.104, rx: 0.135, rz: 0.135, superellipse: 2.05),
            ],
            segments: 18,
          ),
          navy,
        ),
      ),
    );
    // Integrated glowing electric-gold kinetic bumper rim flush around disc edge
    root.add(
      Node(
        mesh: Mesh(
          TorusGeometry(radius: 0.368, tubeRadius: 0.044, radialSegments: 24, tubularSegments: 10),
          rimGlow,
        ),
      ),
    );
    // Blazing white-gold central gyro core dome
    root.add(
      Node(
        mesh: Mesh(SphereGeometry(radius: 0.115, segments: 16, rings: 10), coreMat),
      )
        ..position = vm.Vector3(0, 0.098, 0)
        ..scale = vm.Vector3(1.0, 0.44, 1.0),
    );
    // 4 crisp angled glowing cyan turbo-vanes so high-speed spin reads cleanly
    for (var i = 0; i < 4; i++) {
      final a = i * math.pi / 2;
      root.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.beveledPlate(
              width: 0.038,
              height: 0.024,
              depth: 0.125,
              bevel: 0.004,
            ),
            cyanTrim,
          ),
        )
          ..position = vm.Vector3(math.sin(a) * 0.24, 0.088, math.cos(a) * 0.24)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), a + 0.32),
      );
    }
    return root;
  }

  /// Continuous, seamlessly connected high-voltage anime Lightning Bolt with
  /// exact point-to-point zigzag joints, blazing arc-flash bend nodes, crisp
  /// multi-segment branch forks, and crackling radial ground arcs!
  static Node buildLightningBolt(Color color) {
    final root = Node(name: 'vfx_lightning');
    final outer = _emissive(color, intensity: 1.65, alpha: 0.58);
    final core = _brightCore(intensity: 2.35);

    void addConnectedArc(
      vm.Vector3 a,
      vm.Vector3 b, {
      required double outerRadius,
      required double coreRadius,
      bool taperToTip = false,
    }) {
      final delta = b - a;
      final len = delta.length;
      if (len < 1e-4) return;
      final mid = (a + b) * 0.5;
      final rot = _quatFromUp(delta);
      final overlap = outerRadius * 1.15;
      final halfLen = (len + overlap) * 0.5;
      final topOuter = taperToTip ? outerRadius * 0.22 : outerRadius * 0.96;
      final topCore = taperToTip ? coreRadius * 0.20 : coreRadius * 0.96;

      root.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.loft(
              [
                LoftRing(y: -halfLen, rx: outerRadius, rz: outerRadius, superellipse: 1.25),
                LoftRing(y: halfLen, rx: topOuter, rz: topOuter, superellipse: 1.25),
              ],
              segments: 6,
            ),
            outer,
          ),
        )
          ..position = mid
          ..rotation = rot,
      );
      root.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.loft(
              [
                LoftRing(y: -halfLen * 1.01, rx: coreRadius, rz: coreRadius, superellipse: 1.2),
                LoftRing(y: halfLen * 1.01, rx: topCore, rz: topCore, superellipse: 1.2),
              ],
              segments: 6,
            ),
            core,
          ),
        )
          ..position = mid
          ..rotation = rot,
      );
    }

    // Continuous 6-waypoint jagged bolt descending seamlessly from sky to tile
    final mainPath = [
      vm.Vector3(0.20, 4.45, 0.08),
      vm.Vector3(-0.22, 3.45, -0.06),
      vm.Vector3(0.26, 2.48, 0.09),
      vm.Vector3(-0.20, 1.56, -0.07),
      vm.Vector3(0.15, 0.74, 0.05),
      vm.Vector3(0.0, 0.05, 0.0),
    ];

    for (var i = 0; i < mainPath.length - 1; i++) {
      final t = i / (mainPath.length - 1);
      final rOuter = 0.088 - t * 0.022;
      final rCore = 0.042 - t * 0.010;
      addConnectedArc(
        mainPath[i],
        mainPath[i + 1],
        outerRadius: rOuter,
        coreRadius: rCore,
      );
      // Bright arc-flash plasma joint node sealing every bend seamlessly
      if (i > 0) {
        root.add(
          Node(mesh: Mesh(SphereGeometry(radius: rOuter * 0.92, segments: 10, rings: 8), outer))
            ..position = mainPath[i],
        );
        root.add(
          Node(mesh: Mesh(SphereGeometry(radius: rCore * 1.15, segments: 10, rings: 8), core))
            ..position = mainPath[i],
        );
      }
    }

    // 3 thin jagged 2-segment crackling branch forks sprouting directly from bends
    final forkChains = [
      [mainPath[1], vm.Vector3(-0.52, 2.98, 0.14), vm.Vector3(-0.76, 2.52, 0.06)],
      [mainPath[2], vm.Vector3(0.56, 2.02, -0.14), vm.Vector3(0.78, 1.58, -0.22)],
      [mainPath[3], vm.Vector3(-0.48, 1.18, 0.16), vm.Vector3(-0.68, 0.80, 0.24)],
    ];
    for (final chain in forkChains) {
      addConnectedArc(chain[0], chain[1], outerRadius: 0.042, coreRadius: 0.020);
      addConnectedArc(
        chain[1],
        chain[2],
        outerRadius: 0.032,
        coreRadius: 0.015,
        taperToTip: true,
      );
    }

    // Crisp blinding ground strike point + 6 jagged crackling surface electric arcs
    final strikeOrigin = mainPath.last;
    root.add(
      Node(mesh: Mesh(SphereGeometry(radius: 0.12, segments: 12, rings: 10), core))
        ..position = strikeOrigin + vm.Vector3(0, 0.04, 0),
    );
    for (var i = 0; i < 6; i++) {
      final a = i * (math.pi / 3) + (i.isEven ? 0.12 : -0.08);
      final a2 = a + (i.isEven ? 0.22 : -0.22);
      final pMid = vm.Vector3(
        math.sin(a) * 0.28,
        i.isEven ? 0.24 : 0.15,
        math.cos(a) * 0.28,
      );
      final pTip = vm.Vector3(
        math.sin(a2) * 0.56,
        0.04,
        math.cos(a2) * 0.56,
      );
      addConnectedArc(strikeOrigin, pMid, outerRadius: 0.038, coreRadius: 0.018);
      addConnectedArc(
        pMid,
        pTip,
        outerRadius: 0.030,
        coreRadius: 0.014,
        taperToTip: true,
      );
    }
    return root;
  }

  /// Spinning vibrant emerald WoodTornado cyclone funnel with bright mint core,
  /// sweeping wind-ribbon spirals, and 8 orbiting dual-tone razor leaf blades!
  static Node buildWoodTornado() {
    final root = Node(name: 'vfx_wood_tornado');
    final outerFunnel = _emissive(const Color(0xFF00E676), intensity: 1.08, alpha: 0.48);
    final innerVortex = _emissive(const Color(0xFFDCFFF2), intensity: 1.55, alpha: 0.68);
    final ribbonMat = _emissive(const Color(0xFF69F0AE), intensity: 1.40, alpha: 0.78);
    final emeraldLeafMat = _satinArmor(
      const Color(0xFF00D868),
      metallic: 0.18,
      roughness: 0.20,
      clearcoat: 0.68,
    )..emissiveFactor = colorToHdrVec4(const Color(0xFF00E676), intensity: 0.70);
    final limeLeafMat = _emissive(const Color(0xFFA2FF6A), intensity: 1.40);

    // Outer swirling translucent emerald cyclone funnel
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: 0.0, rx: 0.15, rz: 0.15),
              LoftRing(y: 0.56, rx: 0.30, rz: 0.30, xOffset: 0.05),
              LoftRing(y: 1.18, rx: 0.46, rz: 0.46, xOffset: -0.05),
              LoftRing(y: 1.78, rx: 0.60, rz: 0.60, xOffset: 0.04),
              LoftRing(y: 2.34, rx: 0.72, rz: 0.72),
            ],
            segments: 20,
          ),
          outerFunnel,
        ),
      ),
    );
    // Bright mint-white inner vortex core
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: 0.04, rx: 0.075, rz: 0.075),
              LoftRing(y: 0.88, rx: 0.185, rz: 0.185, xOffset: -0.03),
              LoftRing(y: 1.68, rx: 0.29, rz: 0.29, xOffset: 0.03),
              LoftRing(y: 2.24, rx: 0.34, rz: 0.34),
            ],
            segments: 16,
          ),
          innerVortex,
        ),
      ),
    );

    // 8 sharp orbiting dual-tone razor leaf blades spiraling up the cyclone
    for (var i = 0; i < 8; i++) {
      final a = i * (math.pi / 4);
      final r = 0.23 + i * 0.064;
      final y = 0.22 + i * 0.27;
      root.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.sweptBlade(
              length: 0.52,
              rootChord: 0.175,
              tipChord: 0.02,
              thickness: 0.024,
              sweepZ: 0.075,
            ),
            i.isEven ? limeLeafMat : emeraldLeafMat,
          ),
        )
          ..position = vm.Vector3(math.cos(a) * r, y, math.sin(a) * r)
          ..rotation = vm.Quaternion.euler(a, 0.55, 1.15),
      );
    }

    // Sweeping anime curved wind-ribbon arcs spiraling around the vortex
    for (final (y, r, yaw, tilt) in [
      (0.42, 0.36, 0.0, 0.22),
      (1.12, 0.53, 2.1, -0.20),
      (1.84, 0.69, 4.2, 0.18),
    ]) {
      root.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.curvedBand(
              radiusX: r,
              radiusZ: r,
              height: 0.095,
              thickness: 0.028,
              arcRadians: math.pi * 1.18,
              yCurveBow: 0.13,
              segments: 20,
            ),
            ribbonMat,
          ),
        )
          ..position = vm.Vector3(0, y, 0)
          ..rotation = vm.Quaternion.euler(yaw, tilt, -tilt),
      );
    }

    return root;
  }

  /// Lobbed tactical Battle Network crimson-and-gold CrackerBomb cluster charge
  /// with brushed-titanium lock band, recessed navy emitter sockets, and
  /// blazing amber-gold detonator lenses!
  static Node buildCrackerBomb() {
    final root = Node(name: 'vfx_cracker_bomb');
    final crimson = _satinArmor(
      const Color(0xFFE62B3C),
      metallic: 0.26,
      roughness: 0.20,
      clearcoat: 0.74,
    );
    final gold = _cyberGold();
    final titanium = _brushedTitanium();
    final navy = _deepNavy();
    final amberGlow = _emissive(const Color(0xFFFFB300), intensity: 1.75);
    final coreMat = _brightCore(intensity: 2.10);

    // Glossy vibrant crimson armored casing
    root.add(
      Node(mesh: Mesh(SphereGeometry(radius: 0.255, segments: 20, rings: 14), crimson)),
    );
    // Machined brushed-titanium equatorial lock-band + glossy gold meridian rib
    root.add(
      Node(
        mesh: Mesh(
          TorusGeometry(radius: 0.252, tubeRadius: 0.030, radialSegments: 22, tubularSegments: 10),
          titanium,
        ),
      ),
    );
    root.add(
      Node(
        mesh: Mesh(
          TorusGeometry(radius: 0.250, tubeRadius: 0.024, radialSegments: 22, tubularSegments: 10),
          gold,
        ),
      )..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi / 2),
    );
    // Top glossy gold detonator fuse collar + blazing white-hot charge dome
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: 0.21, rx: 0.116, rz: 0.116, superellipse: 2.15),
              LoftRing(y: 0.275, rx: 0.098, rz: 0.098, superellipse: 2.15, hardEdge: true),
              LoftRing(y: 0.305, rx: 0.074, rz: 0.074, superellipse: 2.1),
            ],
            segments: 16,
          ),
          gold,
        ),
      ),
    );
    root.add(
      Node(mesh: Mesh(SphereGeometry(radius: 0.070, segments: 14, rings: 10), coreMat))
        ..position = vm.Vector3(0, 0.312, 0),
    );
    // 4 recessed navy bezels housing blazing amber-gold detonator lenses
    for (var i = 0; i < 4; i++) {
      final a = i * math.pi / 2 + math.pi / 4;
      final cx = math.cos(a);
      final cz = math.sin(a);
      root.add(
        Node(mesh: Mesh(SphereGeometry(radius: 0.072, segments: 12, rings: 8), navy))
          ..position = vm.Vector3(cx * 0.215, 0, cz * 0.215),
      );
      root.add(
        Node(mesh: Mesh(SphereGeometry(radius: 0.056, segments: 12, rings: 8), amberGlow))
          ..position = vm.Vector3(cx * 0.236, 0, cz * 0.236),
      );
    }
    return root;
  }

  /// Falling blazing Orbital Meteor with stylized deep-indigo faceted core,
  /// incandescent bow-shock dome, glowing plasma shock-fins peeling back off
  /// the nose, and tri-layer reentry comet tail!
  static Node buildMeteor() {
    final root = Node(name: 'vfx_meteor');
    final meteorShellMat = _satinArmor(
      const Color(0xFF281A4A),
      metallic: 0.32,
      roughness: 0.30,
      clearcoat: 0.54,
    )..emissiveFactor = colorToHdrVec4(const Color(0xFFFF4500), intensity: 0.95);
    final magmaMat = _emissive(const Color(0xFFFF5514), intensity: 1.65, alpha: 0.78);
    final goldTailMat = _emissive(const Color(0xFFFFCA18), intensity: 1.80, alpha: 0.88);
    final coreMat = _brightCore(intensity: 2.15);

    // Stylized faceted indigo-obsidian molten meteoroid body
    root.add(
      Node(mesh: Mesh(IcosphereGeometry(radius: 0.34, subdivisions: 1), meteorShellMat)),
    );
    // Blazing incandescent leading atmospheric bow-shock dome
    root.add(
      Node(mesh: Mesh(SphereGeometry(radius: 0.26, segments: 16, rings: 12), coreMat))
        ..position = vm.Vector3(0, -0.20, 0)
        ..scale = vm.Vector3(1.16, 0.78, 1.16),
    );
    // 4 dynamic plasma shock-fins peeling upward off the burning nose
    for (var i = 0; i < 4; i++) {
      final a = i * math.pi / 2 + math.pi / 4;
      root.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.sweptBlade(
              length: 0.62,
              rootChord: 0.16,
              tipChord: 0.015,
              thickness: 0.036,
              sweepZ: 0.08,
            ),
            goldTailMat,
          ),
        )
          ..position = vm.Vector3(math.sin(a) * 0.28, -0.04, math.cos(a) * 0.28)
          ..rotation = vm.Quaternion.euler(a, 0.24, 0),
      );
    }
    // Outer fiery-orange reentry comet tail trailing upward (+Y)
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: -0.08, rx: 0.44, rz: 0.44, superellipse: 1.8),
              LoftRing(y: 0.60, rx: 0.30, rz: 0.30, superellipse: 1.7),
              LoftRing(y: 1.62, rx: 0.03, rz: 0.03),
            ],
            segments: 16,
          ),
          magmaMat,
        ),
      ),
    );
    // Mid bright golden-amber reentry flame sheath
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: -0.10, rx: 0.30, rz: 0.30, superellipse: 1.9),
              LoftRing(y: 0.48, rx: 0.195, rz: 0.195, superellipse: 1.8),
              LoftRing(y: 1.24, rx: 0.02, rz: 0.02),
            ],
            segments: 14,
          ),
          goldTailMat,
        ),
      ),
    );
    // Blazing white-hot inner comet needle
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: -0.12, rx: 0.165, rz: 0.165),
              LoftRing(y: 0.34, rx: 0.105, rz: 0.105),
              LoftRing(y: 0.86, rx: 0.015, rz: 0.015),
            ],
            segments: 12,
          ),
          coreMat,
        ),
      ),
    );
    return root;
  }

  /// Multi-layered NeoLaser hyper-beam (soft outer plasma aura + vivid energy
  /// sheath + blazing white-hot inner core + longitudinal muzzle shock fins +
  /// emitter-origin discharge bulb; zero floating halo torus rings).
  static Node buildNeoLaserBeam(Color color, {required double dir, double length = 7.6}) {
    final root = Node(name: 'vfx_neo_laser');
    // Rotating +Y by +pi/2 around Z maps local +Y -> -X and local -Y -> +X
    final beamAxis = Node()
      ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), math.pi / 2);
    root.add(beamAxis);

    final auraMat = _emissive(color, intensity: 1.40, alpha: 0.34);
    final sheathMat = _emissive(
      _mixColor(color, Colors.white, 0.24),
      intensity: 1.68,
      alpha: 0.78,
    );
    final coreMat = _brightCore(intensity: 2.25);

    // Outer wide translucent plasma aura
    beamAxis.add(
      Node(
        mesh: Mesh(
          CylinderGeometry(bottomRadius: 0.36, topRadius: 0.36, height: length, radialSegments: 20),
          auraMat,
        ),
      ),
    );
    // Mid vivid saturated laser sheath
    beamAxis.add(
      Node(
        mesh: Mesh(
          CylinderGeometry(bottomRadius: 0.215, topRadius: 0.215, height: length, radialSegments: 18),
          sheathMat,
        ),
      ),
    );
    // Blazing white-hot inner laser core
    beamAxis.add(
      Node(
        mesh: Mesh(
          CylinderGeometry(bottomRadius: 0.11, topRadius: 0.11, height: length, radialSegments: 14),
          coreMat,
        ),
      ),
    );

    // Radiant focal discharge bulb + 4 directional plasma shock-fins at emitter origin
    final originY = dir * (length * 0.485);
    beamAxis.add(
      Node(mesh: Mesh(SphereGeometry(radius: 0.40, segments: 16, rings: 12), auraMat))
        ..position = vm.Vector3(0, originY, 0)
        ..scale = vm.Vector3(1.0, 1.38, 1.0),
    );
    beamAxis.add(
      Node(mesh: Mesh(SphereGeometry(radius: 0.22, segments: 14, rings: 10), coreMat))
        ..position = vm.Vector3(0, originY, 0)
        ..scale = vm.Vector3(1.0, 1.48, 1.0),
    );
    for (var i = 0; i < 4; i++) {
      final a = i * math.pi / 2 + math.pi / 4;
      beamAxis.add(
        Node(
          mesh: Mesh(
            SculptedGeometry.sweptBlade(
              length: 1.45,
              rootChord: 0.22,
              tipChord: 0.015,
              thickness: 0.032,
              sweepZ: dir > 0 ? -0.05 : 0.05,
            ),
            sheathMat,
          ),
        )
          ..position = vm.Vector3(math.sin(a) * 0.20, originY, math.cos(a) * 0.20)
          ..rotation = vm.Quaternion.euler(a, dir > 0 ? math.pi : 0.0, 0),
      );
    }
    return root;
  }

  /// Descending AreaGrab cyber-territory energy spear slamming point-first into
  /// a claimed panel (4-wing crossed razor plasma spearhead, white-hot inner
  /// core, machined gold/titanium guard collar, glossy cobalt & pearl lance
  /// shaft & glowing crystal finial; zero floating halo torus rings).
  static Node buildAreaGrabSpear(Color color) {
    final root = Node(name: 'vfx_area_grab');
    final pearl = _pearlWhite();
    final cobalt = _cobaltBlue();
    final gold = _cyberGold();
    final titanium = _brushedTitanium();
    final bladeMat = _emissive(color, intensity: 1.60, alpha: 0.84);
    final coreMat = _brightCore(intensity: 2.15);

    // Razor-sharp translucent colored spearhead pointing down to y = 0.0
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.sweptBlade(
            length: 0.94,
            rootChord: 0.34,
            tipChord: 0.025,
            thickness: 0.076,
          ),
          bladeMat,
        ),
      )
        ..position = vm.Vector3(0, 0.94, 0)
        ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi),
    );
    // Crossed perpendicular spear fin for bold 3D silhouette from all angles
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.sweptBlade(
            length: 0.90,
            rootChord: 0.26,
            tipChord: 0.022,
            thickness: 0.058,
          ),
          bladeMat,
        ),
      )
        ..position = vm.Vector3(0, 0.92, 0)
        ..rotation = vm.Quaternion.euler(math.pi / 2, math.pi, 0),
    );
    // Blazing white-hot inner spearhead plasma core
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.sweptBlade(
            length: 0.88,
            rootChord: 0.135,
            tipChord: 0.012,
            thickness: 0.032,
          ),
          coreMat,
        ),
      )
        ..position = vm.Vector3(0, 0.90, 0)
        ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi),
    );

    // Contrasting glossy gold & brushed-titanium flanged spear guard collar
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: 0.87, rx: 0.118, rz: 0.118, superellipse: 2.15, hardEdge: true),
              LoftRing(y: 0.95, rx: 0.144, rz: 0.144, superellipse: 2.15, hardEdge: true),
              LoftRing(y: 1.02, rx: 0.096, rz: 0.096, superellipse: 2.1),
            ],
            segments: 18,
          ),
          gold,
        ),
      ),
    );
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: 1.01, rx: 0.088, rz: 0.088, superellipse: 2.15, hardEdge: true),
              LoftRing(y: 1.07, rx: 0.076, rz: 0.076, superellipse: 2.15),
            ],
            segments: 18,
          ),
          titanium,
        ),
      ),
    );

    // Sleek glossy cobalt & pearl tapered cyber-spear shaft
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: 1.06, rx: 0.068, rz: 0.068, superellipse: 2.1),
              LoftRing(y: 1.40, rx: 0.056, rz: 0.056, superellipse: 2.1),
              LoftRing(y: 1.58, rx: 0.074, rz: 0.074, superellipse: 2.1, hardEdge: true),
              LoftRing(y: 1.66, rx: 0.022, rz: 0.022, superellipse: 2.0),
            ],
            segments: 18,
          ),
          cobalt,
        ),
      ),
    );
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: 1.15, rx: 0.068, rz: 0.068, superellipse: 2.1),
              LoftRing(y: 1.29, rx: 0.066, rz: 0.066, superellipse: 2.1),
            ],
            segments: 18,
          ),
          pearl,
        ),
      ),
    );
    // Glowing top crystal finial + blazing white core
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: 1.62, rx: 0.018, rz: 0.018, superellipse: 1.3),
              LoftRing(y: 1.74, rx: 0.056, rz: 0.056, superellipse: 1.3, hardEdge: true),
              LoftRing(y: 1.88, rx: 0.010, rz: 0.010, superellipse: 1.2),
            ],
            segments: 6,
          ),
          bladeMat,
        ),
      ),
    );
    root.add(
      Node(
        mesh: Mesh(
          SculptedGeometry.loft(
            const [
              LoftRing(y: 1.66, rx: 0.010, rz: 0.010, superellipse: 1.2),
              LoftRing(y: 1.74, rx: 0.028, rz: 0.028, superellipse: 1.2, hardEdge: true),
              LoftRing(y: 1.83, rx: 0.008, rz: 0.008, superellipse: 1.2),
            ],
            segments: 6,
          ),
          coreMat,
        ),
      ),
    );
    return root;
  }
}
