import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_scene/scene.dart';
import 'package:material_ui/material_ui.dart' hide Material;
import 'package:vector_math/vector_math.dart' as vm;
import 'package:netnavi_legends/models/navi_models.dart';
import 'package:netnavi_legends/scene/navi_model_assets.dart';
import 'package:netnavi_legends/scene/sculpted_geometry.dart';

/// Builds distinct, recognizable 3D attack models and temporary hand-mounted
/// weapon overlays (arm cannons, energy swords, prism laser emitters, tidal
/// waves, flame pillars, lightning bolts, tornadoes, cluster bombs, falling
/// meteors, and hyper-beams) in a crisp, realistic satin-gloss Battle Network
/// anime 3D aesthetic.
///
/// All immutable procedural [MeshGeometry] and primitive [Geometry] instances
/// are cached once in `static final` fields so mid-fight attacks incur ZERO
/// procedural triangulation or GPU vertex/index buffer uploads.
class BattleVfxBuilder {
  // ===========================================================================
  // REALISTIC SATIN-GLOSS BATTLE NETWORK PBR MATERIAL PALETTE (CACHED)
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
        ..roughnessFactor = kIsWeb ? math.max(0.16, roughness - 0.03) : roughness
        ..clearcoat = kIsWeb ? 0.0 : clearcoat
        ..clearcoatRoughness = clearcoatRoughness;

