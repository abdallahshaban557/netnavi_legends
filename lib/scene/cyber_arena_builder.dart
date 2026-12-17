import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_scene/scene.dart';
import 'package:material_ui/material_ui.dart' hide Material;
import 'package:vector_math/vector_math.dart' as vm;
import 'package:netnavi_legends/models/navi_models.dart';
import 'package:netnavi_legends/scene/navi_model_assets.dart';

/// Builds a right-handed rotation quaternion aiming local `+Z` from [from] to [target],
/// used to aim [RectAreaLightComponent] studio softboxes precisely at the scene.
vm.Quaternion _aimLocalZ(vm.Vector3 from, vm.Vector3 target) {
  final forward = (target - from)..normalize();
  final worldUp = forward.y.abs() > 0.98
      ? vm.Vector3(0, 0, 1)
      : vm.Vector3(0, 1, 0);
  final right = worldUp.cross(forward)..normalize();
  final up = forward.cross(right)..normalize();
  return vm.Quaternion.fromRotation(vm.Matrix3.columns(right, up, forward));
}

/// Merges multiple axis-aligned boxes into a single hard-edged [MeshGeometry]
/// with verified CCW outward winding and `retainCpuData: false` to slash WebGL2 draw calls.
MeshGeometry _buildMergedBoxes(
  List<({double cx, double cy, double cz, double sx, double sy, double sz})> boxes,
) {
  final positions = <double>[];
  final texCoords = <double>[];
  final indices = <int>[];

  void addQuad(
    double ax, double ay, double az,
    double bx, double by, double bz,
    double cx, double cy, double cz,
    double dx, double dy, double dz,
  ) {
    final base = positions.length ~/ 3;
    positions.addAll([
      ax, ay, az,
      bx, by, bz,
      cx, cy, cz,
      dx, dy, dz,
    ]);
    texCoords.addAll([
      0.0, 0.0,
      1.0, 0.0,
      1.0, 1.0,
      0.0, 1.0,
    ]);
    indices.addAll([base, base + 1, base + 2, base, base + 2, base + 3]);
  }

  for (final b in boxes) {
    final x0 = b.cx - b.sx * 0.5;
    final x1 = b.cx + b.sx * 0.5;
    final y0 = b.cy - b.sy * 0.5;
    final y1 = b.cy + b.sy * 0.5;
    final z0 = b.cz - b.sz * 0.5;
    final z1 = b.cz + b.sz * 0.5;

    // +Y top
    addQuad(x0, y1, z1, x1, y1, z1, x1, y1, z0, x0, y1, z0);
    // -Y bottom
    addQuad(x0, y0, z0, x1, y0, z0, x1, y0, z1, x0, y0, z1);
    // +Z front
    addQuad(x0, y0, z1, x1, y0, z1, x1, y1, z1, x0, y1, z1);
    // -Z back
    addQuad(x1, y0, z0, x0, y0, z0, x0, y1, z0, x1, y1, z0);
    // +X right
    addQuad(x1, y0, z1, x1, y0, z0, x1, y1, z0, x1, y1, z1);
    // -X left
    addQuad(x0, y0, z0, x0, y0, z1, x0, y1, z1, x0, y1, z0);
  }

  return MeshGeometry.fromArrays(
    positions: Float32List.fromList(positions),
    texCoords: Float32List.fromList(texCoords),
    indices: indices,
    retainCpuData: false,
  );
}

enum PanelState {
  normal,
  cracked,
  broken,
}

class ArenaPanelVisual {
  ArenaPanelVisual({
    required this.row,
    required this.col,
    required this.root,
    required this.material,
  });

  final int row;
  final int col;
  final Node root;
  final PhysicallyBasedMaterial material;

  static final vm.Vector4 _brokenBase = colorToLinearVec4(const Color(0xFF070C18));
  static final vm.Vector4 _zeroEmissive = vm.Vector4(0, 0, 0, 1);
  static final vm.Vector4 _playerBase = colorToLinearVec4(const Color(0xFF0B2D62));
  static final vm.Vector4 _enemyBase = colorToLinearVec4(const Color(0xFF5A1124));
  static final vm.Vector4 _playerRim =
      colorToHdrVec4(const Color(0xFF00B4E6), intensity: 0.06);
  static final vm.Vector4 _enemyRim =
      colorToHdrVec4(const Color(0xFFE62952), intensity: 0.06);
  static final vm.Vector4 _warnBase = colorToLinearVec4(const Color(0xFFD48800));
  static final List<vm.Vector4> _warnEmissives = List<vm.Vector4>.generate(
    7,
    (b) => colorToHdrVec4(
      const Color(0xFFFFC400),
      intensity: 0.42 + (b / 6.0) * 0.34,
    ),
  );
  static final vm.Vector4 _crackedPlayerBase = colorToLinearVec4(
    Color.lerp(const Color(0xFF0B2D62), const Color(0xFF3E271C), 0.55)!,
  );
  static final vm.Vector4 _crackedEnemyBase = colorToLinearVec4(
    Color.lerp(const Color(0xFF5A1124), const Color(0xFF3E271C), 0.55)!,
  );
  static final vm.Vector4 _crackedEmissive =
      colorToHdrVec4(const Color(0xFFFF6D00), intensity: 0.22);
  static final vm.Quaternion _crackedRot = vm.Quaternion.euler(0.05, 0.06, -0.04);
  static final vm.Quaternion _identityRot = vm.Quaternion.identity();

  bool? _lastIsPlayer;
  PanelState? _lastState;
  int _lastWarnBucket = -1;

  void applyVisual({
    required bool isPlayerSide,
    required PanelState state,
    required double warningIntensity,
  }) {
    final warnBucket = warningIntensity <= 0.05
        ? 0
        : (warningIntensity * 6).round().clamp(1, 6);
    if (_lastIsPlayer == isPlayerSide &&
        _lastState == state &&
        _lastWarnBucket == warnBucket) {
      return;
    }
    final stateChanged = _lastState != state;
    _lastIsPlayer = isPlayerSide;
    _lastState = state;
    _lastWarnBucket = warnBucket;

    if (stateChanged) {
      final baseY = state == PanelState.broken ? -0.34 : 0.08;
      root.position = vm.Vector3(
        CyberArenaStage.colToX(col),
        baseY,
        CyberArenaStage.rowToZ(row),
      );
      root.rotation = state == PanelState.cracked ? _crackedRot : _identityRot;
    }

    if (state == PanelState.broken) {
      material.baseColorFactor = _brokenBase;
      material.emissiveFactor = _zeroEmissive;
      return;
    }

    if (warnBucket > 0) {
      material.baseColorFactor = _warnBase;
      material.emissiveFactor = _warnEmissives[warnBucket];
    } else if (state == PanelState.cracked) {
      material.baseColorFactor =
          isPlayerSide ? _crackedPlayerBase : _crackedEnemyBase;
      material.emissiveFactor = _crackedEmissive;
    } else {
      material.baseColorFactor = isPlayerSide ? _playerBase : _enemyBase;
      material.emissiveFactor = isPlayerSide ? _playerRim : _enemyRim;
    }
  }
}

