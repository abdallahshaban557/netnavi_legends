import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

/// A single horizontal cross-section ring for [SculptedGeometry.loft].
///
/// Local space is right-handed Y-up with `+Z` facing forward.
class LoftRing {
  const LoftRing({
    required this.y,
    required this.rx,
    double? rzFront,
    double? rzBack,
    double? rz,
    this.xOffset = 0.0,
    this.zOffset = 0.0,
    this.superellipse = 2.0,
    this.frontRidge = 0.0,
    this.backRidge = 0.0,
    this.frontCleft = 0.0,
    this.backCleft = 0.0,
    this.frontBilateral = 0.0,
    this.backBilateral = 0.0,
    this.tiltZ = 0.0,
    this.tiltX = 0.0,
    this.sidePinch = 0.0,
    this.hardEdge = false,
    this.contourFn,
  })  : rzFront = rzFront ?? rz ?? rx,
        rzBack = rzBack ?? rz ?? rx;

  final double y;
  final double rx;
  final double rzFront;
  final double rzBack;
  final double xOffset;
  final double zOffset;

  /// Controls cross-section contour:
  /// `2.0` = smooth organic ellipse, `3.0..5.0` = beveled machined armor plate,
  /// `1.3..1.7` = sharp faceted diamond/keel.
  final double superellipse;

  /// Extra forward keel/ridge protrusion along `+Z` (sternum, shin crest, brow, nose).
  final double frontRidge;

  /// Extra rear dorsal ridge protrusion along `-Z` (spine, calf ridge).
  final double backRidge;

  /// Inward vertical groove along `+Z` centerline (sternum cleft, linea alba).
  final double frontCleft;

  /// Inward vertical groove along `-Z` centerline (spinal furrow, Achilles groove).
  final double backCleft;

  /// Twin symmetrical forward muscle domes around `±40°` (pectorals, cheekbones, quads).
  final double frontBilateral;

  /// Twin symmetrical rear muscle domes around `±140°` (scapulae, glutes, calf heads).
  final double backBilateral;

  /// Slopes the ring vertically front-to-back (`+` raises front, `-` dips front).
  final double tiltZ;

  /// Slopes the ring vertically left-to-right (`+` raises +X side).
  final double tiltX;

  /// Optional lateral flattening/pinching on the flanks.
  final double sidePinch;

  /// If true, splits vertex normals at this ring to create a crisp armor seam.
  final bool hardEdge;

  /// Optional custom radial multiplier `(theta) -> scale` for detailed facial/organic sculpting.
  final double Function(double theta)? contourFn;
}