  static final PhysicallyBasedMaterial _cobaltMat = _satinArmor(
    const Color(0xFF2279EE),
    metallic: 0.24,
    roughness: 0.22,
    clearcoat: 0.74,
    clearcoatRoughness: 0.12,
  );
  static final PhysicallyBasedMaterial _pearlMat = _satinArmor(
    const Color(0xFFF2F7FF),
    metallic: 0.16,
    roughness: 0.18,
    clearcoat: 0.78,
    clearcoatRoughness: 0.10,
  );
  static final PhysicallyBasedMaterial _goldMat = _satinArmor(
    const Color(0xFFFFC114),
    metallic: 0.56,
    roughness: 0.20,
    clearcoat: 0.74,
    clearcoatRoughness: 0.12,
  );
  static final PhysicallyBasedMaterial _titaniumMat = _satinArmor(
    const Color(0xFFC8D4E6),
    metallic: 0.86,
    roughness: 0.22,
    clearcoat: 0.36,
    clearcoatRoughness: 0.18,
  );
  static final PhysicallyBasedMaterial _navyMat = _satinArmor(
    const Color(0xFF181E42),
    metallic: 0.22,
    roughness: 0.38,
    clearcoat: 0.26,
    clearcoatRoughness: 0.24,
  );
  static final PhysicallyBasedMaterial _skyCyanMat = _satinArmor(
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

  static final PhysicallyBasedMaterial _coreMat200 = _emissive(Colors.white, intensity: 2.00);
  static final PhysicallyBasedMaterial _coreMat215 = _emissive(Colors.white, intensity: 2.15);
  static final PhysicallyBasedMaterial _coreMat225 = _emissive(Colors.white, intensity: 2.25);
  static final PhysicallyBasedMaterial _coreMat235 = _emissive(Colors.white, intensity: 2.35);
  static final PhysicallyBasedMaterial _coreMatFade92 =
      _emissive(Colors.white, intensity: 2.15, alpha: 0.92);
  static final PhysicallyBasedMaterial _coreMatFade98 =
      _emissive(Colors.white, intensity: 2.25, alpha: 0.98);

  // Small material caches for high-frequency projectiles & deletion bubbles
  static final Map<int, PhysicallyBasedMaterial> _emissiveCache = {};
  static PhysicallyBasedMaterial _cachedEmissive(
    Color color, {
    double intensity = 1.40,
    double alpha = 1.0,
  }) {
    final key = Object.hash(
      color.toARGB32(),
      (intensity * 100).round(),
      (alpha * 100).round(),
    );
    return _emissiveCache.putIfAbsent(
      key,
      () => _emissive(color, intensity: intensity, alpha: alpha),
    );
  }

  static final Map<int, PhysicallyBasedMaterial> _bubbleOuterMatCache = {};
  static final PhysicallyBasedMaterial _bubbleCoreHotMat =
      _emissive(Colors.white, intensity: 2.25, alpha: 0.90);
  static final PhysicallyBasedMaterial _bubbleCoreMat =
      _emissive(Colors.white, intensity: 1.95, alpha: 0.90);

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
    int segments = 24,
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

    for (var i = 1; i < segments; i++) {
      final t = i / segments;
      final a = -halfArc + t * arcRadians;
      final s = math.sin(a);
      final c = math.cos(a);
      final env = math.pow(math.sin(t * math.pi), 0.78).toDouble();
      final w = maxRadialWidth * env;
      final h = maxHeight * env;

      final rxRidge = math.max(0.01, radiusX - w * 0.30);
      final rzRidge = math.max(0.01, radiusZ - w * 0.30);
      final rxTrail = math.max(0.01, radiusX - w);
      final rzTrail = math.max(0.01, radiusZ - w);

      rings.add([
        pushVert(vm.Vector3(s * radiusX, 0.0, c * radiusZ), t, 0.0),
        pushVert(vm.Vector3(s * rxRidge, h * 0.5, c * rzRidge), t, 0.33),
        pushVert(vm.Vector3(s * rxTrail, 0.0, c * rzTrail), t, 0.66),
        pushVert(vm.Vector3(s * rxRidge, -h * 0.5, c * rzRidge), t, 1.0),
      ]);
    }

    final endTip = pushVert(tipAt(halfArc), 1.0, 0.5);

    final first = rings.first;
    for (var k = 0; k < 4; k++) {
      final kn = (k + 1) % 4;
      indices
        ..add(startTip)
        ..add(first[k])
        ..add(first[kn]);
    }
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

  // ===========================================================================
  // CACHED STATIC GEOMETRIES (ZERO MID-FIGHT GPU VERTEX UPLOADS!)
  // ===========================================================================

  // Shared unit primitives
  static final MeshGeometry _unitSphere14Geo =
      SphereGeometry(radius: 1.0, segments: 14, rings: 10);
  static final MeshGeometry _unitSphere10Geo =
      SphereGeometry(radius: 1.0, segments: 10, rings: 8);
  static final MeshGeometry _unitCylinder16Geo =
      CylinderGeometry(bottomRadius: 1.0, topRadius: 1.0, height: 1.0, radialSegments: 16);
  static final MeshGeometry _unitCylinder12Geo =
      CylinderGeometry(bottomRadius: 1.0, topRadius: 1.0, height: 1.0, radialSegments: 12);

  // Forearm cuff collar (unit scale)
  static final MeshGeometry _cuffCollarGeo = SculptedGeometry.cuffCollar(
    radiusX: 0.146,
    radiusZ: 0.146,
    height: 0.138,
    topFlare: 1.06,
    grooveDepth: 0.011,
    segments: 22,
  );
  static final MeshGeometry _cuffSeamGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: -0.080, rx: 0.139, rz: 0.139, superellipse: 2.15),
      LoftRing(y: -0.064, rx: 0.139, rz: 0.139, superellipse: 2.15),
    ],
    segments: 20,
    capBottom: false,
    capTop: false,
  );
  static final MeshGeometry _cuffTrimGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: -0.156, rx: 0.138, rz: 0.138, superellipse: 2.15, hardEdge: true),
      LoftRing(y: -0.138, rx: 0.142, rz: 0.142, superellipse: 2.15, hardEdge: true),
    ],
    segments: 20,
  );
  static final MeshGeometry _cuffLockGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: -0.168, rx: 0.132, rz: 0.132, superellipse: 2.15, hardEdge: true),
      LoftRing(y: -0.154, rx: 0.136, rz: 0.136, superellipse: 2.15),
    ],
    segments: 20,
  );

  // Arm Cannon overlay (unit scale; scaled by 1.18 when heavy)
  static final MeshGeometry _cannonCoreGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: -0.620, rx: 0.098, rz: 0.098, superellipse: 2.15, hardEdge: true),
      LoftRing(y: -0.545, rx: 0.116, rz: 0.116, superellipse: 2.15),
      LoftRing(y: -0.375, rx: 0.138, rz: 0.138, superellipse: 2.15),
      LoftRing(y: -0.240, rx: 0.140, rz: 0.140, superellipse: 2.15),
      LoftRing(y: -0.155, rx: 0.128, rz: 0.128, superellipse: 2.15),
    ],
    segments: 20,
  );
  static final MeshGeometry _cannonShroudGeo = SculptedGeometry.armorShell(
    radiusX: 0.148,
    radiusZ: 0.152,
    height: 0.435,
    thickness: 0.022,
    arcBottom: math.pi * 0.62,
    arcMid: math.pi * 0.76,
    arcTop: math.pi * 0.68,
    bulgeMid: 0.020,
    bottomScale: 0.74,
    topScale: 0.90,
    yBowBottom: -0.020,
    yBowTop: 0.016,
    centerRidge: 0.018,
    arcSegments: 14,
    heightSegments: 6,
  );
  static final MeshGeometry _cannonVentBarGeo = SculptedGeometry.beveledPlate(
    width: 0.018,
    height: 0.27,
    depth: 0.036,
    bevel: 0.004,
    superellipse: 2.4,
    segments: 12,
  );
  static final MeshGeometry _cannonVentCoreGeo = SculptedGeometry.beveledPlate(
    width: 0.010,
    height: 0.22,
    depth: 0.014,
    bevel: 0.002,
    segments: 10,
  );
  static final MeshGeometry _cannonVentLouverGeo = SculptedGeometry.beveledPlate(
    width: 0.022,
    height: 0.022,
    depth: 0.072,
    bevel: 0.004,
    superellipse: 3.4,
    segments: 10,
  );
  static final MeshGeometry _cannonDorsalRailGeo = SculptedGeometry.beveledPlate(
    width: 0.052,
    height: 0.31,
    depth: 0.028,
    topWidthScale: 0.78,
    bevel: 0.005,
    superellipse: 2.8,
    segments: 12,
  );
  static final MeshGeometry _cannonSightHoodGeo = SculptedGeometry.beveledPlate(
    width: 0.026,
    height: 0.056,
    depth: 0.022,
    bevel: 0.004,
    segments: 10,
  );
  static final MeshGeometry _cannonMuzzleOuterGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: -0.692, rx: 0.114, rz: 0.114, superellipse: 2.12, hardEdge: true),
      LoftRing(y: -0.674, rx: 0.130, rz: 0.130, superellipse: 2.12, hardEdge: true),
      LoftRing(y: -0.616, rx: 0.132, rz: 0.132, superellipse: 2.12, hardEdge: true),
      LoftRing(y: -0.590, rx: 0.118, rz: 0.118, superellipse: 2.12),
    ],
    segments: 20,
  );
  static final MeshGeometry _cannonMuzzleInnerGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: -0.712, rx: 0.098, rz: 0.098, superellipse: 2.08, hardEdge: true),
      LoftRing(y: -0.684, rx: 0.106, rz: 0.106, superellipse: 2.08, hardEdge: true),
    ],
    segments: 18,
  );
  static final MeshGeometry _cannonBoreThroatGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: -0.716, rx: 0.084, rz: 0.084, superellipse: 2.05),
      LoftRing(y: -0.680, rx: 0.086, rz: 0.086, superellipse: 2.05),
    ],
    segments: 16,
  );
  static final MeshGeometry _cannonHeavyFinGeo = SculptedGeometry.sweptBlade(
    length: 0.38,
    rootChord: 0.118,
    tipChord: 0.030,
    thickness: 0.022,
    sweepZ: 0.032,
  );
  static final MeshGeometry _cannonHeavyRibGeo = SculptedGeometry.sweptBlade(
    length: 0.24,
    rootChord: 0.052,
    tipChord: 0.014,
    thickness: 0.026,
    sweepZ: 0.018,
  );
  static final MeshGeometry _cannonCoilGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: -0.575, rx: 0.030, rz: 0.030, superellipse: 2.0),
      LoftRing(y: -0.540, rx: 0.037, rz: 0.037, superellipse: 2.0),
      LoftRing(y: -0.270, rx: 0.037, rz: 0.037, superellipse: 2.0),
      LoftRing(y: -0.235, rx: 0.030, rz: 0.030, superellipse: 2.0),
    ],
    segments: 12,
  );
  static final MeshGeometry _cannonCoilBandGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: -0.010, rx: 0.043, rz: 0.043, superellipse: 2.2),
      LoftRing(y: 0.010, rx: 0.043, rz: 0.043, superellipse: 2.2),
    ],
    segments: 12,
  );
  static final MeshGeometry _cannonCoilCapGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: -0.022, rx: 0.046, rz: 0.046, superellipse: 2.2, hardEdge: true),
      LoftRing(y: 0.022, rx: 0.046, rz: 0.046, superellipse: 2.2, hardEdge: true),
    ],
    segments: 12,
  );
  static final MeshGeometry _cannonLowerVaneGeo = SculptedGeometry.sweptBlade(
    length: 0.30,
    rootChord: 0.085,
    tipChord: 0.022,
    thickness: 0.024,
    sweepZ: 0.025,
  );

  // Arm Sword overlay
  static final MeshGeometry _swordSleeveCoreGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: -0.268, rx: 0.094, rz: 0.114, superellipse: 2.2),
      LoftRing(y: -0.205, rx: 0.112, rz: 0.128, superellipse: 2.15),
      LoftRing(y: -0.155, rx: 0.124, rz: 0.132, superellipse: 2.1),
    ],
    segments: 18,
  );
  static final MeshGeometry _swordSleeveShellGeo = SculptedGeometry.armorShell(
    radiusX: 0.124,
    radiusZ: 0.136,
    height: 0.115,
    thickness: 0.018,
    arcBottom: math.pi * 0.64,
    arcMid: math.pi * 0.74,
    arcTop: math.pi * 0.70,
    bulgeMid: 0.010,
    centerRidge: 0.014,
    arcSegments: 12,
    heightSegments: 4,
  );
  static final MeshGeometry _swordConduitGeo = SculptedGeometry.beveledPlate(
    width: 0.016,
    height: 0.084,
    depth: 0.022,
    bevel: 0.003,
    segments: 10,
  );
  static final MeshGeometry _swordRibGeo = SculptedGeometry.beveledPlate(
    width: 0.018,
    height: 0.016,
    depth: 0.048,
    bevel: 0.003,
    segments: 10,
  );
  static final MeshGeometry _swordGuardGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: -0.314, rx: 0.108, rz: 0.146, superellipse: 2.3, frontRidge: 0.018, backRidge: 0.012, hardEdge: true),
      LoftRing(y: -0.282, rx: 0.128, rz: 0.162, superellipse: 2.3, frontRidge: 0.022, backRidge: 0.016, hardEdge: true),
      LoftRing(y: -0.252, rx: 0.104, rz: 0.134, superellipse: 2.2),
    ],
    segments: 20,
  );
  static final MeshGeometry _swordGuardFinPosGeo = SculptedGeometry.sweptBlade(
    length: 0.135,
    rootChord: 0.056,
    tipChord: 0.014,
    thickness: 0.028,
    sweepZ: 0.018,
  );
  static final MeshGeometry _swordGuardFinNegGeo = SculptedGeometry.sweptBlade(
    length: 0.135,
    rootChord: 0.056,
    tipChord: 0.014,
    thickness: 0.028,
    sweepZ: -0.018,
  );
  static final MeshGeometry _swordApertureGeo = SculptedGeometry.beveledPlate(
    width: 0.062,
    height: 0.026,
    depth: 0.175,
    bevel: 0.005,
    superellipse: 2.4,
    segments: 12,
  );
  static final MeshGeometry _swordSpineGeo =
      _cyberKatanaBladeGeo(length: 0.18, chord: 0.088, thickness: 0.044);
  static final MeshGeometry _swordFlareGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: 0.0, rx: 0.030, rzFront: 0.102, rzBack: 0.076, superellipse: 1.45),
      LoftRing(y: 0.11, rx: 0.022, rzFront: 0.082, rzBack: 0.062, superellipse: 1.4),
    ],
    segments: 12,
  );
  static final Map<int, ({MeshGeometry outer, MeshGeometry mid, MeshGeometry core})>
      _katanaBladeCache = {};

  // Arm Laser Emitter overlay
  static final MeshGeometry _laserCoreGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: -0.460, rx: 0.102, rz: 0.102, superellipse: 2.15, hardEdge: true),
      LoftRing(y: -0.395, rx: 0.126, rz: 0.122, superellipse: 2.15),
      LoftRing(y: -0.260, rx: 0.138, rz: 0.134, superellipse: 2.15),
      LoftRing(y: -0.155, rx: 0.128, rz: 0.128, superellipse: 2.12),
    ],
    segments: 20,
  );
  static final MeshGeometry _laserShroudGeo = SculptedGeometry.armorShell(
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
    arcSegments: 14,
    heightSegments: 5,
  );
  static final MeshGeometry _laserCollarGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: -0.482, rx: 0.114, rz: 0.114, superellipse: 2.15, hardEdge: true),
      LoftRing(y: -0.442, rx: 0.134, rz: 0.130, superellipse: 2.15, hardEdge: true),
      LoftRing(y: -0.412, rx: 0.128, rz: 0.124, superellipse: 2.15),
    ],
    segments: 20,
  );
  static final MeshGeometry _laserChannelBezelGeo = SculptedGeometry.beveledPlate(
    width: 0.056,
    height: 0.22,
    depth: 0.022,
    bevel: 0.004,
    segments: 10,
  );
  static final MeshGeometry _laserChannelGlowGeo = SculptedGeometry.beveledPlate(
    width: 0.024,
    height: 0.18,
    depth: 0.014,
    bevel: 0.003,
    segments: 10,
  );
  static final MeshGeometry _laserMicroVaneGeo = SculptedGeometry.sweptBlade(
    length: 0.16,
    rootChord: 0.055,
    tipChord: 0.014,
    thickness: 0.020,
    sweepZ: 0.024,
  );
  static final MeshGeometry _laserProngPosGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: -0.710, rx: 0.016, rz: 0.026, xOffset: 0.086, superellipse: 1.8),
      LoftRing(y: -0.625, rx: 0.026, rz: 0.048, xOffset: 0.120, superellipse: 2.1),
      LoftRing(y: -0.498, rx: 0.036, rz: 0.062, xOffset: 0.136, superellipse: 2.2),
      LoftRing(y: -0.375, rx: 0.038, rz: 0.064, xOffset: 0.128, superellipse: 2.2),
    ],
    segments: 14,
  );
  static final MeshGeometry _laserProngNegGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: -0.710, rx: 0.016, rz: 0.026, xOffset: -0.086, superellipse: 1.8),
      LoftRing(y: -0.625, rx: 0.026, rz: 0.048, xOffset: -0.120, superellipse: 2.1),
      LoftRing(y: -0.498, rx: 0.036, rz: 0.062, xOffset: -0.136, superellipse: 2.2),
      LoftRing(y: -0.375, rx: 0.038, rz: 0.064, xOffset: -0.128, superellipse: 2.2),
    ],
    segments: 14,
  );
  static final MeshGeometry _laserInnerRailGeo = SculptedGeometry.beveledPlate(
    width: 0.016,
    height: 0.22,
    depth: 0.026,
    bevel: 0.003,
    segments: 10,
  );
  static final MeshGeometry _laserOuterFinGeo = SculptedGeometry.beveledPlate(
    width: 0.014,
    height: 0.19,
    depth: 0.030,
    bevel: 0.003,
    segments: 10,
  );
  static final MeshGeometry _laserCrystalCoreGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: -0.678, rx: 0.008, rz: 0.008, superellipse: 1.2),
      LoftRing(y: -0.585, rx: 0.058, rz: 0.058, superellipse: 1.2, hardEdge: true),
      LoftRing(y: -0.492, rx: 0.008, rz: 0.008, superellipse: 1.2),
    ],
    segments: 6,
  );
  static final MeshGeometry _laserCrystalAuraGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: -0.706, rx: 0.012, rz: 0.012, superellipse: 1.3),
      LoftRing(y: -0.585, rx: 0.086, rz: 0.086, superellipse: 1.3, hardEdge: true),
      LoftRing(y: -0.464, rx: 0.012, rz: 0.012, superellipse: 1.3),
    ],
    segments: 6,
  );

  // Buster shots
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
    segments: 14,
  );
  static final MeshGeometry _chargedShellGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: -0.66, rx: 0.016, rz: 0.016),
      LoftRing(y: -0.24, rx: 0.155, rz: 0.155),
      LoftRing(y: 0.08, rx: 0.228, rz: 0.228),
      LoftRing(y: 0.28, rx: 0.165, rz: 0.165),
      LoftRing(y: 0.42, rx: 0.024, rz: 0.024),
    ],
    segments: 16,
  );
  static final MeshGeometry _chargedWakeFinGeo = SculptedGeometry.sweptBlade(
    length: 0.44,
    rootChord: 0.15,
    tipChord: 0.012,
    thickness: 0.026,
    sweepZ: 0.075,
  );

  // Tile impact flare
  static final MeshGeometry _tileFrameHGeo = SculptedGeometry.beveledPlate(
    width: 1.08,
    height: 0.055,
    depth: 0.055,
    bevel: 0.010,
    segments: 10,
  );
  static final MeshGeometry _tileFrameVGeo = SculptedGeometry.beveledPlate(
    width: 0.055,
    height: 0.055,
    depth: 1.08,
    bevel: 0.010,
    segments: 10,
  );
  static final MeshGeometry _tileCrossGeo = SculptedGeometry.beveledPlate(
    width: 0.96,
    height: 0.032,
    depth: 0.095,
    bevel: 0.008,
    superellipse: 1.35,
    segments: 10,
  );
  static final MeshGeometry _tileUnitStreakGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: 0.04, rx: 0.45, rz: 0.45),
      LoftRing(y: 0.38, rx: 1.0, rz: 1.0),
      LoftRing(y: 1.00, rx: 0.22, rz: 0.22),
    ],
    segments: 8,
  );

  // Cannon Shell (unit scale; scaled by 1.28 when heavy)
  static final MeshGeometry _shellSkirtGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: -0.19, rx: 0.118, rz: 0.118, superellipse: 2.08, hardEdge: true),
      LoftRing(y: -0.11, rx: 0.136, rz: 0.136, superellipse: 2.08, hardEdge: true),
    ],
    segments: 18,
  );
  static final MeshGeometry _shellBodyGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: -0.11, rx: 0.146, rz: 0.146, superellipse: 2.08, hardEdge: true),
      LoftRing(y: 0.02, rx: 0.156, rz: 0.156, superellipse: 2.08),
      LoftRing(y: 0.16, rx: 0.136, rz: 0.136, superellipse: 2.08, hardEdge: true),
      LoftRing(y: 0.24, rx: 0.092, rz: 0.092, superellipse: 2.08),
    ],
    segments: 20,
  );
  static final MeshGeometry _shellNoseGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: 0.16, rx: 0.138, rz: 0.138, superellipse: 2.08),
      LoftRing(y: 0.28, rx: 0.084, rz: 0.084, superellipse: 2.08),
      LoftRing(y: 0.36, rx: 0.032, rz: 0.032, superellipse: 2.0),
    ],
    segments: 18,
  );
  static final MeshGeometry _shellNavyCollarGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: -0.055, rx: 0.162, rz: 0.162, superellipse: 2.08),
      LoftRing(y: 0.015, rx: 0.162, rz: 0.162, superellipse: 2.08),
    ],
    segments: 18,
  );
  static final MeshGeometry _shellGlowCollarGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: -0.042, rx: 0.170, rz: 0.170, superellipse: 2.08),
      LoftRing(y: 0.002, rx: 0.170, rz: 0.170, superellipse: 2.08),
    ],
    segments: 18,
  );
  static final MeshGeometry _shellFinStdGeo = SculptedGeometry.sweptBlade(
    length: 0.145,
    rootChord: 0.14,
    tipChord: 0.030,
    thickness: 0.020,
    sweepZ: 0.050,
  );
  static final MeshGeometry _shellFinHeavyGeo = SculptedGeometry.sweptBlade(
    length: 0.20,
    rootChord: 0.14,
    tipChord: 0.030,
    thickness: 0.020,
    sweepZ: 0.050,
  );
  static final MeshGeometry _shellFinGlowStdGeo = SculptedGeometry.sweptBlade(
    length: 0.13,
    rootChord: 0.045,
    tipChord: 0.012,
    thickness: 0.012,
    sweepZ: 0.048,
  );
  static final MeshGeometry _shellFinGlowHeavyGeo = SculptedGeometry.sweptBlade(
    length: 0.18,
    rootChord: 0.045,
    tipChord: 0.012,
    thickness: 0.012,
    sweepZ: 0.048,
  );
  static final MeshGeometry _shellTailOuterGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: -0.74, rx: 0.014, rz: 0.014),
      LoftRing(y: -0.44, rx: 0.120, rz: 0.120),
      LoftRing(y: -0.18, rx: 0.132, rz: 0.132),
    ],
    segments: 14,
  );
  static final MeshGeometry _shellTailMidGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: -0.58, rx: 0.012, rz: 0.012),
      LoftRing(y: -0.34, rx: 0.082, rz: 0.082),
      LoftRing(y: -0.18, rx: 0.098, rz: 0.098),
    ],
    segments: 12,
  );
  static final MeshGeometry _shellTailCoreGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: -0.42, rx: 0.009, rz: 0.009),
      LoftRing(y: -0.25, rx: 0.048, rz: 0.048),
      LoftRing(y: -0.17, rx: 0.062, rz: 0.062),
    ],
    segments: 10,
  );

  // Tapered Slash Crescent (unit scale; scaled by `scale` per attack)
  static final MeshGeometry _crescentOuterGeo = _taperedCrescentGeo(
    radiusX: 1.08,
    radiusZ: 0.68,
    maxHeight: 0.16,
    maxRadialWidth: 0.44,
    arcRadians: math.pi * 0.92,
    segments: 24,
  );
  static final MeshGeometry _crescentMidGeo = _taperedCrescentGeo(
    radiusX: 1.11,
    radiusZ: 0.71,
    maxHeight: 0.095,
    maxRadialWidth: 0.24,
    arcRadians: math.pi * 0.88,
    segments: 22,
  );
  static final MeshGeometry _crescentCoreGeo = _taperedCrescentGeo(
    radiusX: 1.13,
    radiusZ: 0.73,
    maxHeight: 0.044,
    maxRadialWidth: 0.095,
    arcRadians: math.pi * 0.84,
    segments: 20,
  );

  // FireTower
  static final MeshGeometry _fireOuterGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: 0.0, rx: 0.52, rz: 0.52, superellipse: 1.65, frontRidge: 0.09, backRidge: 0.09),
      LoftRing(y: 0.54, rx: 0.44, rz: 0.44, superellipse: 1.55, xOffset: 0.07),
      LoftRing(y: 1.16, rx: 0.31, rz: 0.31, superellipse: 1.48, xOffset: -0.06, zOffset: 0.05),
      LoftRing(y: 1.78, rx: 0.16, rz: 0.16, superellipse: 1.42, xOffset: 0.04),
      LoftRing(y: 2.32, rx: 0.02, rz: 0.02),
    ],
    segments: 14,
  );
  static final MeshGeometry _fireMidGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: 0.04, rx: 0.35, rz: 0.35, superellipse: 1.72),
      LoftRing(y: 0.70, rx: 0.28, rz: 0.28, superellipse: 1.62, xOffset: -0.05, zOffset: -0.04),
      LoftRing(y: 1.38, rx: 0.17, rz: 0.17, superellipse: 1.52, xOffset: 0.04),
      LoftRing(y: 1.94, rx: 0.02, rz: 0.02),
    ],
    segments: 12,
  );
  static final MeshGeometry _fireCoreGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: 0.06, rx: 0.20, rz: 0.20, superellipse: 1.8),
      LoftRing(y: 0.76, rx: 0.145, rz: 0.145, superellipse: 1.7),
      LoftRing(y: 1.52, rx: 0.02, rz: 0.02),
    ],
    segments: 10,
  );
  static final MeshGeometry _fireTongueGeo = SculptedGeometry.sweptBlade(
    length: 0.78,
    rootChord: 0.24,
    tipChord: 0.02,
    thickness: 0.052,
    sweepZ: 0.16,
  );
  static final MeshGeometry _fireBaseGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: 0.0, rx: 0.62, rz: 0.62, superellipse: 2.0),
      LoftRing(y: 0.18, rx: 0.44, rz: 0.44, superellipse: 1.8),
    ],
    segments: 16,
  );
  static final PhysicallyBasedMaterial _fireOuterMat =
      _emissive(const Color(0xFFFF4D15), intensity: 1.50, alpha: 0.76);
  static final PhysicallyBasedMaterial _fireMidMat =
      _emissive(const Color(0xFFFFB300), intensity: 1.72, alpha: 0.88);
  static final PhysicallyBasedMaterial _fireHotMat =
      _emissive(const Color(0xFFFFFAE0), intensity: 2.15);

  // AquaWave
  static final MeshGeometry _waveArchGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: 0.0, rx: 0.66, rzFront: 0.38, rzBack: 0.44, zOffset: -0.06, superellipse: 2.4),
      LoftRing(y: 0.38, rx: 0.62, rzFront: 0.30, rzBack: 0.34, zOffset: -0.10, superellipse: 2.3),
      LoftRing(y: 0.80, rx: 0.58, rzFront: 0.26, rzBack: 0.24, zOffset: 0.05, superellipse: 2.2),
      LoftRing(y: 1.15, rx: 0.55, rzFront: 0.29, rzBack: 0.14, zOffset: 0.26, superellipse: 2.1, frontRidge: 0.12),
      LoftRing(y: 1.00, rx: 0.50, rzFront: 0.12, rzBack: 0.08, zOffset: 0.50, superellipse: 2.0),
    ],
    segments: 18,
  );
  static final MeshGeometry _waveKeelGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: 0.0, rx: 0.70, rzFront: 0.42, rzBack: 0.46, zOffset: -0.04, superellipse: 2.4),
      LoftRing(y: 0.25, rx: 0.62, rzFront: 0.34, rzBack: 0.36, zOffset: -0.06, superellipse: 2.3),
      LoftRing(y: 0.40, rx: 0.52, rzFront: 0.18, rzBack: 0.20, zOffset: -0.08, superellipse: 2.2),
    ],
    segments: 18,
  );
  static final MeshGeometry _waveRefractGeo = SculptedGeometry.beveledPlate(
    width: 1.08,
    height: 0.10,
    depth: 0.22,
    bevel: 0.03,
    superellipse: 2.0,
    segments: 12,
  );
  static final MeshGeometry _waveFoamLipGeo = SculptedGeometry.beveledPlate(
    width: 1.12,
    height: 0.16,
    depth: 0.24,
    bevel: 0.04,
    superellipse: 2.0,
    segments: 12,
  );
  static final MeshGeometry _waveSprayCenterGeo = SculptedGeometry.sweptBlade(
    length: 0.34,
    rootChord: 0.15,
    tipChord: 0.02,
    thickness: 0.048,
    sweepZ: 0.07,
  );
  static final MeshGeometry _waveSpraySideGeo = SculptedGeometry.sweptBlade(
    length: 0.26,
    rootChord: 0.15,
    tipChord: 0.02,
    thickness: 0.048,
    sweepZ: 0.07,
  );
  static final MeshGeometry _waveWakeGeo = SculptedGeometry.sweptBlade(
    length: 0.42,
    rootChord: 0.22,
    tipChord: 0.02,
    thickness: 0.055,
    sweepZ: -0.10,
  );
  static final PhysicallyBasedMaterial _waterMat =
      _emissive(const Color(0xFF00C8FF), intensity: 1.10, alpha: 0.72);
  static final PhysicallyBasedMaterial _deepWaterMat =
      _emissive(const Color(0xFF0E68EC), intensity: 0.88, alpha: 0.86);
  static final PhysicallyBasedMaterial _waterHighlightMat =
      _emissive(const Color(0xFF7AF6FF), intensity: 1.40, alpha: 0.82);
  static final PhysicallyBasedMaterial _foamMat =
      _emissive(const Color(0xFFF4FEFF), intensity: 1.65, alpha: 0.95);

  // AirHoc Disc
  static final MeshGeometry _airHocBodyGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: -0.078, rx: 0.29, rz: 0.29, superellipse: 2.05),
      LoftRing(y: -0.042, rx: 0.358, rz: 0.358, superellipse: 2.05, hardEdge: true),
      LoftRing(y: 0.042, rx: 0.358, rz: 0.358, superellipse: 2.05, hardEdge: true),
      LoftRing(y: 0.078, rx: 0.29, rz: 0.29, superellipse: 2.05),
    ],
    segments: 20,
  );
  static final MeshGeometry _airHocDeckGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: 0.070, rx: 0.255, rz: 0.255, superellipse: 2.05),
      LoftRing(y: 0.090, rx: 0.225, rz: 0.225, superellipse: 2.05, hardEdge: true),
    ],
    segments: 18,
  );
  static final MeshGeometry _airHocHubGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: 0.086, rx: 0.195, rz: 0.195, superellipse: 2.05),
      LoftRing(y: 0.100, rx: 0.175, rz: 0.175, superellipse: 2.05, hardEdge: true),
    ],
    segments: 18,
  );
  static final MeshGeometry _airHocWellGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: 0.094, rx: 0.145, rz: 0.145, superellipse: 2.05),
      LoftRing(y: 0.104, rx: 0.135, rz: 0.135, superellipse: 2.05),
    ],
    segments: 16,
  );
  static final MeshGeometry _airHocRimGeo =
      TorusGeometry(radius: 0.368, tubeRadius: 0.044, radialSegments: 20, tubularSegments: 8);
  static final MeshGeometry _airHocVaneGeo = SculptedGeometry.beveledPlate(
    width: 0.038,
    height: 0.024,
    depth: 0.125,
    bevel: 0.004,
    segments: 10,
  );
  static final PhysicallyBasedMaterial _airHocRimMat =
      _emissive(const Color(0xFFFFE600), intensity: 1.65);
  static final PhysicallyBasedMaterial _airHocCyanMat =
      _emissive(const Color(0xFF00E5FF), intensity: 1.50);

  // Lightning Bolt (2 unit-length 6-sided diamond prisms reused across all segments!)
  static final MeshGeometry _boltUnitPrismGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: -0.5, rx: 1.0, rz: 1.0, superellipse: 1.25),
      LoftRing(y: 0.5, rx: 0.96, rz: 0.96, superellipse: 1.25),
    ],
    segments: 6,
  );
  static final MeshGeometry _boltTipPrismGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: -0.5, rx: 1.0, rz: 1.0, superellipse: 1.25),
      LoftRing(y: 0.5, rx: 0.21, rz: 0.21, superellipse: 1.25),
    ],
    segments: 6,
  );

  // WoodTornado
  static final MeshGeometry _tornadoOuterGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: 0.0, rx: 0.15, rz: 0.15),
      LoftRing(y: 0.56, rx: 0.30, rz: 0.30, xOffset: 0.05),
      LoftRing(y: 1.18, rx: 0.46, rz: 0.46, xOffset: -0.05),
      LoftRing(y: 1.78, rx: 0.60, rz: 0.60, xOffset: 0.04),
      LoftRing(y: 2.34, rx: 0.72, rz: 0.72),
    ],
    segments: 18,
  );
  static final MeshGeometry _tornadoInnerGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: 0.04, rx: 0.075, rz: 0.075),
      LoftRing(y: 0.88, rx: 0.185, rz: 0.185, xOffset: -0.03),
      LoftRing(y: 1.68, rx: 0.29, rz: 0.29, xOffset: 0.03),
      LoftRing(y: 2.24, rx: 0.34, rz: 0.34),
    ],
    segments: 14,
  );
  static final MeshGeometry _tornadoLeafGeo = SculptedGeometry.sweptBlade(
    length: 0.52,
    rootChord: 0.175,
    tipChord: 0.02,
    thickness: 0.024,
    sweepZ: 0.075,
  );
  static final List<MeshGeometry> _tornadoRibbonGeos = [
    for (final r in [0.36, 0.53, 0.69])
      SculptedGeometry.curvedBand(
        radiusX: r,
        radiusZ: r,
        height: 0.095,
        thickness: 0.028,
        arcRadians: math.pi * 1.18,
        yCurveBow: 0.13,
        segments: 18,
      ),
  ];
  static final PhysicallyBasedMaterial _tornadoOuterMat =
      _emissive(const Color(0xFF00E676), intensity: 1.08, alpha: 0.48);
  static final PhysicallyBasedMaterial _tornadoInnerMat =
      _emissive(const Color(0xFFDCFFF2), intensity: 1.55, alpha: 0.68);
  static final PhysicallyBasedMaterial _tornadoRibbonMat =
      _emissive(const Color(0xFF69F0AE), intensity: 1.40, alpha: 0.78);
  static final PhysicallyBasedMaterial _emeraldLeafMat = _satinArmor(
    const Color(0xFF00D868),
    metallic: 0.18,
    roughness: 0.20,
    clearcoat: 0.68,
  )..emissiveFactor = colorToHdrVec4(const Color(0xFF00E676), intensity: 0.70);
  static final PhysicallyBasedMaterial _limeLeafMat =
      _emissive(const Color(0xFFA2FF6A), intensity: 1.40);

  // CrackerBomb
  static final MeshGeometry _bombBandEqGeo =
      TorusGeometry(radius: 0.252, tubeRadius: 0.030, radialSegments: 20, tubularSegments: 8);
  static final MeshGeometry _bombBandMerGeo =
      TorusGeometry(radius: 0.250, tubeRadius: 0.024, radialSegments: 20, tubularSegments: 8);
  static final MeshGeometry _bombCollarGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: 0.21, rx: 0.116, rz: 0.116, superellipse: 2.15),
      LoftRing(y: 0.275, rx: 0.098, rz: 0.098, superellipse: 2.15, hardEdge: true),
      LoftRing(y: 0.305, rx: 0.074, rz: 0.074, superellipse: 2.1),
    ],
    segments: 14,
  );
  static final PhysicallyBasedMaterial _bombCrimsonMat = _satinArmor(
    const Color(0xFFE62B3C),
    metallic: 0.26,
    roughness: 0.20,
    clearcoat: 0.74,
  );
  static final PhysicallyBasedMaterial _bombAmberMat =
      _emissive(const Color(0xFFFFB300), intensity: 1.75);

  // Meteor
  static final MeshGeometry _meteorRockGeo = IcosphereGeometry(radius: 0.34, subdivisions: 1);
  static final MeshGeometry _meteorShockFinGeo = SculptedGeometry.sweptBlade(
    length: 0.62,
    rootChord: 0.16,
    tipChord: 0.015,
    thickness: 0.036,
    sweepZ: 0.08,
  );
  static final MeshGeometry _meteorTailOuterGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: -0.08, rx: 0.44, rz: 0.44, superellipse: 1.8),
      LoftRing(y: 0.60, rx: 0.30, rz: 0.30, superellipse: 1.7),
      LoftRing(y: 1.62, rx: 0.03, rz: 0.03),
    ],
    segments: 14,
  );
  static final MeshGeometry _meteorTailMidGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: -0.10, rx: 0.30, rz: 0.30, superellipse: 1.9),
      LoftRing(y: 0.48, rx: 0.195, rz: 0.195, superellipse: 1.8),
      LoftRing(y: 1.24, rx: 0.02, rz: 0.02),
    ],
    segments: 12,
  );
  static final MeshGeometry _meteorTailCoreGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: -0.12, rx: 0.165, rz: 0.165),
      LoftRing(y: 0.34, rx: 0.105, rz: 0.105),
      LoftRing(y: 0.86, rx: 0.015, rz: 0.015),
    ],
    segments: 10,
  );
  static final PhysicallyBasedMaterial _meteorShellMat = _satinArmor(
    const Color(0xFF281A4A),
    metallic: 0.32,
    roughness: 0.30,
    clearcoat: 0.54,
  )..emissiveFactor = colorToHdrVec4(const Color(0xFFFF4500), intensity: 0.95);
  static final PhysicallyBasedMaterial _meteorMagmaMat =
      _emissive(const Color(0xFFFF5514), intensity: 1.65, alpha: 0.78);
  static final PhysicallyBasedMaterial _meteorGoldTailMat =
      _emissive(const Color(0xFFFFCA18), intensity: 1.80, alpha: 0.88);

  // NeoLaser Beam fins
  static final MeshGeometry _laserBeamFinPosGeo = SculptedGeometry.sweptBlade(
    length: 1.45,
    rootChord: 0.22,
    tipChord: 0.015,
    thickness: 0.032,
    sweepZ: -0.05,
  );
  static final MeshGeometry _laserBeamFinNegGeo = SculptedGeometry.sweptBlade(
    length: 1.45,
    rootChord: 0.22,
    tipChord: 0.015,
    thickness: 0.032,
    sweepZ: 0.05,
  );

  // AreaGrab Spear
  static final MeshGeometry _spearPrimaryBladeGeo = SculptedGeometry.sweptBlade(
    length: 0.94,
    rootChord: 0.34,
    tipChord: 0.025,
    thickness: 0.076,
  );
  static final MeshGeometry _spearCrossBladeGeo = SculptedGeometry.sweptBlade(
    length: 0.90,
    rootChord: 0.26,
    tipChord: 0.022,
    thickness: 0.058,
  );
  static final MeshGeometry _spearCoreBladeGeo = SculptedGeometry.sweptBlade(
    length: 0.88,
    rootChord: 0.135,
    tipChord: 0.012,
    thickness: 0.032,
  );
  static final MeshGeometry _spearGoldGuardGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: 0.87, rx: 0.118, rz: 0.118, superellipse: 2.15, hardEdge: true),
      LoftRing(y: 0.95, rx: 0.144, rz: 0.144, superellipse: 2.15, hardEdge: true),
      LoftRing(y: 1.02, rx: 0.096, rz: 0.096, superellipse: 2.1),
    ],
    segments: 16,
  );
  static final MeshGeometry _spearTitaniumGuardGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: 1.01, rx: 0.088, rz: 0.088, superellipse: 2.15, hardEdge: true),
      LoftRing(y: 1.07, rx: 0.076, rz: 0.076, superellipse: 2.15),
    ],
    segments: 16,
  );
  static final MeshGeometry _spearShaftGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: 1.06, rx: 0.068, rz: 0.068, superellipse: 2.1),
      LoftRing(y: 1.40, rx: 0.056, rz: 0.056, superellipse: 2.1),
      LoftRing(y: 1.58, rx: 0.074, rz: 0.074, superellipse: 2.1, hardEdge: true),
      LoftRing(y: 1.66, rx: 0.022, rz: 0.022, superellipse: 2.0),
    ],
    segments: 16,
  );
  static final MeshGeometry _spearGripGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: 1.15, rx: 0.068, rz: 0.068, superellipse: 2.1),
      LoftRing(y: 1.29, rx: 0.066, rz: 0.066, superellipse: 2.1),
    ],
    segments: 16,
  );
  static final MeshGeometry _spearFinialOuterGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: 1.62, rx: 0.018, rz: 0.018, superellipse: 1.3),
      LoftRing(y: 1.74, rx: 0.056, rz: 0.056, superellipse: 1.3, hardEdge: true),
      LoftRing(y: 1.88, rx: 0.010, rz: 0.010, superellipse: 1.2),
    ],
    segments: 6,
  );
  static final MeshGeometry _spearFinialCoreGeo = SculptedGeometry.loft(
    const [
      LoftRing(y: 1.66, rx: 0.010, rz: 0.010, superellipse: 1.2),
      LoftRing(y: 1.74, rx: 0.028, rz: 0.028, superellipse: 1.2, hardEdge: true),
      LoftRing(y: 1.83, rx: 0.008, rz: 0.008, superellipse: 1.2),
    ],
    segments: 6,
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
    final cuff = Node();
    if (scale != 1.0) {
      cuff.scale = vm.Vector3.all(scale);
    }
    parent.add(cuff);

    cuff.add(
      Node(mesh: Mesh(_cuffCollarGeo, primaryMat))
        ..position = vm.Vector3(0, -0.072, 0),
    );
    cuff.add(Node(mesh: Mesh(_cuffSeamGeo, _navyMat)));
    cuff.add(Node(mesh: Mesh(_cuffTrimGeo, trimMat)));
    cuff.add(Node(mesh: Mesh(_cuffLockGeo, _titaniumMat)));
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
    final blenderName = heavy ? 'Vfx_ArmHiCannon' : 'Vfx_ArmCannon';
    if (NaviModelAssets.hasAsset(blenderName)) {
      final glow = _cachedEmissive(accent, intensity: 1.65);
      final root = Node(name: 'vfx_hand_cannon');
      final part = NaviModelAssets.clonePart(
        blenderName,
        reskin: (matName, orig) {
          if (matName.startsWith('Inv_OrangeGlow')) return glow;
          if (matName.startsWith('Inv_WhiteHot')) return _coreMat215;
          return orig;
        },
      );
      if (part != null) {
        if (heavy) part.scale = vm.Vector3.all(1.12);
        root.add(part);
        return root;
      }
    }
    final root = Node(name: 'vfx_hand_cannon');
    final body = Node();
    if (heavy) {
      body.scale = vm.Vector3.all(1.18);
    }
    root.add(body);

    final housingMat = heavy
        ? _satinArmor(
            _mixColor(const Color(0xFF1F74EE), accent, 0.24),
            metallic: 0.28,
            roughness: 0.20,
            clearcoat: 0.76,
          )
        : _cobaltMat;
    final glow = _cachedEmissive(accent, intensity: 1.65);

    // 1. Crisp chamfered forearm cuff collar matching the Navi's gauntlets
    _addForearmCuff(
      body,
      primaryMat: heavy ? _pearlMat : _cobaltMat,
      trimMat: heavy ? _goldMat : _skyCyanMat,
    );

    // 2. Inner anodized cyber-navy mechanical barrel core (recessed beneath shrouds)
    body.add(Node(mesh: Mesh(_cannonCoreGeo, _navyMat)));

    // 3. Layered upper & lower compound-curved glossy armor shrouds
    for (final shroudAngle in [0.0, math.pi]) {
      body.add(
        Node(mesh: Mesh(_cannonShroudGeo, housingMat))
          ..position = vm.Vector3(0, -0.378, 0)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), shroudAngle),
      );
    }

    // 4. Recessed glowing lateral plasma chambers + machined titanium vent louvers (±X)
    for (final side in [-1.0, 1.0]) {
      body.add(
        Node(mesh: Mesh(_cannonVentBarGeo, glow))
          ..position = vm.Vector3(side * 0.138, -0.365, 0),
      );
      body.add(
        Node(mesh: Mesh(_cannonVentCoreGeo, _coreMat215))
          ..position = vm.Vector3(side * 0.145, -0.365, 0),
      );
      for (final ventY in [-0.285, -0.365, -0.445]) {
        body.add(
          Node(mesh: Mesh(_cannonVentLouverGeo, _titaniumMat))
            ..position = vm.Vector3(side * 0.148, ventY, 0)
            ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), side * 0.22),
        );
      }
    }

    // 5. Sleek dorsal targeting rail & optical sight hood (+Z)
    body.add(
      Node(mesh: Mesh(_cannonDorsalRailGeo, _pearlMat))
        ..position = vm.Vector3(0, -0.355, 0.156),
    );
    body.add(
      Node(mesh: Mesh(_cannonSightHoodGeo, _titaniumMat))
        ..position = vm.Vector3(0, -0.525, 0.140),
    );
    body.add(
      Node(mesh: Mesh(_unitSphere10Geo, glow))
        ..position = vm.Vector3(0, -0.550, 0.146)
        ..scale = vm.Vector3(0.0165, 0.00825, 0.012),
    );

    // 6. Contrasting stepped muzzle brake collar + brushed-titanium inner bore sleeve
    body.add(Node(mesh: Mesh(_cannonMuzzleOuterGeo, heavy ? _goldMat : _pearlMat)));
    body.add(Node(mesh: Mesh(_cannonMuzzleInnerGeo, _titaniumMat)));
    body.add(Node(mesh: Mesh(_cannonBoreThroatGeo, _navyMat)));

    // 7. Bright glowing barrel plasma core (halo-free bore glow + white-hot center)
    body.add(
      Node(mesh: Mesh(_unitSphere14Geo, glow))
        ..position = vm.Vector3(0, -0.700, 0)
        ..scale = vm.Vector3(0.080, 0.040, 0.080),
    );
    body.add(
      Node(mesh: Mesh(_unitSphere10Geo, _coreMat215))
        ..position = vm.Vector3(0, -0.714, 0)
        ..scale = vm.Vector3(0.054, 0.029, 0.054),
    );

    // 8. Heavy HiCannon upgrade: dual swept barrel fins, twin segmented plasma
    //    charge coils & sleek underslung stabilizer vane
    if (heavy) {
      for (final side in [-1.0, 1.0]) {
        body.add(
          Node(mesh: Mesh(_cannonHeavyFinGeo, _goldMat))
            ..position = vm.Vector3(side * 0.172, -0.22, 0)
            ..rotation = vm.Quaternion.euler(side * math.pi / 2, math.pi, 0),
        );
        body.add(
          Node(mesh: Mesh(_cannonHeavyRibGeo, _pearlMat))
            ..position = vm.Vector3(side * 0.166, -0.25, 0)
            ..rotation = vm.Quaternion.euler(side * math.pi / 2, math.pi, 0),
        );

        final coilX = side * 0.118;
        const coilZ = 0.108;
        body.add(
          Node(mesh: Mesh(_cannonCoilGeo, glow))
            ..position = vm.Vector3(coilX, 0, coilZ),
        );
        body.add(
          Node(mesh: Mesh(_unitCylinder12Geo, _coreMat215))
            ..position = vm.Vector3(coilX, -0.405, coilZ + 0.015)
            ..scale = vm.Vector3(0.016, 0.26, 0.016),
        );
        for (final bandY in [-0.335, -0.405, -0.475]) {
          body.add(
            Node(mesh: Mesh(_cannonCoilBandGeo, _titaniumMat))
              ..position = vm.Vector3(coilX, bandY, coilZ),
          );
        }
        for (final capY in [-0.250, -0.560]) {
          body.add(
            Node(mesh: Mesh(_cannonCoilCapGeo, _pearlMat))
              ..position = vm.Vector3(coilX, capY, coilZ),
          );
        }
      }

      body.add(
        Node(mesh: Mesh(_cannonLowerVaneGeo, _titaniumMat))
          ..position = vm.Vector3(0, -0.28, -0.155)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi),
      );
    }

    return root;
  }

  /// Sleek cuffed wrist-mounted Battle Network Cyber Sword hilt with machined
  /// emitter housing, compact forward-swept handguard, metallic root projector
  /// spine, and tri-layer razor-sharp stylized anime Cyber Katana blade!
  static Node buildArmSwordOverlay(Color accent, {double length = 1.05}) {
    if (NaviModelAssets.hasAsset('Vfx_ArmSword')) {
      final outerBladeMat = _cachedEmissive(accent, intensity: 1.50, alpha: 0.62);
      final midBladeMat = _cachedEmissive(
        _mixColor(accent, Colors.white, 0.32),
        intensity: 1.78,
        alpha: 0.88,
      );
      final root = Node(name: 'vfx_hand_sword');
      final part = NaviModelAssets.clonePart(
        'Vfx_ArmSword',
        reskin: (matName, orig) {
          if (matName.startsWith('Inv_CyanAura')) return outerBladeMat;
          if (matName.startsWith('Inv_CyanGlow')) return midBladeMat;
          if (matName.startsWith('Inv_WhiteHot')) return _coreMat215;
          return orig;
        },
      );
      if (part != null) {
        final lenScale = (length / 1.05).clamp(0.75, 1.35);
        part.scale = vm.Vector3(1.0, lenScale, 1.0);
        root.add(part);
        return root;
      }
    }
    final root = Node(name: 'vfx_hand_sword');
    final outerBladeMat = _cachedEmissive(accent, intensity: 1.50, alpha: 0.62);
    final midBladeMat = _cachedEmissive(
      _mixColor(accent, Colors.white, 0.32),
      intensity: 1.78,
      alpha: 0.88,
    );
    final gemMat = _cachedEmissive(accent, intensity: 1.70);

    // 1. Crisp chamfered forearm cuff collar
    _addForearmCuff(
      root,
      primaryMat: _cobaltMat,
      trimMat: _goldMat,
    );

    // 2. Layered wrist emitter sleeve
    root.add(Node(mesh: Mesh(_swordSleeveCoreGeo, _navyMat)));
    for (final zAngle in [0.0, math.pi]) {
      root.add(
        Node(mesh: Mesh(_swordSleeveShellGeo, _pearlMat))
          ..position = vm.Vector3(0, -0.208, 0)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), zAngle),
      );
    }
    for (final side in [-1.0, 1.0]) {
      root.add(
        Node(mesh: Mesh(_swordConduitGeo, gemMat))
          ..position = vm.Vector3(side * 0.118, -0.208, 0.0),
      );
      for (final ribY in [-0.184, -0.232]) {
        root.add(
          Node(mesh: Mesh(_swordRibGeo, _titaniumMat))
            ..position = vm.Vector3(side * 0.122, ribY, 0.0),
        );
      }
    }

    // 3. Compact forward-swept Cyber Katana crossguard
    root.add(Node(mesh: Mesh(_swordGuardGeo, _goldMat)));
    for (final zDir in [-1.0, 1.0]) {
      root.add(
        Node(mesh: Mesh(zDir > 0 ? _swordGuardFinPosGeo : _swordGuardFinNegGeo, _pearlMat))
          ..position = vm.Vector3(0, -0.288, zDir * 0.122)
          ..rotation = vm.Quaternion.axisAngle(
            vm.Vector3(1, 0, 0),
            zDir > 0 ? math.pi * 0.84 : -math.pi * 0.84,
          ),
      );
      root.add(
        Node(mesh: Mesh(_unitSphere10Geo, gemMat))
          ..position = vm.Vector3(0, -0.282, zDir * 0.165)
          ..scale = vm.Vector3(0.0221, 0.0291, 0.0109),
      );
      root.add(
        Node(mesh: Mesh(_unitSphere10Geo, _coreMat215))
          ..position = vm.Vector3(0, -0.282, zDir * 0.172)
          ..scale = vm.Vector3(0.0098, 0.0136, 0.0046),
      );
    }

    // Forward-angled Cyber Katana blade pivot so blade aims cleanly along strike
    final bladeLen = (length * 0.72).clamp(0.68, 1.08);
    final bladeKey = (bladeLen * 100).round();
    final blades = _katanaBladeCache.putIfAbsent(
      bladeKey,
      () => (
        outer: _cyberKatanaBladeGeo(length: bladeLen, chord: 0.155, thickness: 0.042),
        mid: _cyberKatanaBladeGeo(length: bladeLen * 0.98, chord: 0.112, thickness: 0.026),
        core: _cyberKatanaBladeGeo(length: bladeLen * 0.95, chord: 0.062, thickness: 0.015),
      ),
    );

    final bladePivot = Node(name: 'vfx_sword_blade')
      ..position = vm.Vector3(0, -0.304, 0.020)
      ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi - 0.42);
    root.add(bladePivot);

    bladePivot.add(
      Node(mesh: Mesh(_swordApertureGeo, _titaniumMat))
        ..position = vm.Vector3(0, 0.008, 0),
    );
    bladePivot.add(Node(mesh: Mesh(_swordSpineGeo, _titaniumMat)));
    bladePivot.add(Node(mesh: Mesh(_swordFlareGeo, _coreMat215)));
    bladePivot.add(Node(mesh: Mesh(blades.outer, outerBladeMat)));
    bladePivot.add(Node(mesh: Mesh(blades.mid, midBladeMat)));
    bladePivot.add(Node(mesh: Mesh(blades.core, _coreMat215)));

    return root;
  }

  /// Sleek cuffed Prism/Laser Cannon accelerator emitter with layered glossy
  /// housing, brushed-titanium capacitor core, smooth sculpted twin focusing
  /// prongs + micro-vanes, and radiant white-hot focal crystal at barrel tip
  /// (zero floating halo torus rings).
  static Node buildArmLaserEmitterOverlay(Color accent) {
    if (NaviModelAssets.hasAsset('Vfx_ArmLaserEmitter')) {
      final glow = _cachedEmissive(accent, intensity: 1.70);
      final auraMat = _cachedEmissive(accent, intensity: 1.55, alpha: 0.54);
      final root = Node(name: 'vfx_hand_laser');
      final part = NaviModelAssets.clonePart(
        'Vfx_ArmLaserEmitter',
        reskin: (matName, orig) {
          if (matName.startsWith('Inv_MagentaGlow')) return glow;
          if (matName.startsWith('Inv_MagentaAura')) return auraMat;
          if (matName.startsWith('Inv_WhiteHot')) return _coreMat225;
          return orig;
        },
      );
      if (part != null) {
        root.add(part);
        return root;
      }
    }
    final root = Node(name: 'vfx_hand_laser');
    final glow = _cachedEmissive(accent, intensity: 1.70);
    final auraMat = _cachedEmissive(accent, intensity: 1.55, alpha: 0.54);

    // 1. Crisp chamfered forearm cuff collar
    _addForearmCuff(
      root,
      primaryMat: _cobaltMat,
      trimMat: _pearlMat,
    );

    // 2. Inner brushed-titanium capacitor barrel + layered glossy pearl shrouds
    root.add(Node(mesh: Mesh(_laserCoreGeo, _titaniumMat)));
    for (final shroudAngle in [0.0, math.pi]) {
      root.add(
        Node(mesh: Mesh(_laserShroudGeo, _pearlMat))
          ..position = vm.Vector3(0, -0.300, 0)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), shroudAngle),
      );
    }
    root.add(Node(mesh: Mesh(_laserCollarGeo, _goldMat)));

    // Recessed navy & glowing accent energy channels + dorsal/ventral micro-vanes
    for (final zSide in [-1.0, 1.0]) {
      root.add(
        Node(mesh: Mesh(_laserChannelBezelGeo, _navyMat))
          ..position = vm.Vector3(0, -0.295, zSide * 0.142),
      );
      root.add(
        Node(mesh: Mesh(_laserChannelGlowGeo, glow))
          ..position = vm.Vector3(0, -0.295, zSide * 0.151),
      );
      root.add(
        Node(mesh: Mesh(_laserMicroVaneGeo, _titaniumMat))
          ..position = vm.Vector3(0, -0.445, zSide * 0.112)
          ..rotation = vm.Quaternion.euler(zSide > 0 ? 0.0 : math.pi, math.pi, 0),
      );
    }

    // 3. Smooth sculpted twin primary focusing prongs (±X) cradling focal crystal
    for (final side in [-1.0, 1.0]) {
      root.add(
        Node(mesh: Mesh(side > 0 ? _laserProngPosGeo : _laserProngNegGeo, _cobaltMat)),
      );
      root.add(
        Node(mesh: Mesh(_laserInnerRailGeo, glow))
          ..position = vm.Vector3(side * 0.098, -0.552, 0)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), side * 0.15),
      );
      root.add(
        Node(mesh: Mesh(_laserOuterFinGeo, _goldMat))
          ..position = vm.Vector3(side * 0.148, -0.520, 0)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), side * 0.14),
      );
      root.add(
        Node(mesh: Mesh(_unitCylinder12Geo, _coreMat225))
          ..position = vm.Vector3(side * 0.068, -0.585, 0)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), math.pi / 2)
          ..scale = vm.Vector3(0.010, 0.075, 0.010),
      );
    }

    // 4. Radiant white-hot faceted focal crystal + tight prism aura
    root.add(Node(mesh: Mesh(_laserCrystalCoreGeo, _coreMat225)));
    root.add(Node(mesh: Mesh(_laserCrystalAuraGeo, auraMat)));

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
    final matKey = Object.hash(accentColor.toARGB32(), whiteHot);
    final outerMat = _bubbleOuterMatCache.putIfAbsent(matKey, () {
      final outerColor = whiteHot
          ? const Color(0xFFE8FAFF)
          : _mixColor(accentColor, Colors.white, 0.18);
      return PhysicallyBasedMaterial()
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
        ..clearcoat = kIsWeb ? 0.0 : 0.90
        ..clearcoatRoughness = 0.07
        ..alphaMode = AlphaMode.blend;
    });
    final coreMat = whiteHot ? _bubbleCoreHotMat : _bubbleCoreMat;

    if (NaviModelAssets.hasAsset('Vfx_DeletionBubble')) {
      final part = NaviModelAssets.clonePart(
        'Vfx_DeletionBubble',
        flipZForward: false,
        reskin: (matName, orig) {
          if (matName.startsWith('Inv_CyanAura')) return outerMat;
          if (matName.startsWith('Inv_WhiteHot')) return coreMat;
          return orig;
        },
      );
      if (part != null) {
        part.scale = vm.Vector3.all(radius);
        root.add(part);
        return root;
      }
    }

    root.add(
      Node(mesh: Mesh(_unitSphere14Geo, outerMat))
        ..scale = vm.Vector3.all(radius),
    );
    root.add(
      Node(mesh: Mesh(_unitSphere10Geo, coreMat))
        ..position = vm.Vector3(0, radius * 0.10, -radius * 0.08)
        ..scale = vm.Vector3.all(radius * (whiteHot ? 0.54 : 0.44)),
    );
    root.add(
      Node(mesh: Mesh(_unitSphere10Geo, coreMat))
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
    if (overdrive) {
      body.scale = vm.Vector3.all(1.16);
    }

    final coreMat = isHeavy ? _coreMat225 : _coreMat200;
    final shellMat = _cachedEmissive(
      color,
      intensity: isHeavy ? 1.65 : 1.35,
      alpha: isHeavy ? 0.56 : 0.64,
    );

    final blenderName = isHeavy ? 'Vfx_ChargedBuster' : 'Vfx_BusterShot';
    if (NaviModelAssets.hasAsset(blenderName)) {
      final part = NaviModelAssets.clonePart(
        blenderName,
        flipZForward: false,
        reskin: (matName, orig) {
          if (matName.startsWith('Inv_CyanAura') || matName.startsWith('Inv_GoldGlow')) {
            return shellMat;
          }
          if (matName.startsWith('Inv_WhiteHot')) return coreMat;
          return orig;
        },
      );
      if (part != null) {
        body.add(part);
        return root;
      }
    }

    if (!isHeavy) {
      body.add(Node(mesh: Mesh(_tapShellGeo, shellMat)));
      body.add(Node(mesh: Mesh(_tapCoreGeo, coreMat)));
      return root;
    }

    final finMat = _cachedEmissive(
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
    final outerMat = _cachedEmissive(color, intensity: 1.60, alpha: 0.66);

    if (NaviModelAssets.hasAsset('Vfx_TileImpactFlare')) {
      final part = NaviModelAssets.clonePart(
        'Vfx_TileImpactFlare',
        flipZForward: false,
        reskin: (matName, orig) {
          if (matName.startsWith('Inv_CyanGlow')) return outerMat;
          if (matName.startsWith('Inv_WhiteHot')) return _coreMatFade92;
          return orig;
        },
      );
      if (part != null) {
        part.scale = vm.Vector3.all(1.38);
        root.add(part);
        return root;
      }
    }

    const halfSpan = 0.54;
    for (final side in [-1.0, 1.0]) {
      root.add(
        Node(mesh: Mesh(_tileFrameHGeo, outerMat))
          ..position = vm.Vector3(0, 0.04, side * halfSpan),
      );
      root.add(
        Node(mesh: Mesh(_tileFrameVGeo, outerMat))
          ..position = vm.Vector3(side * halfSpan, 0.04, 0),
      );
    }

    for (final rotY in [math.pi / 4, -math.pi / 4]) {
      root.add(
        Node(mesh: Mesh(_tileCrossGeo, _coreMatFade92))
          ..position = vm.Vector3(0, 0.06, 0)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), rotY),
      );
    }

    const streakSpecs = [
      (x: -0.32, z: -0.26, h: 0.72, r: 0.026),
      (x: 0.30, z: 0.24, h: 0.86, r: 0.028),
      (x: -0.24, z: 0.32, h: 0.62, r: 0.024),
      (x: 0.28, z: -0.30, h: 0.78, r: 0.026),
    ];
    for (final st in streakSpecs) {
      root.add(
        Node(mesh: Mesh(_tileUnitStreakGeo, outerMat))
          ..position = vm.Vector3(st.x, 0, st.z)
          ..scale = vm.Vector3(st.r, st.h, st.r),
      );
      root.add(
        Node(mesh: Mesh(_tileUnitStreakGeo, _coreMatFade92))
          ..position = vm.Vector3(st.x, 0.02, st.z)
          ..scale = vm.Vector3(st.r * 0.48, st.h * 0.86, st.r * 0.48),
      );
    }

    return root;
  }

  /// High-impact glossy Battle Network Cannon / HiCannon shell with two-tone
  /// machined warhead, plasma-tipped gold nose cone, glowing drive collar,
  /// swept stabilizer fins with luminous edges, and tri-layer Mach thruster!
  static Node buildCannonShell(Color accent, {bool heavy = false, required double dir}) {
    final root = Node(name: 'vfx_cannon_shell');

    final bodyMat = heavy ? _pearlMat : _cobaltMat;
    final glowMat = _cachedEmissive(accent, intensity: 1.70);
    final tailOuterMat = _cachedEmissive(
      heavy ? const Color(0xFFFF6D00) : accent,
      intensity: 1.50,
      alpha: 0.64,
    );
    final tailMidMat = _cachedEmissive(
      heavy ? const Color(0xFFFFEA00) : _mixColor(accent, Colors.white, 0.35),
      intensity: 1.75,
      alpha: 0.86,
    );

    final body = Node()
      ..rotation = vm.Quaternion.axisAngle(
        vm.Vector3(0, 0, 1),
        dir > 0 ? -math.pi / 2 : math.pi / 2,
      );
    if (heavy) {
      body.scale = vm.Vector3.all(1.28);
    }
    root.add(body);

    final blenderShell = heavy ? 'Vfx_HiCannonShell' : 'Vfx_CannonShell';
    if (NaviModelAssets.hasAsset(blenderShell)) {
      final part = NaviModelAssets.clonePart(
        blenderShell,
        flipZForward: false,
        reskin: (matName, orig) {
          if (matName.startsWith('Inv_OrangeGlow')) return glowMat;
          if (matName.startsWith('Inv_OrangeAura')) return tailOuterMat;
          return orig;
        },
      );
      if (part != null) {
        body.add(part);
        return root;
      }
    }

    body.add(Node(mesh: Mesh(_shellSkirtGeo, _titaniumMat)));
    body.add(Node(mesh: Mesh(_shellBodyGeo, bodyMat)));
    body.add(Node(mesh: Mesh(_shellNoseGeo, _goldMat)));
    body.add(
      Node(mesh: Mesh(_unitSphere10Geo, _coreMat215))
        ..position = vm.Vector3(0, 0.365, 0)
        ..scale = vm.Vector3(0.034, 0.049, 0.034),
    );
    body.add(Node(mesh: Mesh(_shellNavyCollarGeo, _navyMat)));
    body.add(Node(mesh: Mesh(_shellGlowCollarGeo, glowMat)));

    final finGeo = heavy ? _shellFinHeavyGeo : _shellFinStdGeo;
    final finGlowGeo = heavy ? _shellFinGlowHeavyGeo : _shellFinGlowStdGeo;
    final finMat = heavy ? _goldMat : _skyCyanMat;
    for (var i = 0; i < 4; i++) {
      final angle = i * math.pi / 2 + math.pi / 4;
      final sinA = math.sin(angle);
      final cosA = math.cos(angle);
      body.add(
        Node(mesh: Mesh(finGeo, finMat))
          ..position = vm.Vector3(sinA * 0.112, -0.10, cosA * 0.112)
          ..rotation = vm.Quaternion.euler(angle, math.pi / 2, 0),
      );
      body.add(
        Node(mesh: Mesh(finGlowGeo, glowMat))
          ..position = vm.Vector3(sinA * 0.118, -0.145, cosA * 0.118)
          ..rotation = vm.Quaternion.euler(angle, math.pi / 2, 0),
      );
    }

    body.add(Node(mesh: Mesh(_shellTailOuterGeo, tailOuterMat)));
    body.add(Node(mesh: Mesh(_shellTailMidGeo, tailMidMat)));
    body.add(Node(mesh: Mesh(_shellTailCoreGeo, _coreMat215)));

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
    final outerMat = _cachedEmissive(color, intensity: 1.50, alpha: 0.56);
    final midMat = _cachedEmissive(
      _mixColor(color, Colors.white, 0.36),
      intensity: 1.78,
      alpha: 0.86,
    );

    final yaw = dir > 0 ? math.pi / 2 : -math.pi / 2;

    if (NaviModelAssets.hasAsset('Vfx_SlashCrescent')) {
      final part = NaviModelAssets.clonePart(
        'Vfx_SlashCrescent',
        reskin: (matName, orig) {
          if (matName.startsWith('Inv_CyanAura')) return outerMat;
          if (matName.startsWith('Inv_WhiteHot')) return _coreMatFade98;
          return orig;
        },
      );
      if (part != null) {
        final wrap = Node()
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), yaw)
          ..scale = vm.Vector3.all(scale * (cross ? 1.85 : 1.55));
        wrap.add(part);
        root.add(wrap);
        return root;
      }
    }

    void addLayeredArc(double roll, double arcScale) {
      final arcNode = Node()
        ..rotation = vm.Quaternion.euler(yaw, 0, roll)
        ..scale = vm.Vector3.all(arcScale);
      arcNode.add(Node(mesh: Mesh(_crescentOuterGeo, outerMat)));
      arcNode.add(Node(mesh: Mesh(_crescentMidGeo, midMat)));
      arcNode.add(Node(mesh: Mesh(_crescentCoreGeo, _coreMatFade98)));
      root.add(arcNode);
    }

    addLayeredArc(0.18, scale);
    if (cross) {
      addLayeredArc(-0.56, scale * 1.06);
    }

    return root;
  }

  /// Dramatic multi-layered anime FireTower inferno pillar with 4 spiraling
  /// sculpted flame licks, molten golden-amber mid vortex, blazing white-gold
  /// core spire, and radiant caldera base!
  static Node buildFireTower() {
    final root = Node(name: 'vfx_fire_tower');
    if (NaviModelAssets.hasAsset('Vfx_FireTower')) {
      final part = NaviModelAssets.clonePart('Vfx_FireTower', flipZForward: false);
      if (part != null) {
        part.scale = vm.Vector3.all(1.32);
        root.add(part);
        return root;
      }
    }
    root.add(Node(mesh: Mesh(_fireOuterGeo, _fireOuterMat)));
    root.add(Node(mesh: Mesh(_fireMidGeo, _fireMidMat)));
    root.add(Node(mesh: Mesh(_fireCoreGeo, _fireHotMat)));

    for (var i = 0; i < 4; i++) {
      final a = i * (math.pi / 2);
      final r = 0.44 - i * 0.038;
      final y = 0.18 + i * 0.32;
      root.add(
        Node(mesh: Mesh(_fireTongueGeo, i.isEven ? _fireMidMat : _fireOuterMat))
          ..position = vm.Vector3(math.cos(a) * r, y, math.sin(a) * r)
          ..rotation = vm.Quaternion.euler(a + 0.52, 0.30, -0.24),
      );
    }

    root.add(Node(mesh: Mesh(_fireBaseGeo, _fireMidMat)));
    return root;
  }

  /// Luminous curling anime AquaWave tidal surge with translucent turquoise
  /// wave tube, deep sapphire surging keel, glowing inner refraction ribbon,
  /// sculpted white sea-foam crest & dynamic forward spray wings!
  static Node buildAquaWave({required double dir}) {
    final root = Node(name: 'vfx_aqua_wave');
    final waveGroup = Node()
      ..rotation = vm.Quaternion.axisAngle(
        vm.Vector3(0, 1, 0),
        dir > 0 ? math.pi / 2 : -math.pi / 2,
      );
    root.add(waveGroup);

    if (NaviModelAssets.hasAsset('Vfx_AquaWave')) {
      final part = NaviModelAssets.clonePart('Vfx_AquaWave');
      if (part != null) {
        part.scale = vm.Vector3.all(1.28);
        waveGroup.add(part);
        return root;
      }
    }

    waveGroup.add(Node(mesh: Mesh(_waveArchGeo, _waterMat)));
    waveGroup.add(Node(mesh: Mesh(_waveKeelGeo, _deepWaterMat)));
    waveGroup.add(
      Node(mesh: Mesh(_waveRefractGeo, _waterHighlightMat))
        ..position = vm.Vector3(0, 0.88, 0.28),
    );
    waveGroup.add(
      Node(mesh: Mesh(_waveFoamLipGeo, _foamMat))
        ..position = vm.Vector3(0, 1.10, 0.40),
    );
    for (final xOff in [-0.42, -0.21, 0.0, 0.21, 0.42]) {
      waveGroup.add(
        Node(mesh: Mesh(xOff == 0.0 ? _waveSprayCenterGeo : _waveSpraySideGeo, _foamMat))
          ..position = vm.Vector3(xOff, 1.08, 0.44)
          ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), 1.88),
      );
    }
    for (final side in [-1.0, 1.0]) {
      waveGroup.add(
        Node(mesh: Mesh(_waveWakeGeo, _waterHighlightMat))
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
    if (NaviModelAssets.hasAsset('Vfx_AirHocDisc')) {
      final part = NaviModelAssets.clonePart('Vfx_AirHocDisc', flipZForward: false);
      if (part != null) {
        part.scale = vm.Vector3.all(1.38);
        root.add(part);
        return root;
      }
    }
    root.add(Node(mesh: Mesh(_airHocBodyGeo, _cobaltMat)));
    root.add(Node(mesh: Mesh(_airHocDeckGeo, _pearlMat)));
    root.add(Node(mesh: Mesh(_airHocHubGeo, _titaniumMat)));
    root.add(Node(mesh: Mesh(_airHocWellGeo, _navyMat)));
    root.add(Node(mesh: Mesh(_airHocRimGeo, _airHocRimMat)));
    root.add(
      Node(mesh: Mesh(_unitSphere14Geo, _coreMat200))
        ..position = vm.Vector3(0, 0.098, 0)
        ..scale = vm.Vector3(0.115, 0.051, 0.115),
    );
    for (var i = 0; i < 4; i++) {
      final a = i * math.pi / 2;
      root.add(
        Node(mesh: Mesh(_airHocVaneGeo, _airHocCyanMat))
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
    final outer = _cachedEmissive(color, intensity: 1.65, alpha: 0.58);

    if (NaviModelAssets.hasAsset('Vfx_LightningBolt')) {
      final part = NaviModelAssets.clonePart(
        'Vfx_LightningBolt',
        flipZForward: false,
        reskin: (matName, orig) {
          if (matName.startsWith('Inv_ElecYellow')) return outer;
          if (matName.startsWith('Inv_WhiteHot')) return _coreMat235;
          return orig;
        },
      );
      if (part != null) {
        part.scale = vm.Vector3(1.5, 2.35, 1.5);
        root.add(part);
        return root;
      }
    }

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
      final segLen = len + outerRadius * 1.15;
      final geo = taperToTip ? _boltTipPrismGeo : _boltUnitPrismGeo;

      root.add(
        Node(mesh: Mesh(geo, outer))
          ..position = mid
          ..rotation = rot
          ..scale = vm.Vector3(outerRadius, segLen, outerRadius),
      );
      root.add(
        Node(mesh: Mesh(geo, _coreMat235))
          ..position = mid
          ..rotation = rot
          ..scale = vm.Vector3(coreRadius, segLen * 1.01, coreRadius),
      );
    }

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
      if (i > 0) {
        root.add(
          Node(mesh: Mesh(_unitSphere10Geo, outer))
            ..position = mainPath[i]
            ..scale = vm.Vector3.all(rOuter * 0.92),
        );
        root.add(
          Node(mesh: Mesh(_unitSphere10Geo, _coreMat235))
            ..position = mainPath[i]
            ..scale = vm.Vector3.all(rCore * 1.15),
        );
      }
    }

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

    final strikeOrigin = mainPath.last;
    root.add(
      Node(mesh: Mesh(_unitSphere10Geo, _coreMat235))
        ..position = strikeOrigin + vm.Vector3(0, 0.04, 0)
        ..scale = vm.Vector3.all(0.12),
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
    if (NaviModelAssets.hasAsset('Vfx_WoodTornado')) {
      final part = NaviModelAssets.clonePart('Vfx_WoodTornado', flipZForward: false);
      if (part != null) {
        part.scale = vm.Vector3.all(1.38);
        root.add(part);
        return root;
      }
    }
    root.add(Node(mesh: Mesh(_tornadoOuterGeo, _tornadoOuterMat)));
    root.add(Node(mesh: Mesh(_tornadoInnerGeo, _tornadoInnerMat)));

    for (var i = 0; i < 8; i++) {
      final a = i * (math.pi / 4);
      final r = 0.23 + i * 0.064;
      final y = 0.22 + i * 0.27;
      root.add(
        Node(mesh: Mesh(_tornadoLeafGeo, i.isEven ? _limeLeafMat : _emeraldLeafMat))
          ..position = vm.Vector3(math.cos(a) * r, y, math.sin(a) * r)
          ..rotation = vm.Quaternion.euler(a, 0.55, 1.15),
      );
    }

    const ribbonSpecs = [
      (y: 0.42, yaw: 0.0, tilt: 0.22),
      (y: 1.12, yaw: 2.1, tilt: -0.20),
      (y: 1.84, yaw: 4.2, tilt: 0.18),
    ];
    for (var i = 0; i < ribbonSpecs.length; i++) {
      final s = ribbonSpecs[i];
      root.add(
        Node(mesh: Mesh(_tornadoRibbonGeos[i], _tornadoRibbonMat))
          ..position = vm.Vector3(0, s.y, 0)
          ..rotation = vm.Quaternion.euler(s.yaw, s.tilt, -s.tilt),
      );
    }

    return root;
  }

  /// Lobbed tactical Battle Network crimson-and-gold CrackerBomb cluster charge
  /// with brushed-titanium lock band, recessed navy emitter sockets, and
  /// blazing amber-gold detonator lenses!
  static Node buildCrackerBomb() {
    final root = Node(name: 'vfx_cracker_bomb');
    if (NaviModelAssets.hasAsset('Vfx_CrackerBomb')) {
      final part = NaviModelAssets.clonePart('Vfx_CrackerBomb', flipZForward: false);
      if (part != null) {
        part.scale = vm.Vector3.all(1.12);
        root.add(part);
        return root;
      }
    }
    root.add(
      Node(mesh: Mesh(_unitSphere14Geo, _bombCrimsonMat))
        ..scale = vm.Vector3.all(0.255),
    );
    root.add(Node(mesh: Mesh(_bombBandEqGeo, _titaniumMat)));
    root.add(
      Node(mesh: Mesh(_bombBandMerGeo, _goldMat))
        ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi / 2),
    );
    root.add(Node(mesh: Mesh(_bombCollarGeo, _goldMat)));
    root.add(
      Node(mesh: Mesh(_unitSphere10Geo, _coreMat215))
        ..position = vm.Vector3(0, 0.312, 0)
        ..scale = vm.Vector3.all(0.070),
    );
    for (var i = 0; i < 4; i++) {
      final a = i * math.pi / 2 + math.pi / 4;
      final cx = math.cos(a);
      final cz = math.sin(a);
      root.add(
        Node(mesh: Mesh(_unitSphere10Geo, _navyMat))
          ..position = vm.Vector3(cx * 0.215, 0, cz * 0.215)
          ..scale = vm.Vector3.all(0.072),
      );
      root.add(
        Node(mesh: Mesh(_unitSphere10Geo, _bombAmberMat))
          ..position = vm.Vector3(cx * 0.236, 0, cz * 0.236)
          ..scale = vm.Vector3.all(0.056),
      );
    }
    return root;
  }

  /// Falling blazing Orbital Meteor with stylized deep-indigo faceted core,
  /// incandescent bow-shock dome, glowing plasma shock-fins peeling back off
  /// the nose, and tri-layer reentry comet tail!
  static Node buildMeteor() {
    final root = Node(name: 'vfx_meteor');
    if (NaviModelAssets.hasAsset('Vfx_Meteor')) {
      final part = NaviModelAssets.clonePart('Vfx_Meteor', flipZForward: false);
      if (part != null) {
        part.scale = vm.Vector3.all(1.35);
        root.add(part);
        return root;
      }
    }
    root.add(Node(mesh: Mesh(_meteorRockGeo, _meteorShellMat)));
    root.add(
      Node(mesh: Mesh(_unitSphere14Geo, _coreMat215))
        ..position = vm.Vector3(0, -0.20, 0)
        ..scale = vm.Vector3(0.30, 0.20, 0.30),
    );
    for (var i = 0; i < 4; i++) {
      final a = i * math.pi / 2 + math.pi / 4;
      root.add(
        Node(mesh: Mesh(_meteorShockFinGeo, _meteorGoldTailMat))
          ..position = vm.Vector3(math.sin(a) * 0.28, -0.04, math.cos(a) * 0.28)
          ..rotation = vm.Quaternion.euler(a, 0.24, 0),
      );
    }
    root.add(Node(mesh: Mesh(_meteorTailOuterGeo, _meteorMagmaMat)));
    root.add(Node(mesh: Mesh(_meteorTailMidGeo, _meteorGoldTailMat)));
    root.add(Node(mesh: Mesh(_meteorTailCoreGeo, _coreMat215)));
    return root;
  }

  /// Multi-layered NeoLaser hyper-beam (soft outer plasma aura + vivid energy
  /// sheath + blazing white-hot inner core + longitudinal muzzle shock fins +
  /// emitter-origin discharge bulb; zero floating halo torus rings).
  static Node buildNeoLaserBeam(Color color, {required double dir, double length = 7.6}) {
    final root = Node(name: 'vfx_neo_laser');
    final beamAxis = Node()
      ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), math.pi / 2);
    root.add(beamAxis);

    final auraMat = _cachedEmissive(color, intensity: 1.40, alpha: 0.34);
    final sheathMat = _cachedEmissive(
      _mixColor(color, Colors.white, 0.24),
      intensity: 1.68,
      alpha: 0.78,
    );

    if (NaviModelAssets.hasAsset('Vfx_NeoLaserBeam')) {
      final part = NaviModelAssets.clonePart(
        'Vfx_NeoLaserBeam',
        flipZForward: false,
        reskin: (matName, orig) {
          if (matName.startsWith('Inv_MagentaAura')) return auraMat;
          if (matName.startsWith('Inv_MagentaGlow')) return sheathMat;
          if (matName.startsWith('Inv_WhiteHot')) return _coreMat225;
          return orig;
        },
      );
      if (part != null) {
        part.scale = vm.Vector3(1.45, length / 1.15, 1.45);
        beamAxis.add(part);
        return root;
      }
    }

    beamAxis.add(
      Node(mesh: Mesh(_unitCylinder16Geo, auraMat))
        ..scale = vm.Vector3(0.36, length, 0.36),
    );
    beamAxis.add(
      Node(mesh: Mesh(_unitCylinder16Geo, sheathMat))
        ..scale = vm.Vector3(0.215, length, 0.215),
    );
    beamAxis.add(
      Node(mesh: Mesh(_unitCylinder12Geo, _coreMat225))
        ..scale = vm.Vector3(0.11, length, 0.11),
    );

    final originY = dir * (length * 0.485);
    beamAxis.add(
      Node(mesh: Mesh(_unitSphere14Geo, auraMat))
        ..position = vm.Vector3(0, originY, 0)
        ..scale = vm.Vector3(0.40, 0.552, 0.40),
    );
    beamAxis.add(
      Node(mesh: Mesh(_unitSphere10Geo, _coreMat225))
        ..position = vm.Vector3(0, originY, 0)
        ..scale = vm.Vector3(0.22, 0.326, 0.22),
    );
    final finGeo = dir > 0 ? _laserBeamFinPosGeo : _laserBeamFinNegGeo;
    for (var i = 0; i < 4; i++) {
      final a = i * math.pi / 2 + math.pi / 4;
      beamAxis.add(
        Node(mesh: Mesh(finGeo, sheathMat))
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
    final bladeMat = _cachedEmissive(color, intensity: 1.60, alpha: 0.84);

    if (NaviModelAssets.hasAsset('Vfx_AreaGrabSpear')) {
      final part = NaviModelAssets.clonePart(
        'Vfx_AreaGrabSpear',
        flipZForward: false,
        reskin: (matName, orig) {
          if (matName.startsWith('Inv_CyanGlow')) return bladeMat;
          if (matName.startsWith('Inv_WhiteHot')) return _coreMat215;
          return orig;
        },
      );
      if (part != null) {
        part.scale = vm.Vector3.all(1.38);
        root.add(part);
        return root;
      }
    }

    root.add(
      Node(mesh: Mesh(_spearPrimaryBladeGeo, bladeMat))
        ..position = vm.Vector3(0, 0.94, 0)
        ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi),
    );
    root.add(
      Node(mesh: Mesh(_spearCrossBladeGeo, bladeMat))
        ..position = vm.Vector3(0, 0.92, 0)
        ..rotation = vm.Quaternion.euler(math.pi / 2, math.pi, 0),
    );
    root.add(
      Node(mesh: Mesh(_spearCoreBladeGeo, _coreMat215))
        ..position = vm.Vector3(0, 0.90, 0)
        ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), math.pi),
    );
    root.add(Node(mesh: Mesh(_spearGoldGuardGeo, _goldMat)));
    root.add(Node(mesh: Mesh(_spearTitaniumGuardGeo, _titaniumMat)));
    root.add(Node(mesh: Mesh(_spearShaftGeo, _cobaltMat)));
    root.add(Node(mesh: Mesh(_spearGripGeo, _pearlMat)));
    root.add(Node(mesh: Mesh(_spearFinialOuterGeo, bladeMat)));
    root.add(Node(mesh: Mesh(_spearFinialCoreGeo, _coreMat215)));
    return root;
  }
}