/// Builds the iconic 6×3 Cyber Battle Network arena in `flutter_scene`,
/// using instanced background monoliths & data cubes for crisp 60fps rendering.
class CyberArenaStage {
  CyberArenaStage({
    required this.panels,
    required this.cubeMesh,
    required this.cubeSeeds,
    this.deckMat,
    this.cyanBeamMat,
    this.redBeamMat,
    this.centerLineMat,
  });

  static const int rows = 3;
  static const int cols = 6;
  static const double tileSpacing = 1.42;
  static const double tileSize = 1.30;

  final List<List<ArenaPanelVisual>> panels;
  final InstancedMesh cubeMesh;
  final List<({vm.Vector3 basePos, double phase, double speed})> cubeSeeds;
  final PhysicallyBasedMaterial? deckMat;
  final PhysicallyBasedMaterial? cyanBeamMat;
  final PhysicallyBasedMaterial? redBeamMat;
  final PhysicallyBasedMaterial? centerLineMat;

  static double colToX(int col) => (col - (cols - 1) / 2.0) * tileSpacing;
  static double rowToZ(int row) => (row - (rows - 1) / 2.0) * tileSpacing;
  static vm.Vector3 gridToWorld(int row, int col, {double y = 0.16}) =>
      vm.Vector3(colToX(col), y, rowToZ(row));

  static MeshGeometry? _sharedPanelTrimGeo;
  static MeshGeometry? _sharedPanelPadGeo;

  static MeshGeometry _getPanelTrimGeo() {
    const seamOffset = (tileSize - 0.26) * 0.5;
    return _sharedPanelTrimGeo ??= _buildMergedBoxes([
      // Outer machined dark-titanium tile housing skirt
      (cx: 0.0, cy: -0.028, cz: 0.0, sx: tileSize + 0.05, sy: 0.075, sz: tileSize + 0.05),
      // 4 flush recessed inner cyber-seam rails (exact butt-jointed corners, zero z-fighting)
      (cx: 0.0, cy: 0.064, cz: seamOffset, sx: tileSize - 0.24, sy: 0.008, sz: 0.026),
      (cx: 0.0, cy: 0.064, cz: -seamOffset, sx: tileSize - 0.24, sy: 0.008, sz: 0.026),
      (cx: seamOffset, cy: 0.064, cz: 0.0, sx: 0.026, sy: 0.008, sz: tileSize - 0.286),
      (cx: -seamOffset, cy: 0.064, cz: 0.0, sx: 0.026, sy: 0.008, sz: tileSize - 0.286),
    ]);
  }

  static MeshGeometry _getPanelPadGeo() {
    return _sharedPanelPadGeo ??= _buildMergedBoxes([
      // Lower beveled perimeter lip
      (cx: 0.0, cy: 0.012, cz: 0.0, sx: tileSize - 0.04, sy: 0.055, sz: tileSize - 0.04),
      // Raised inset double-bevel tactical center pad
      (cx: 0.0, cy: 0.044, cz: 0.0, sx: tileSize - 0.16, sy: 0.042, sz: tileSize - 0.16),
    ]);
  }