/// Procedural hard-surface & anatomical 3D mesh builders for `flutter_scene`.
///
/// Builds true contoured, beveled, asymmetric 3D meshes instead of raw
/// cylinders and boxes, with verified CCW outward winding and clean smooth
/// vs. hard-creased vertex normals.
class SculptedGeometry {
  /// Builds a closed, smoothly-contoured lofted 3D mesh from [rings] ordered
  /// from bottom (`y` lowest) to top (`y` highest).
  static MeshGeometry loft(
    List<LoftRing> rings, {
    int segments = 24,
    bool capBottom = true,
    bool capTop = true,
  }) {
    assert(rings.length >= 2);
    assert(segments >= 4);

    final positions = <double>[];
    final texCoords = <double>[];
    final indices = <int>[];

    List<vm.Vector3> sampleRing(LoftRing r) {
      final pts = <vm.Vector3>[];
      final exp = 2.0 / r.superellipse.clamp(0.6, 12.0);
      for (var j = 0; j < segments; j++) {
        final theta = (j / segments) * math.pi * 2.0;
        final s = math.sin(theta); // +X at pi/2
        final c = math.cos(theta); // +Z at 0

        final sx = s.sign * math.pow(s.abs(), exp).toDouble();
        final cz = c.sign * math.pow(c.abs(), exp).toDouble();

        final rz = c >= 0 ? r.rzFront : r.rzBack;
        final contourScale = r.contourFn != null ? r.contourFn!(theta) : 1.0;
        var x = r.xOffset + sx * r.rx * contourScale;
        var z = r.zOffset + cz * rz * contourScale;

        if (r.frontRidge != 0.0 && c > 0.0) {
          z += r.frontRidge * math.pow(c, 3.0).toDouble();
        }
        if (r.backRidge != 0.0 && c < 0.0) {
          z -= r.backRidge * math.pow(-c, 3.0).toDouble();
        }
        if (r.frontCleft != 0.0 && c > 0.0) {
          // Sharp central sternum/ab furrow along +Z
          z -= r.frontCleft * math.pow(c, 5.0).toDouble();
        }
        if (r.backCleft != 0.0 && c < 0.0) {
          // Anatomical spinal/calf furrow along -Z
          z += r.backCleft * math.pow(-c, 4.0).toDouble();
        }
        if (r.frontBilateral != 0.0 && c > 0.0) {
          // Twin symmetrical domes (pectorals, cheekbones, quads) peaking around ±42°
          final lobe = c * s * s * 2.6;
          z += r.frontBilateral * lobe;
          x += s.sign * r.frontBilateral * 0.25 * lobe;
        }
        if (r.backBilateral != 0.0 && c < 0.0) {
          // Twin rear domes (scapulae, glutes, calf heads) peaking around ±138°
          final lobe = (-c) * s * s * 2.6;
          z -= r.backBilateral * lobe;
          x += s.sign * r.backBilateral * 0.25 * lobe;
        }
        if (r.sidePinch != 0.0) {
          x *= 1.0 - r.sidePinch * (c * c);
        }
        final yPos = r.y + cz * r.tiltZ + sx * r.tiltX;
        pts.add(vm.Vector3(x, yPos, z));
      }
      return pts;
    }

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

    final sampled = [for (final r in rings) sampleRing(r)];

    // Build side wall strips, splitting vertices on hardEdge rings for sharp creases.
    List<int> addRingVerts(int ringIdx) {
      final v = ringIdx / (rings.length - 1);
      final pts = sampled[ringIdx];
      return [
        for (var j = 0; j < segments; j++) pushVert(pts[j], j / segments, v),
      ];
    }

    var prevRow = addRingVerts(0);
    for (var i = 1; i < rings.length; i++) {
      final currRow = addRingVerts(i);
      for (var j = 0; j < segments; j++) {
        final next = (j + 1) % segments;
        final a = prevRow[j];
        final b = prevRow[next];
        final c = currRow[next];
        final d = currRow[j];
        // Verified CCW outward winding for (+X = sin, +Z = cos, +Y up):
        indices
          ..add(a)
          ..add(b)
          ..add(c)
          ..add(a)
          ..add(c)
          ..add(d);
      }
      prevRow = rings[i].hardEdge && i < rings.length - 1
          ? addRingVerts(i)
          : currRow;
    }

    // Separate-vertex flat-shaded bottom cap (normal -Y)
    if (capBottom) {
      final r0 = rings.first;
      final pts = sampled.first;
      final center = pushVert(vm.Vector3(r0.xOffset, r0.y, r0.zOffset), 0.5, 0.5);
      final rim = [for (var j = 0; j < segments; j++) pushVert(pts[j], j / segments, 0.0)];
      for (var j = 0; j < segments; j++) {
        final next = (j + 1) % segments;
        indices
          ..add(center)
          ..add(rim[next])
          ..add(rim[j]);
      }
    }

    // Separate-vertex flat-shaded top cap (normal +Y)
    if (capTop) {
      final rLast = rings.last;
      final pts = sampled.last;
      final center = pushVert(vm.Vector3(rLast.xOffset, rLast.y, rLast.zOffset), 0.5, 0.5);
      final rim = [for (var j = 0; j < segments; j++) pushVert(pts[j], j / segments, 1.0)];
      for (var j = 0; j < segments; j++) {
        final next = (j + 1) % segments;
        indices
          ..add(center)
          ..add(rim[j])
          ..add(rim[next]);
      }
    }

    return MeshGeometry.fromArrays(
      positions: Float32List.fromList(positions),
      texCoords: Float32List.fromList(texCoords),
      indices: indices,
      retainCpuData: false,
    );
  }

  /// Builds a chamfered/beveled hard-surface armor plate or tapered block.
  ///
  /// Unlike [CuboidGeometry], every edge has a machined 45° bevel that catches
  /// studio specular & rim highlights like real CNC-milled armor.
  static MeshGeometry beveledPlate({
    required double width,
    required double height,
    required double depth,
    double topWidthScale = 1.0,
    double topDepthScale = 1.0,
    double topZOffset = 0.0,
    double bevel = 0.014,
    double frontCurve = 0.0,
    double superellipse = 4.2,
    int segments = 16,
  }) {
    final halfH = height * 0.5;
    final bY = math.min(math.max(bevel, 0.0005), halfH * 0.42);
    final bX = math.min(math.max(bevel, 0.0005), width * 0.25);
    final bZ = math.min(math.max(bevel, 0.0005), depth * 0.28);

    final botRx = width * 0.5;
    final botRz = depth * 0.5;
    final topRx = (width * topWidthScale) * 0.5;
    final topRz = (depth * topDepthScale) * 0.5;
    double inset(double r, double b) => math.max(r * 0.25, r - b);

    return loft(
      [
        LoftRing(
          y: -halfH,
          rx: inset(botRx, bX),
          rzFront: inset(botRz, bZ),
          rzBack: inset(botRz, bZ),
          superellipse: superellipse,
          frontRidge: frontCurve * 0.65,
        ),
        LoftRing(
          y: -halfH + bY,
          rx: botRx,
          rzFront: botRz,
          rzBack: botRz,
          superellipse: superellipse,
          frontRidge: frontCurve,
        ),
        LoftRing(
          y: halfH - bY,
          rx: topRx,
          rzFront: topRz,
          rzBack: topRz,
          zOffset: topZOffset,
          superellipse: superellipse,
          frontRidge: frontCurve,
        ),
        LoftRing(
          y: halfH,
          rx: inset(topRx, bX),
          rzFront: inset(topRz, bZ),
          rzBack: inset(topRz, bZ),
          zOffset: topZOffset,
          superellipse: superellipse,
          frontRidge: frontCurve * 0.65,
        ),
      ],
      segments: segments,
    );
  }