  static CyberArenaStage attachTo(Scene scene) {
    // Deep midnight-cyber gradient sky so illuminated fighters, weapons & VFX pop dramatically
    final sky = GradientSkySource(
      zenithColor: vm.Vector3(0.005, 0.012, 0.036),
      horizonColor: vm.Vector3(0.016, 0.044, 0.108),
      groundColor: vm.Vector3(0.004, 0.008, 0.022),
      sunDirection: vm.Vector3(0.25, 0.72, 0.55),
      sunColor: vm.Vector3(0.62, 0.86, 1.24),
      sunSharpness: 180.0,
    );

    // Rich midnight-cyber arena grading: AO & contact shadows stay off in 60fps battle
    // (eliminating expensive full-screen depth/raymarch passes while keeping crisp native resolution).
    scene.environmentSettings = EnvironmentSettings(
      skybox: Skybox(sky),
      toneMapping: ToneMappingMode.pbrNeutral,
      environmentIntensity: kIsWeb ? 0.94 : 0.86,
      exposure: 1.02,
      colorGradingEnabled: true,
      contrast: 1.08,
      saturation: 1.06,
      bloomEnabled: true,
      bloomThreshold: 1.32,
      bloomIntensity: 0.12,
      bloomScatter: 0.44,
      vignetteEnabled: true,
      vignetteIntensity: 0.24,
      ambientOcclusionEnabled: false,
      fogEnabled: true,
      fogMode: FogMode.linear,
      fogColor: vm.Vector3(0.010, 0.028, 0.072),
      fogStart: 11.0,
      fogEnd: 28.0,
      fogMaxOpacity: 0.86,
    );

    // Crisp warm-neutral key light (skips extra full-scene shadow pass on WebGL2 for smooth 60fps)
    scene.directionalLight = DirectionalLight(
      direction: vm.Vector3(-0.30, -0.86, 0.40),
      color: vm.Vector3(1.0, 0.98, 0.94),
      intensity: kIsWeb ? 3.15 : 2.75,
      castsShadow: !kIsWeb,
      shadowCascadeCount: 1,
      shadowMaxDistance: 20.0,
      shadowMapResolution: 1024,
      shadowDepthBias: 0.012,
      shadowNormalBias: 0.018,
      shadowSoftness: 0.08,
      shadowFilter: DirectionalShadowFilter.bilinearPcf,
      shadowAmbientStrength: 0.34,
      contactShadows: false,
    );

    // Overhead arena LTC softbox on native; on WebGL2, directional + fill/rim lights handle sheen cleanly
    if (!kIsWeb) {
      final arenaSoftboxPos = vm.Vector3(0.0, 6.8, -1.2);
      scene.add(
        Node(name: 'arena_overhead_softbox')
          ..position = arenaSoftboxPos
          ..rotation = _aimLocalZ(arenaSoftboxPos, vm.Vector3(0.0, 0.6, 0.2))
          ..addComponent(
            RectAreaLightComponent(
              RectAreaLight(
                color: vm.Vector3(0.92, 0.96, 1.0),
                intensity: 2.8,
                width: 9.0,
                height: 3.2,
                range: 16.0,
              ),
            ),
          ),
      );
    }

    // Soft cool camera-side fill so deep navy bodysuits & faces stay crisp in battle
    scene.add(
      Node(name: 'arena_fill_light')
        ..position = vm.Vector3(0.0, 3.6, -6.2)
        ..addComponent(
          PointLightComponent(
            PointLight(
              color: vm.Vector3(0.78, 0.90, 1.0),
              intensity: kIsWeb ? 11.5 : 9.0,
              range: 19.0,
              falloffExponent: 1.6,
              radius: 1.8,
            ),
          ),
        ),
    );
    // Wide, elevated side-matched back-rim lights (rim-lights fighters without circular floor glare dots)
    scene.add(
      Node(name: 'arena_cyan_rim')
        ..position = vm.Vector3(-7.2, 4.2, 5.2)
        ..addComponent(
          PointLightComponent(
            PointLight(
              color: vm.Vector3(0.38, 0.86, 1.0),
              intensity: 9.0,
              range: 18.0,
              falloffExponent: 1.6,
              radius: 1.6,
            ),
          ),
        ),
    );
    scene.add(
      Node(name: 'arena_red_rim')
        ..position = vm.Vector3(7.2, 4.2, 5.2)
        ..addComponent(
          PointLightComponent(
            PointLight(
              color: vm.Vector3(1.0, 0.42, 0.54),
              intensity: 9.0,
              range: 18.0,
              falloffExponent: 1.6,
              radius: 1.6,
            ),
          ),
        ),
    );

    // Stepped dark metallic deck chassis & beveled outer armor frame supporting all 18 panels
    final deckMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF081020))
      ..metallicFactor = 0.78
      ..roughnessFactor = 0.30
      ..clearcoat = kIsWeb ? 0.0 : 0.28
      ..clearcoatRoughness = 0.25;
    final deckTrimMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF1A2942))
      ..metallicFactor = 0.82
      ..roughnessFactor = 0.24
      ..clearcoat = kIsWeb ? 0.0 : 0.35
      ..clearcoatRoughness = 0.20;
    final deckW = cols * tileSpacing + 0.52;
    final deckD = rows * tileSpacing + 0.52;

    // Crisp neon territory border rails (batched into 2 draw calls total: 1 cyan, 1 red)
    final cyanBeamMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF00D0F0))
      ..emissiveFactor = colorToHdrVec4(const Color(0xFF00DCFF), intensity: 0.72)
      ..metallicFactor = 0.20
      ..roughnessFactor = 0.22;
    final redBeamMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFFFF3A62))
      ..emissiveFactor = colorToHdrVec4(const Color(0xFFFF2E63), intensity: 0.72)
      ..metallicFactor = 0.20
      ..roughnessFactor = 0.22;
    final centerLineMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFFD8F0FF))
      ..emissiveFactor = colorToHdrVec4(const Color(0xFF7AD8FF), intensity: 0.45);

    // Use Blender `Stage_ArenaDeckFrame` when preloaded (1 single draw call replacing 5 procedural deck/rail meshes!)
    final blenderArenaDeck = NaviModelAssets.clonePart(
      'Stage_ArenaDeckFrame',
      flipZForward: false,
      reskin: (matName, orig) {
        if (matName.startsWith('Inv_ArenaFrame')) return deckMat;
        if (matName.startsWith('Inv_CyanGlow')) return cyanBeamMat;
        if (matName.startsWith('Inv_CrimsonArmor')) return redBeamMat;
        if (matName.startsWith('Inv_WhiteHot')) return centerLineMat;
        return orig;
      },
    );
    if (blenderArenaDeck != null) {
      blenderArenaDeck.name = 'arena_blender_deck';
      scene.add(blenderArenaDeck);
    } else {
      scene.add(
        Node(
          name: 'arena_deck',
          mesh: Mesh(CuboidGeometry(vm.Vector3(deckW, 0.14, deckD)), deckMat),
        )..position = vm.Vector3(0, -0.09, 0),
      );
      scene.add(
        Node(
          name: 'arena_deck_apron',
          mesh: Mesh(CuboidGeometry(vm.Vector3(deckW + 0.36, 0.12, deckD + 0.36)), deckTrimMat),
        )..position = vm.Vector3(0, -0.22, 0),
      );
      scene.add(
        Node(
          name: 'arena_cyan_rails',
          mesh: Mesh(
            _buildMergedBoxes([
              (cx: -2.24, cy: -0.025, cz: -2.42, sx: 4.38, sy: 0.055, sz: 0.075),
              (cx: -2.24, cy: -0.025, cz: 2.42, sx: 4.38, sy: 0.055, sz: 0.075),
              (cx: -deckW * 0.5 + 0.03, cy: -0.025, cz: 0.0, sx: 0.075, sy: 0.055, sz: deckD - 0.10),
            ]),
            cyanBeamMat,
          ),
        ),
      );
      scene.add(
        Node(
          name: 'arena_red_rails',
          mesh: Mesh(
            _buildMergedBoxes([
              (cx: 2.24, cy: -0.025, cz: -2.42, sx: 4.38, sy: 0.055, sz: 0.075),
              (cx: 2.24, cy: -0.025, cz: 2.42, sx: 4.38, sy: 0.055, sz: 0.075),
              (cx: deckW * 0.5 - 0.03, cy: -0.025, cz: 0.0, sx: 0.075, sy: 0.055, sz: deckD - 0.10),
            ]),
            redBeamMat,
          ),
        ),
      );
      scene.add(
        Node(
          name: 'arena_center_seam',
          mesh: Mesh(CuboidGeometry(vm.Vector3(0.032, 0.03, deckD - 0.26)), centerLineMat),
        )..position = vm.Vector3(0, 0.004, 0),
      );
    }

    // 4 sleek low-profile machined corner anchor bollards (instanced: 3 draw calls total instead of 8)
    final bollardShafts = InstancedMesh(
      geometry: CylinderGeometry(bottomRadius: 0.15, topRadius: 0.11, height: 0.34, radialSegments: 8),
      material: deckTrimMat,
    );
    final bollardCapGeo = CylinderGeometry(bottomRadius: 0.115, topRadius: 0.095, height: 0.055, radialSegments: 8);
    final cyanBollardCaps = InstancedMesh(geometry: bollardCapGeo, material: cyanBeamMat);
    final redBollardCaps = InstancedMesh(geometry: bollardCapGeo, material: redBeamMat);
    for (final sx in [-1.0, 1.0]) {
      final caps = sx < 0 ? cyanBollardCaps : redBollardCaps;
      for (final sz in [-1.0, 1.0]) {
        final bx = sx * (deckW * 0.5 + 0.04);
        final bz = sz * (deckD * 0.5 + 0.04);
        bollardShafts.addInstance(vm.Matrix4.translation(vm.Vector3(bx, 0.02, bz)));
        caps.addInstance(vm.Matrix4.translation(vm.Vector3(bx, 0.21, bz)));
      }
    }
    scene.add(Node(name: 'corner_bollard_shafts')..addComponent(InstancedMeshComponent(bollardShafts)));
    scene.add(Node(name: 'corner_bollard_caps_cyan')..addComponent(InstancedMeshComponent(cyanBollardCaps)));
    scene.add(Node(name: 'corner_bollard_caps_red')..addComponent(InstancedMeshComponent(redBollardCaps)));

    // 18 precision-machined cyber panels (ONLY 2 draw calls per tile: merged titanium trim+seams & merged double-bevel pad; 36 total down from 126!)
    final useBlenderPanel = NaviModelAssets.hasAsset('Stage_ArenaPanel');
    final sharedTrimGeo = useBlenderPanel ? null : _getPanelTrimGeo();
    final sharedPadGeo = useBlenderPanel ? null : _getPanelPadGeo();
    final panelTrimMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF132038))
      ..metallicFactor = 0.82
      ..roughnessFactor = 0.26
      ..clearcoat = kIsWeb ? 0.0 : 0.18
      ..clearcoatRoughness = 0.28;
    final panels = List.generate(rows, (r) {
      return List.generate(cols, (c) {
        final isLeft = c < 3;
        final mat = PhysicallyBasedMaterial()
          ..metallicFactor = 0.52
          ..roughnessFactor = kIsWeb ? 0.30 : 0.34
          ..clearcoat = 0.0;

        final Node panelRoot;
        final blenderTile = useBlenderPanel
            ? NaviModelAssets.clonePart(
                'Stage_ArenaPanel',
                flipZForward: false,
                reskin: (_, _) => mat,
              )
            : null;
        if (blenderTile != null) {
          panelRoot = Node(name: 'panel_${r}_$c')..add(blenderTile);
        } else {
          panelRoot = Node(name: 'panel_${r}_$c')
            ..add(Node(mesh: Mesh(sharedTrimGeo!, panelTrimMat)))
            ..add(Node(mesh: Mesh(sharedPadGeo!, mat)));
        }
        scene.add(panelRoot);

        final visual = ArenaPanelVisual(
          row: r,
          col: c,
          root: panelRoot,
          material: mat,
        );
        visual.applyVisual(
          isPlayerSide: isLeft,
          state: PanelState.normal,
          warningIntensity: 0.0,
        );
        return visual;
      });
    });

    // Architectural cyber-arena horizon gantry trusses & lower circuit ring (deep stadium scale)
    final trussSegments = kIsWeb ? 36 : 56;
    final trussMetalMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF0E1D38))
      ..metallicFactor = 0.80
      ..roughnessFactor = 0.30;
    final voidRingMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF0A2448))
      ..emissiveFactor = colorToHdrVec4(const Color(0xFF00A8E8), intensity: 0.32)
      ..metallicFactor = 0.55
      ..roughnessFactor = 0.32;
    // Lower cyber-void ring framing the stadium pit
    scene.add(
      Node(
        name: 'cyber_horizon_ring',
        mesh: Mesh(
          TorusGeometry(radius: 13.0, tubeRadius: 0.11, radialSegments: trussSegments, tubularSegments: 8),
          voidRingMat,
        ),
      )..position = vm.Vector3(0, -3.0, 2.0),
    );
    // Upper architectural gantry truss ring + thin luminous inner data rail spanning the distant spires
    scene.add(
      Node(
        name: 'cyber_upper_truss',
        mesh: Mesh(
          TorusGeometry(radius: 12.2, tubeRadius: 0.16, radialSegments: trussSegments, tubularSegments: 8),
          trussMetalMat,
        ),
      )..position = vm.Vector3(0, 3.2, 0.0),
    );
    scene.add(
      Node(
        name: 'cyber_upper_truss_rail',
        mesh: Mesh(
          TorusGeometry(radius: 11.98, tubeRadius: 0.042, radialSegments: trussSegments, tubularSegments: 8),
          voidRingMat,
        ),
      )..position = vm.Vector3(0, 3.2, 0.0),
    );
    // Mid-level secondary architectural structural ring for layered cyber-stadium depth
    scene.add(
      Node(
        name: 'cyber_mid_truss',
        mesh: Mesh(
          TorusGeometry(radius: 12.5, tubeRadius: 0.12, radialSegments: trussSegments, tubularSegments: 8),
          trussMetalMat,
        ),
      )..position = vm.Vector3(0, -0.4, 0.0),
    );

    // Enriched architectural cyber-network spires: hexagonal pylons + segmented metallic collar rings + telemetry fins + glowing bands
    final towerMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF0C1C38))
      ..metallicFactor = 0.76
      ..roughnessFactor = 0.28
      ..emissiveFactor = colorToHdrVec4(const Color(0xFF005B99), intensity: 0.05);
    final towerCollarMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF1A3054))
      ..metallicFactor = 0.84
      ..roughnessFactor = 0.24;
    final towerBandMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF28D8FF))
      ..emissiveFactor = colorToHdrVec4(const Color(0xFF00C8FF), intensity: 0.75);
    final towersInstanced = InstancedMesh(
      geometry: CylinderGeometry(bottomRadius: 0.42, topRadius: 0.26, height: 1.0, radialSegments: 6),
      material: towerMat,
    );
    final towerCollarsInstanced = InstancedMesh(
      geometry: CylinderGeometry(bottomRadius: 0.40, topRadius: 0.36, height: 0.16, radialSegments: 6),
      material: towerCollarMat,
    );
    final towerBandsInstanced = InstancedMesh(
      geometry: CylinderGeometry(bottomRadius: 0.305, topRadius: 0.295, height: 0.11, radialSegments: 6),
      material: towerBandMat,
    );
    final towerFinsInstanced = InstancedMesh(
      geometry: CuboidGeometry(vm.Vector3(0.08, 1.0, 0.68)),
      material: towerCollarMat,
    );

    // Sleek vertical telemetry pulse bars riding cleanly along the architectural spires (replaces floating polyhedron blobs!)
    final pulseBarMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF4CE8FF))
      ..emissiveFactor = colorToHdrVec4(const Color(0xFF00D8FF), intensity: 0.85);
    final cubeMesh = InstancedMesh(
      geometry: CuboidGeometry(vm.Vector3(0.048, 0.58, 0.048)),
      material: pulseBarMat,
    );
    final cubeSeeds = <({vm.Vector3 basePos, double phase, double speed})>[];

    final rng = math.Random(42);
    for (var i = 0; i < 12; i++) {
      final angle = (i / 12.0) * math.pi * 2.0;
      final dist = 11.4 + (i.isEven ? 0.5 : 1.3);
      final x = math.cos(angle) * dist;
      final z = math.sin(angle) * dist;
      if (z < -3.5 && x.abs() < 5.0) continue;
      final height = 4.6 + rng.nextDouble() * 4.4;
      final centerY = height * 0.24 - 1.8;
      final spireYaw = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), -angle);

      towersInstanced.addInstance(
        vm.Matrix4.compose(
          vm.Vector3(x, centerY, z),
          spireYaw,
          vm.Vector3(1.0, height, 1.0),
        ),
      );
      // 3 segmented metallic structural collar rings along each spire
      for (final frac in [-0.15, 0.12, 0.36]) {
        final ringScale = 1.0 - (frac + 0.2) * 0.22;
        towerCollarsInstanced.addInstance(
          vm.Matrix4.compose(
            vm.Vector3(x, centerY + height * frac, z),
            spireYaw,
            vm.Vector3(ringScale, 1.0, ringScale),
          ),
        );
      }
      // Twin telemetry light bands on the upper spire
      for (final frac in [0.24, 0.42]) {
        towerBandsInstanced.addInstance(
          vm.Matrix4.translation(vm.Vector3(x, centerY + height * frac, z)),
        );
      }
      // Sculpted architectural rib fins hugging each spire's flanks
      towerFinsInstanced.addInstance(
        vm.Matrix4.compose(
          vm.Vector3(x, centerY + height * 0.05, z),
          spireYaw,
          vm.Vector3(1.0, height * 0.62, 1.0),
        ),
      );

      // Attach a vertical telemetry light pulse bar cleanly proud on the arena-facing rib of each spire
      final inwardX = x - math.cos(angle) * 0.41;
      final inwardZ = z - math.sin(angle) * 0.41;
      final pulseBase = vm.Vector3(inwardX, centerY + height * 0.08, inwardZ);
      cubeSeeds.add((
        basePos: pulseBase,
        phase: i * 0.72,
        speed: 0.85 + (i % 3) * 0.28,
      ));
      cubeMesh.addInstance(vm.Matrix4.translation(pulseBase));
    }
    scene.add(Node(name: 'cyber_towers')..addComponent(InstancedMeshComponent(towersInstanced)));
    scene.add(Node(name: 'cyber_tower_collars')..addComponent(InstancedMeshComponent(towerCollarsInstanced)));
    scene.add(Node(name: 'cyber_tower_bands')..addComponent(InstancedMeshComponent(towerBandsInstanced)));
    scene.add(Node(name: 'cyber_tower_fins')..addComponent(InstancedMeshComponent(towerFinsInstanced)));
    scene.add(Node(name: 'spire_telemetry_pulses')..addComponent(InstancedMeshComponent(cubeMesh)));

    return CyberArenaStage(
      panels: panels,
      cubeMesh: cubeMesh,
      cubeSeeds: cubeSeeds,
      deckMat: deckMat,
      cyanBeamMat: cyanBeamMat,
      redBeamMat: redBeamMat,
      centerLineMat: centerLineMat,
    );
  }

  /// Debug hot-reload helper: swaps Blender-backed `Stage_ArenaDeckFrame` and
  /// `Stage_ArenaPanel` meshes in place after `stage_assets.glb` reloads while
  /// preserving live panel ownership, damage states, and materials.
  void hotReloadBlenderMeshes(Scene scene) {
    final oldDeck = scene.root.getChildByName('arena_blender_deck');
    if (oldDeck != null && deckMat != null && cyanBeamMat != null && redBeamMat != null && centerLineMat != null) {
      final freshDeck = NaviModelAssets.clonePart(
        'Stage_ArenaDeckFrame',
        flipZForward: false,
        reskin: (matName, orig) {
          if (matName.startsWith('Inv_ArenaFrame')) return deckMat!;
          if (matName.startsWith('Inv_CyanGlow')) return cyanBeamMat!;
          if (matName.startsWith('Inv_CrimsonArmor')) return redBeamMat!;
          if (matName.startsWith('Inv_WhiteHot')) return centerLineMat!;
          return orig;
        },
      );
      if (freshDeck != null) {
        freshDeck.name = 'arena_blender_deck';
        scene.root.remove(oldDeck);
        scene.add(freshDeck);
      }
    }

    if (NaviModelAssets.hasAsset('Stage_ArenaPanel')) {
      for (final row in panels) {
        for (final panel in row) {
          final freshTile = NaviModelAssets.clonePart(
            'Stage_ArenaPanel',
            flipZForward: false,
            reskin: (_, _) => panel.material,
          );
          if (freshTile != null) {
            for (final child in List<Node>.of(panel.root.children)) {
              panel.root.remove(child);
            }
            panel.root.add(freshTile);
          }
        }
      }
    }
  }

  void updateAmbient(double elapsedSeconds) {
    // Smoothly glide vertical telemetry light bars along the distant architectural spires
    cubeMesh.updateInstanceTransforms((list) {
      for (var i = 0; i < cubeSeeds.length && i < list.length; i++) {
        final s = cubeSeeds[i];
        final yOff = math.sin(elapsedSeconds * s.speed + s.phase) * 0.85;
        list[i].setFromTranslationRotationScale(
          vm.Vector3(s.basePos.x, s.basePos.y + yOff, s.basePos.z),
          vm.Quaternion.identity(),
          vm.Vector3.all(1.0),
        );
      }
    }, recomputeWinding: false);
  }
}

/// Cybernetic pedestal studio stage used in **Navi Lab** (3D Character Creator)
/// and **PET Assistant** mode!
class NaviStudioStage {
  NaviStudioStage({
    required this.outerRing,
    required this.innerRing,
    required this.accentLight,
    required this.ringMaterial,
    this.bevelDiscMat,
    this.goldTickMat,
  });

  Node outerRing;
  Node innerRing;
  final PointLight accentLight;
  final PhysicallyBasedMaterial ringMaterial;
  final PhysicallyBasedMaterial? bevelDiscMat;
  final PhysicallyBasedMaterial? goldTickMat;

  /// Debug hot-reload helper: replaces the Blender `Stage_StudioPedestal` node
  /// in place when `stage_assets.glb` hot-reloads.
  void hotReloadBlenderPedestal(Scene scene) {
    if (outerRing.name != 'studio_blender_pedestal') return;
    final fresh = NaviModelAssets.clonePart(
      'Stage_StudioPedestal',
      flipZForward: false,
      reskin: (matName, orig) {
        if (matName.startsWith('Inv_PlinthDark') && bevelDiscMat != null) return bevelDiscMat!;
        if (matName.startsWith('Inv_GoldTrim') && goldTickMat != null) return goldTickMat!;
        if (matName.startsWith('Inv_CyanGlow') || matName.startsWith('Inv_AquaTrim')) {
          return ringMaterial;
        }
        return orig;
      },
    );
    if (fresh == null) return;
    fresh
      ..name = 'studio_blender_pedestal'
      ..position = vm.Vector3(0, -0.18, 0);
    scene.root.remove(outerRing);
    scene.add(fresh);
    outerRing = fresh;
    innerRing = fresh;
  }