  /// Builds a curved wraparound arc shell (ideal for visors, collar guards,
  /// contoured chest bands, and curved helmet cheek-guards).
  ///
  /// The arc is centered on `+Z` (`theta = 0`) and spans `[-arcRadians/2, +arcRadians/2]`.
  static MeshGeometry curvedBand({
    required double radiusX,
    required double radiusZ,
    required double height,
    required double thickness,
    double arcRadians = math.pi * 0.62,
    double topRadiusScale = 1.0,
    double yCurveBow = 0.0,
    int segments = 18,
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

    final halfH = height * 0.5;
    final halfArc = arcRadians * 0.5;
    final innerRx = math.max(radiusX * 0.15, radiusX - thickness);
    final innerRz = math.max(radiusZ * 0.15, radiusZ - thickness);

    vm.Vector3 pt(double t, double yNorm, bool outer) {
      final a = -halfArc + t * arcRadians;
      final s = math.sin(a);
      final c = math.cos(a);
      final scale = 1.0 + (topRadiusScale - 1.0) * ((yNorm + 1.0) * 0.5);
      final rx = (outer ? radiusX : innerRx) * scale;
      final rz = (outer ? radiusZ : innerRz) * scale;
      final y = yNorm * halfH + yCurveBow * (1.0 - (2.0 * t - 1.0) * (2.0 * t - 1.0));
      return vm.Vector3(s * rx, y, c * rz);
    }

    void addQuad(vm.Vector3 p0, vm.Vector3 p1, vm.Vector3 p2, vm.Vector3 p3) {
      final i0 = pushVert(p0, 0, 0);
      final i1 = pushVert(p1, 1, 0);
      final i2 = pushVert(p2, 1, 1);
      final i3 = pushVert(p3, 0, 1);
      indices
        ..add(i0)
        ..add(i1)
        ..add(i2)
        ..add(i0)
        ..add(i2)
        ..add(i3);
    }

    // Smooth outer surface
    final outBot = <int>[];
    final outTop = <int>[];
    final inBot = <int>[];
    final inTop = <int>[];
    for (var i = 0; i <= segments; i++) {
      final t = i / segments;
      outBot.add(pushVert(pt(t, -1.0, true), t, 0.0));
      outTop.add(pushVert(pt(t, 1.0, true), t, 1.0));
      inBot.add(pushVert(pt(t, -1.0, false), t, 0.0));
      inTop.add(pushVert(pt(t, 1.0, false), t, 1.0));
    }

    for (var i = 0; i < segments; i++) {
      // Outer face (outward CCW)
      indices
        ..add(outBot[i])
        ..add(outBot[i + 1])
        ..add(outTop[i + 1])
        ..add(outBot[i])
        ..add(outTop[i + 1])
        ..add(outTop[i]);

      // Inner face (inward CCW)
      indices
        ..add(inBot[i + 1])
        ..add(inBot[i])
        ..add(inTop[i])
        ..add(inBot[i + 1])
        ..add(inTop[i])
        ..add(inTop[i + 1]);

      // Top & bottom rims (crisp edges)
      final t0 = i / segments;
      final t1 = (i + 1) / segments;
      addQuad(pt(t0, 1.0, true), pt(t1, 1.0, true), pt(t1, 1.0, false), pt(t0, 1.0, false));
      addQuad(pt(t1, -1.0, true), pt(t0, -1.0, true), pt(t0, -1.0, false), pt(t1, -1.0, false));
    }

    // Left & right end caps
    addQuad(pt(0.0, -1.0, false), pt(0.0, -1.0, true), pt(0.0, 1.0, true), pt(0.0, 1.0, false));
    addQuad(pt(1.0, -1.0, true), pt(1.0, -1.0, false), pt(1.0, 1.0, false), pt(1.0, 1.0, true));

    return MeshGeometry.fromArrays(
      positions: Float32List.fromList(positions),
      texCoords: Float32List.fromList(texCoords),
      indices: indices,
      retainCpuData: false,
    );
  }

  /// Builds a compound double-curved sculpted armor shell with vertical profile
  /// bowing, tapered arc width, and solid thickness (ideal for layered chest
  /// plates, deltoid pauldrons, bicep/forearm guards, and contoured shin greaves).
  ///
  /// Centered on `+Z` (`theta = 0`).
  static MeshGeometry armorShell({
    required double radiusX,
    required double radiusZ,
    required double height,
    required double thickness,
    double arcBottom = math.pi * 0.50,
    double arcMid = math.pi * 0.68,
    double arcTop = math.pi * 0.52,
    double bulgeMid = 0.018,
    double bottomScale = 0.90,
    double topScale = 0.94,
    double yBowBottom = -0.015,
    double yBowTop = 0.015,
    double centerRidge = 0.012,
    int arcSegments = 16,
    int heightSegments = 6,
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

    final halfH = height * 0.5;
    vm.Vector3 sample(double u, double v, bool outer) {
      // Quadratic interpolation of arc width & radial bulge along vertical v in [0..1]
      final w0 = (1.0 - v) * (1.0 - v);
      final w1 = 2.0 * (1.0 - v) * v;
      final w2 = v * v;
      final arc = arcBottom * w0 + arcMid * w1 + arcTop * w2;
      final rScale = bottomScale * w0 + 1.0 * w1 + topScale * w2;
      final dome = math.sin(v * math.pi) * bulgeMid;

      final a = (-0.5 + u) * arc;
      final s = math.sin(a);
      final c = math.cos(a);
      // Taper thickness smoothly near left/right edges for sleek chamfered plate feel
      final edgeFactor = math.sin(u * math.pi).clamp(0.35, 1.0);
      final ridge = outer ? centerRidge * math.pow(math.max(0.0, c), 4.0).toDouble() * math.sin(v * math.pi) : 0.0;
      final tOff = outer ? 0.0 : -thickness * edgeFactor;

      final rx = (radiusX * rScale + dome + tOff).clamp(0.008, 10.0);
      final rz = (radiusZ * rScale + dome + ridge + tOff).clamp(0.008, 10.0);
      final yBow = yBowBottom * (1.0 - v) + yBowTop * v;
      final centerU = 1.0 - (2.0 * u - 1.0) * (2.0 * u - 1.0);
      final y = (v * 2.0 - 1.0) * halfH + yBow * centerU;
      return vm.Vector3(s * rx, y, c * rz);
    }

    void addQuad(vm.Vector3 p0, vm.Vector3 p1, vm.Vector3 p2, vm.Vector3 p3) {
      final i0 = pushVert(p0, 0, 0);
      final i1 = pushVert(p1, 1, 0);
      final i2 = pushVert(p2, 1, 1);
      final i3 = pushVert(p3, 0, 1);
      indices
        ..add(i0)
        ..add(i1)
        ..add(i2)
        ..add(i0)
        ..add(i2)
        ..add(i3);
    }

    final outerGrid = List.generate(
      heightSegments + 1,
      (j) => List.generate(
        arcSegments + 1,
        (i) => pushVert(sample(i / arcSegments, j / heightSegments, true), i / arcSegments, j / heightSegments),
      ),
    );
    final innerGrid = List.generate(
      heightSegments + 1,
      (j) => List.generate(
        arcSegments + 1,
        (i) => pushVert(sample(i / arcSegments, j / heightSegments, false), i / arcSegments, j / heightSegments),
      ),
    );

    for (var j = 0; j < heightSegments; j++) {
      for (var i = 0; i < arcSegments; i++) {
        // Outer face (outward CCW)
        indices
          ..add(outerGrid[j][i])
          ..add(outerGrid[j][i + 1])
          ..add(outerGrid[j + 1][i + 1])
          ..add(outerGrid[j][i])
          ..add(outerGrid[j + 1][i + 1])
          ..add(outerGrid[j + 1][i]);
        // Inner face (inward CCW)
        indices
          ..add(innerGrid[j][i + 1])
          ..add(innerGrid[j][i])
          ..add(innerGrid[j + 1][i])
          ..add(innerGrid[j][i + 1])
          ..add(innerGrid[j + 1][i])
          ..add(innerGrid[j + 1][i + 1]);
      }
    }

    // Crisp rim walls around all 4 edges
    for (var i = 0; i < arcSegments; i++) {
      final u0 = i / arcSegments;
      final u1 = (i + 1) / arcSegments;
      // Top rim
      addQuad(sample(u0, 1.0, true), sample(u1, 1.0, true), sample(u1, 1.0, false), sample(u0, 1.0, false));
      // Bottom rim
      addQuad(sample(u1, 0.0, true), sample(u0, 0.0, true), sample(u0, 0.0, false), sample(u1, 0.0, false));
    }
    for (var j = 0; j < heightSegments; j++) {
      final v0 = j / heightSegments;
      final v1 = (j + 1) / heightSegments;
      // Left edge
      addQuad(sample(0.0, v0, false), sample(0.0, v0, true), sample(0.0, v1, true), sample(0.0, v1, false));
      // Right edge
      addQuad(sample(1.0, v0, true), sample(1.0, v0, false), sample(1.0, v1, false), sample(1.0, v1, true));
    }

    return MeshGeometry.fromArrays(
      positions: Float32List.fromList(positions),
      texCoords: Float32List.fromList(texCoords),
      indices: indices,
      retainCpuData: false,
    );
  }

  /// Builds a sculpted, tapered, swept wing/blade foil with sharp beveled edges.
  static MeshGeometry sweptBlade({
    required double length,
    required double rootChord,
    required double tipChord,
    required double thickness,
    double sweepY = 0.0,
    double sweepZ = 0.0,
  }) {
    // Loft along Y (length) with diamond/airfoil cross-section!
    final tipT = math.max(0.001, thickness * 0.25);
    return loft(
      [
        LoftRing(
          y: 0.0,
          rx: thickness * 0.5,
          rzFront: rootChord * 0.55,
          rzBack: rootChord * 0.45,
          superellipse: 1.35,
        ),
        LoftRing(
          y: length * 0.35,
          rx: thickness * 0.48,
          rzFront: (rootChord * 0.7 + tipChord * 0.3) * 0.55,
          rzBack: (rootChord * 0.7 + tipChord * 0.3) * 0.45,
          xOffset: sweepY * 0.3,
          zOffset: sweepZ * 0.3,
          superellipse: 1.3,
        ),
        LoftRing(
          y: length * 0.82,
          rx: thickness * 0.32,
          rzFront: tipChord * 0.55,
          rzBack: tipChord * 0.45,
          xOffset: sweepY * 0.8,
          zOffset: sweepZ * 0.8,
          superellipse: 1.25,
        ),
        LoftRing(
          y: length,
          rx: tipT * 0.3,
          rzFront: tipChord * 0.12,
          rzBack: tipChord * 0.10,
          xOffset: sweepY,
          zOffset: sweepZ,
          superellipse: 1.2,
        ),
      ],
      segments: 12,
    );
  }
}