  static vm.Vector3 _rimLightColor(Color accent) {
    final softened = Color.lerp(accent, const Color(0xFFFFFFFF), 0.38) ?? accent;
    return colorToLinearVec3(softened);
  }

  static NaviStudioStage attachTo(Scene scene, Color accentColor) {
    // Deep neutral-charcoal studio cyclorama backdrop for bold 3D silhouette & material contrast
    final sky = GradientSkySource(
      zenithColor: vm.Vector3(0.014, 0.020, 0.036),
      horizonColor: vm.Vector3(0.036, 0.052, 0.086),
      groundColor: vm.Vector3(0.010, 0.014, 0.028),
      sunDirection: vm.Vector3(0.34, 0.78, -0.50),
      sunColor: vm.Vector3(0.55, 0.72, 0.94),
      sunSharpness: 140.0,
    );

    // High-realism 3:1 studio contrast: on WebGL2, skip expensive full-screen GTAO raymarch
    // while keeping full native resolution, crisp PBR Neutral grading, and restrained bloom.
    scene.environmentSettings = EnvironmentSettings(
      skybox: Skybox(sky),
      toneMapping: ToneMappingMode.pbrNeutral,
      environmentIntensity: kIsWeb ? 0.90 : 0.94,
      exposure: 1.06,
      colorGradingEnabled: true,
      contrast: 1.09,
      saturation: 1.06,
      bloomEnabled: true,
      bloomThreshold: 1.38,
      bloomIntensity: 0.10,
      bloomScatter: 0.42,
      vignetteEnabled: true,
      vignetteIntensity: 0.22,
      ambientOcclusionEnabled: !kIsWeb,
      ambientOcclusionMethod: AmbientOcclusionMethod.groundTruth,
      ambientOcclusionRadius: 0.16,
      ambientOcclusionIntensity: 0.48,
      ambientOcclusionPower: 1.25,
      ambientOcclusionDirectLightAffect: 0.16,
      ambientOcclusionMultiBounce: 0.65,
    );

    // 1. Sculptural 35-deg front-3/4 portrait key light (carves clean soft nose/lip/chin/cheek form without blacking out eyes!)
    scene.directionalLight = DirectionalLight(
      direction: vm.Vector3(-0.38, -0.58, 0.72).normalized(),
      color: vm.Vector3(1.0, 0.98, 0.94),
      intensity: kIsWeb ? 3.05 : 2.90,
      castsShadow: !kIsWeb,
      shadowCascadeCount: 2,
      shadowMaxDistance: 9.0,
      shadowMapResolution: 2048,
      shadowDepthBias: 0.008,
      shadowNormalBias: 0.016,
      shadowSoftness: 0.08,
      shadowFilter: DirectionalShadowFilter.bilinearPcf,
      shadowAmbientStrength: 0.50,
      contactShadows: false,
    );

    // 2 & 3. Broad studio key & restrained cool-neutral fill (preserves warm 3D sculptural shading across nose & cheeks)
    final keySoftboxPos = vm.Vector3(2.4, 2.15, -2.25);
    final fillSoftboxPos = vm.Vector3(-2.5, 1.55, -2.15);
    if (kIsWeb) {
      scene.add(
        Node(name: 'studio_key_specular')
          ..position = keySoftboxPos
          ..addComponent(
            PointLightComponent(
              PointLight(
                color: vm.Vector3(1.0, 0.98, 0.94),
                intensity: 3.6,
                range: 10.5,
                falloffExponent: 1.45,
                radius: 1.15,
              ),
            ),
          ),
      );
      scene.add(
        Node(name: 'studio_fill_light')
          ..position = fillSoftboxPos
          ..addComponent(
            PointLightComponent(
              PointLight(
                color: vm.Vector3(0.98, 0.93, 0.88),
                intensity: 2.05,
                range: 11.0,
                falloffExponent: 1.45,
                radius: 1.25,
              ),
            ),
          ),
      );
    } else {
      scene.add(
        Node(name: 'studio_key_softbox')
          ..position = keySoftboxPos
          ..rotation = _aimLocalZ(keySoftboxPos, vm.Vector3(0.0, 1.05, 0.0))
          ..addComponent(
            RectAreaLightComponent(
              RectAreaLight(
                color: vm.Vector3(1.0, 0.98, 0.94),
                intensity: 3.6,
                width: 2.2,
                height: 2.8,
                range: 10.0,
              ),
            ),
          ),
      );
      scene.add(
        Node(name: 'studio_fill_softbox')
          ..position = fillSoftboxPos
          ..rotation = _aimLocalZ(fillSoftboxPos, vm.Vector3(0.0, 1.05, 0.0))
          ..addComponent(
            RectAreaLightComponent(
              RectAreaLight(
                color: vm.Vector3(0.98, 0.93, 0.88),
                intensity: 2.05,
                width: 2.4,
                height: 2.6,
                range: 10.5,
              ),
            ),
          ),
      );
    }

    // 4. Broad accent-tinted back-rim light carving helmet dome, hair spikes & cape without harsh pin-dots
    final accentLight = PointLight(
      color: _rimLightColor(accentColor),
      intensity: 4.8,
      range: 10.5,
      falloffExponent: 1.50,
      radius: 0.85,
    );
    scene.add(
      Node(name: 'studio_rim_light')
        ..position = vm.Vector3(1.25, 2.35, 2.25)
        ..addComponent(PointLightComponent(accentLight)),
    );

    // Extra back-kicker & lower bounce on native (web stays crisp at 3 punctual lights total)
    if (!kIsWeb) {
      scene.add(
        Node(name: 'studio_back_kicker')
          ..position = vm.Vector3(-1.65, 1.95, 2.05)
          ..addComponent(
            PointLightComponent(
              PointLight(
                color: vm.Vector3(0.56, 0.80, 1.0),
                intensity: 3.1,
                range: 9.0,
                falloffExponent: 1.60,
                radius: 0.35,
              ),
            ),
          ),
      );
      scene.add(
        Node(name: 'studio_bounce_light')
          ..position = vm.Vector3(0.0, 0.22, -1.40)
          ..addComponent(
            PointLightComponent(
              PointLight(
                color: vm.Vector3(0.66, 0.82, 1.0),
                intensity: 0.72,
                range: 6.0,
                falloffExponent: 1.85,
                radius: 0.45,
              ),
            ),
          ),
      );
    }

    // Museum-grade stationary circular statue pedestal (brushed-metal pad + stepped navy disc + gold ticks)
    final centerPadMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF0A1428))
      ..metallicFactor = 0.62
      ..roughnessFactor = kIsWeb ? 0.20 : 0.24
      ..clearcoat = kIsWeb ? 0.0 : 0.50
      ..clearcoatRoughness = 0.16;
    final upperDeckMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF112348))
      ..metallicFactor = 0.36
      ..roughnessFactor = kIsWeb ? 0.25 : 0.30
      ..clearcoat = kIsWeb ? 0.0 : 0.40
      ..clearcoatRoughness = 0.20;
    final bevelDiscMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF142A56))
      ..metallicFactor = 0.38
      ..roughnessFactor = kIsWeb ? 0.24 : 0.28
      ..clearcoat = kIsWeb ? 0.0 : 0.42
      ..clearcoatRoughness = 0.20;
    final metalTrimMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF1E2D46))
      ..metallicFactor = 0.82
      ..roughnessFactor = 0.22
      ..clearcoat = kIsWeb ? 0.0 : 0.32
      ..clearcoatRoughness = 0.18;
    final footingMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF091328))
      ..metallicFactor = 0.52
      ..roughnessFactor = 0.32;
    final goldTickMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFFFFC410))
      ..emissiveFactor = colorToHdrVec4(const Color(0xFFFFB800), intensity: 0.20)
      ..metallicFactor = 0.34
      ..roughnessFactor = 0.22
      ..clearcoat = kIsWeb ? 0.0 : 0.48
      ..clearcoatRoughness = 0.15;
    final ringMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(accentColor)
      ..emissiveFactor = colorToHdrVec4(accentColor, intensity: 0.48)
      ..metallicFactor = 0.20
      ..roughnessFactor = 0.24;

    // Use Blender `Stage_StudioPedestal` (1 single mesh draw call!) when preloaded!
    final blenderPedestal = NaviModelAssets.clonePart(
      'Stage_StudioPedestal',
      flipZForward: false,
      reskin: (matName, orig) {
        if (matName.startsWith('Inv_PlinthDark')) return bevelDiscMat;
        if (matName.startsWith('Inv_GoldTrim')) return goldTickMat;
        if (matName.startsWith('Inv_CyanGlow') || matName.startsWith('Inv_AquaTrim')) {
          return ringMat;
        }
        return orig;
      },
    );
    if (blenderPedestal != null) {
      // Blender pedestal top sits at Z = 0.18; shift down -0.18 so standing pad is flush at Y = 0.0!
      blenderPedestal
        ..name = 'studio_blender_pedestal'
        ..position = vm.Vector3(0, -0.18, 0);
      scene.add(blenderPedestal);

      if (kIsWeb) {
        final outerShadowMat = PhysicallyBasedMaterial()
          ..baseColorFactor = vm.Vector4(0.008, 0.012, 0.024, 0.34)
          ..metallicFactor = 0.0
          ..roughnessFactor = 0.96
          ..alphaMode = AlphaMode.blend;
        scene.add(
          Node(
            name: 'pedestal_web_contact_shadow_outer',
            mesh: Mesh(
              CylinderGeometry(bottomRadius: 0.42, topRadius: 0.42, height: 0.001, radialSegments: 24),
              outerShadowMat,
            ),
          )..position = vm.Vector3(0.01, 0.002, 0.01),
        );
      }

      return NaviStudioStage(
        outerRing: blenderPedestal,
        innerRing: blenderPedestal,
        accentLight: accentLight,
        ringMaterial: ringMat,
        bevelDiscMat: bevelDiscMat,
        goldTickMat: goldTickMat,
      );
    }

    final pedSegs = kIsWeb ? 36 : 48;

    // Recessed brushed-metal standing pad (top face flush at y = 0.0 for crisp foot shadows & sheen)
    scene.add(
      Node(
        name: 'pedestal_center_pad',
        mesh: Mesh(
          CylinderGeometry(bottomRadius: 0.72, topRadius: 0.70, height: 0.028, radialSegments: pedSegs),
          centerPadMat,
        ),
      )..position = vm.Vector3(0, -0.014, 0),
    );

    // Lightweight soft grounded contact shadow discs on WebGL2 (replaces heavy 2x2048px shadow passes)
    if (kIsWeb) {
      final outerShadowMat = PhysicallyBasedMaterial()
        ..baseColorFactor = vm.Vector4(0.008, 0.012, 0.024, 0.34)
        ..metallicFactor = 0.0
        ..roughnessFactor = 0.96
        ..alphaMode = AlphaMode.blend;
      final innerShadowMat = PhysicallyBasedMaterial()
        ..baseColorFactor = vm.Vector4(0.004, 0.006, 0.014, 0.42)
        ..metallicFactor = 0.0
        ..roughnessFactor = 0.96
        ..alphaMode = AlphaMode.blend;
      scene.add(
        Node(
          name: 'pedestal_web_contact_shadow_outer',
          mesh: Mesh(
            CylinderGeometry(bottomRadius: 0.44, topRadius: 0.44, height: 0.001, radialSegments: 24),
            outerShadowMat,
          ),
        )..position = vm.Vector3(0.02, 0.0012, 0.02),
      );
      scene.add(
        Node(
          name: 'pedestal_web_contact_shadow_inner',
          mesh: Mesh(
            CylinderGeometry(bottomRadius: 0.27, topRadius: 0.27, height: 0.001, radialSegments: 24),
            innerShadowMat,
          ),
        )..position = vm.Vector3(0.01, 0.0028, 0.01),
      );
    }

    // Upper stepped navy deck collar framing the standing pad
    scene.add(
      Node(
        name: 'pedestal_upper_deck',
        mesh: Mesh(
          CylinderGeometry(bottomRadius: 0.94, topRadius: 0.90, height: 0.052, radialSegments: pedSegs),
          upperDeckMat,
        ),
      )..position = vm.Vector3(0, -0.028, 0),
    );

    // Machined metallic bezel collars cradling the inlaid accent light channels
    scene.add(
      Node(
        name: 'pedestal_inner_bezel',
        mesh: Mesh(
          TorusGeometry(radius: 0.72, tubeRadius: 0.015, radialSegments: pedSegs, tubularSegments: 10),
          metalTrimMat,
        ),
      )..position = vm.Vector3(0, -0.004, 0),
    );
    scene.add(
      Node(
        name: 'pedestal_outer_bezel',
        mesh: Mesh(
          TorusGeometry(radius: 0.97, tubeRadius: 0.018, radialSegments: pedSegs, tubularSegments: 10),
          metalTrimMat,
        ),
      )..position = vm.Vector3(0, -0.030, 0),
    );

    // Main beveled circular statue disc (compact so navy bevel & gold ticks stay in default framing)
    const bevelBottomR = 1.24;
    const bevelTopR = 1.02;
    const bevelHeight = 0.15;
    const bevelMidY = -0.105;
    scene.add(
      Node(
        name: 'pedestal_bevel_disc',
        mesh: Mesh(
          CylinderGeometry(
            bottomRadius: bevelBottomR,
            topRadius: bevelTopR,
            height: bevelHeight,
            radialSegments: pedSegs,
          ),
          bevelDiscMat,
        ),
      )..position = vm.Vector3(0, bevelMidY, 0),
    );

    // Lower dark brushed-metal footing lip (spans y = -0.22 to -0.18)
    scene.add(
      Node(
        name: 'pedestal_footing',
        mesh: Mesh(
          CylinderGeometry(bottomRadius: 1.30, topRadius: 1.26, height: 0.04, radialSegments: pedSegs),
          footingMat,
        ),
      )..position = vm.Vector3(0, -0.20, 0),
    );

    // Crisp golden bevel tick segments wrapped evenly around the outer sloped rim (stationary)
    const tickCount = 16;
    const bevelMidR = (bevelBottomR + bevelTopR) * 0.5;
    final slopeTilt = math.atan2(bevelBottomR - bevelTopR, bevelHeight);
    final normalR = math.cos(slopeTilt);
    final normalY = math.sin(slopeTilt);
    final tickMesh = InstancedMesh(
      geometry: CuboidGeometry(vm.Vector3(0.155, 0.064, 0.022)),
      material: goldTickMat,
    );
    final pitchQuat = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), -slopeTilt);
    for (var i = 0; i < tickCount; i++) {
      final angle = (i / tickCount) * math.pi * 2.0;
      final r = bevelMidR + 0.005 * normalR;
      final y = bevelMidY + 0.005 * normalY;
      final pos = vm.Vector3(math.sin(angle) * r, y, math.cos(angle) * r);
      final rot = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), angle) * pitchQuat;
      tickMesh.addInstance(vm.Matrix4.compose(pos, rot, vm.Vector3.all(1.0)));
    }
    scene.add(
      Node(name: 'pedestal_bevel_ticks')
        ..addComponent(InstancedMeshComponent(tickMesh)),
    );

    // Sleek recessed LED outer seam ring nestled inside the machined outer bezel (stationary)
    final outerRing = Node(
      name: 'pedestal_outer_ring',
      mesh: Mesh(
        TorusGeometry(radius: 0.97, tubeRadius: 0.010, radialSegments: pedSegs, tubularSegments: 10),
        ringMat,
      ),
    )..position = vm.Vector3(0, -0.022, 0);
    scene.add(outerRing);

    // Subtle crisp LED inner ring framing the brushed-metal standing pad (stationary)
    final innerRing = Node(
      name: 'pedestal_inner_ring',
      mesh: Mesh(
        TorusGeometry(radius: 0.72, tubeRadius: 0.008, radialSegments: pedSegs, tubularSegments: 10),
        ringMat,
      ),
    )..position = vm.Vector3(0, 0.002, 0);
    scene.add(innerRing);

    return NaviStudioStage(
      outerRing: outerRing,
      innerRing: innerRing,
      accentLight: accentLight,
      ringMaterial: ringMat,
    );
  }

  void updateAccent(Color color) {
    accentLight.color = _rimLightColor(color);
    ringMaterial.baseColorFactor = colorToLinearVec4(color);
    ringMaterial.emissiveFactor = colorToHdrVec4(color, intensity: 0.48);
  }

  void animate(double elapsedSeconds) {
    // Pedestal and rings remain stationary.
  }
}
