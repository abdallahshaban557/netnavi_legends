import 'dart:math' as math;
import 'package:flutter_scene/scene.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vector_math/vector_math.dart' as vm;
import 'package:netnavi_legends/models/navi_models.dart';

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

  bool? _lastIsPlayer;
  PanelState? _lastState;
  int _lastWarnBucket = -1;

  void applyVisual({
    required bool isPlayerSide,
    required PanelState state,
    required double warningIntensity,
  }) {
    final warnBucket = (warningIntensity * 6).round();
    if (_lastIsPlayer == isPlayerSide &&
        _lastState == state &&
        _lastWarnBucket == warnBucket) {
      return;
    }
    _lastIsPlayer = isPlayerSide;
    _lastState = state;
    _lastWarnBucket = warnBucket;

    final baseY = state == PanelState.broken ? -0.34 : 0.08;
    root.position = vm.Vector3(
      CyberArenaStage.colToX(col),
      baseY,
      CyberArenaStage.rowToZ(row),
    );
    root.rotation = state == PanelState.cracked
        ? vm.Quaternion.euler(0.05, 0.06, -0.04)
        : vm.Quaternion.identity();

    if (state == PanelState.broken) {
      material.baseColorFactor = colorToLinearVec4(const Color(0xFF070C18));
      material.emissiveFactor = vm.Vector4(0, 0, 0, 1);
      return;
    }

    final baseColor = isPlayerSide
        ? const Color(0xFF144B8A)
        : const Color(0xFF8C1E35);
    final rimColor = isPlayerSide
        ? const Color(0xFF00C2E8)
        : const Color(0xFFE83A5E);

    if (warningIntensity > 0.05) {
      material.baseColorFactor = colorToLinearVec4(const Color(0xFFFFC400));
      material.emissiveFactor = colorToHdrVec4(
        const Color(0xFFFFEA00),
        intensity: 0.65 + warningIntensity * 0.45,
      );
    } else if (state == PanelState.cracked) {
      material.baseColorFactor = colorToLinearVec4(
        Color.lerp(baseColor, const Color(0xFF6D4C41), 0.45)!,
      );
      material.emissiveFactor = colorToHdrVec4(
        const Color(0xFFFF9100),
        intensity: 0.25,
      );
    } else {
      material.baseColorFactor = colorToLinearVec4(baseColor);
      material.emissiveFactor = colorToHdrVec4(rimColor, intensity: 0.14);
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
  });

  static const int rows = 3;
  static const int cols = 6;
  static const double tileSpacing = 1.42;
  static const double tileSize = 1.30;

  final List<List<ArenaPanelVisual>> panels;
  final InstancedMesh cubeMesh;
  final List<({vm.Vector3 basePos, double phase, double speed})> cubeSeeds;

  static double colToX(int col) => (col - (cols - 1) / 2.0) * tileSpacing;
  static double rowToZ(int row) => (row - (rows - 1) / 2.0) * tileSpacing;
  static vm.Vector3 gridToWorld(int row, int col, {double y = 0.16}) =>
      vm.Vector3(colToX(col), y, rowToZ(row));

  static CyberArenaStage attachTo(Scene scene) {
    // Stylized cyber-void gradient sky
    final sky = GradientSkySource(
      zenithColor: vm.Vector3(0.015, 0.035, 0.10),
      horizonColor: vm.Vector3(0.03, 0.10, 0.22),
      groundColor: vm.Vector3(0.01, 0.02, 0.05),
      sunDirection: vm.Vector3(0.25, 0.72, 0.55),
      sunColor: vm.Vector3(0.7, 1.0, 1.4),
      sunSharpness: 180.0,
    );
    scene.skybox = Skybox(sky);

    // Subtle, controlled bloom so 3D geometry & silhouettes stay sharp
    scene.environmentSettings = EnvironmentSettings(
      toneMapping: ToneMappingMode.aces,
      exposure: 1.0,
      bloomEnabled: true,
      bloomThreshold: 1.45,
      bloomIntensity: 0.09,
      bloomScatter: 0.42,
      vignetteEnabled: true,
      vignetteIntensity: 0.20,
    );

    scene.directionalLight = DirectionalLight(
      direction: vm.Vector3(-0.25, -1.0, 0.45),
      color: vm.Vector3(0.92, 0.96, 1.0),
      intensity: 2.6,
      castsShadow: false,
    );

    // Single dark metallic deck chassis supporting all 18 elevated panels
    final deckMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF091224))
      ..metallicFactor = 0.72
      ..roughnessFactor = 0.35;
    scene.add(
      Node(
        name: 'arena_deck',
        mesh: Mesh(
          CuboidGeometry(vm.Vector3(cols * tileSpacing + 0.45, 0.14, rows * tileSpacing + 0.45)),
          deckMat,
        ),
      )..position = vm.Vector3(0, -0.09, 0),
    );

    // Subtle neon border frame beams (front and back rails)
    final cyanBeamMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF00C8E6))
      ..emissiveFactor = colorToHdrVec4(const Color(0xFF00D4FF), intensity: 0.65);
    final redBeamMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFFE83A5E))
      ..emissiveFactor = colorToHdrVec4(const Color(0xFFFF2E63), intensity: 0.65);

    for (final zPos in [-2.38, 2.38]) {
      scene.add(
        Node(mesh: Mesh(CuboidGeometry(vm.Vector3(4.35, 0.06, 0.08)), cyanBeamMat))
          ..position = vm.Vector3(-2.22, -0.04, zPos),
      );
      scene.add(
        Node(mesh: Mesh(CuboidGeometry(vm.Vector3(4.35, 0.06, 0.08)), redBeamMat))
          ..position = vm.Vector3(2.22, -0.04, zPos),
      );
    }

    // 18 individual elevated cyber panels (1 draw call per tile)
    final tileGeo = CuboidGeometry(vm.Vector3(tileSize, 0.14, tileSize));
    final panels = List.generate(rows, (r) {
      return List.generate(cols, (c) {
        final isLeft = c < 3;
        final mat = PhysicallyBasedMaterial()
          ..metallicFactor = 0.38
          ..roughnessFactor = 0.32;

        final panelRoot = Node(
          name: 'panel_${r}_$c',
          mesh: Mesh(tileGeo, mat),
        );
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

    // Instanced background cyber-network towers (1 draw call!)
    final towerMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF0E2346))
      ..metallicFactor = 0.65
      ..roughnessFactor = 0.32
      ..emissiveFactor = colorToHdrVec4(const Color(0xFF0088CC), intensity: 0.08);
    final towersInstanced = InstancedMesh(
      geometry: CuboidGeometry(vm.Vector3(0.58, 1.0, 0.58)),
      material: towerMat,
    );
    final rng = math.Random(42);
    for (var i = 0; i < 12; i++) {
      final angle = (i / 12.0) * math.pi * 2.0;
      final dist = 9.8 + rng.nextDouble() * 4.0;
      final x = math.cos(angle) * dist;
      final z = math.sin(angle) * dist;
      if (z < -3.5 && x.abs() < 4.5) continue;
      final height = 3.2 + rng.nextDouble() * 4.8;
      final m = vm.Matrix4.compose(
        vm.Vector3(x, height * 0.2 - 2.0, z),
        vm.Quaternion.identity(),
        vm.Vector3(1.0, height, 1.0),
      );
      towersInstanced.addInstance(m);
    }
    scene.add(Node(name: 'cyber_towers')..addComponent(InstancedMeshComponent(towersInstanced)));

    // Instanced floating data cubes (1 draw call!)
    final cubeMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF00C8E6))
      ..emissiveFactor = colorToHdrVec4(const Color(0xFF00D4FF), intensity: 0.65);
    final cubeMesh = InstancedMesh(
      geometry: CuboidGeometry(vm.Vector3(0.32, 0.32, 0.32)),
      material: cubeMat,
    );
    final cubeSeeds = <({vm.Vector3 basePos, double phase, double speed})>[];
    for (var i = 0; i < 14; i++) {
      final pos = vm.Vector3(
        (rng.nextDouble() - 0.5) * 14.0,
        1.4 + rng.nextDouble() * 3.8,
        3.8 + rng.nextDouble() * 6.5,
      );
      cubeSeeds.add((
        basePos: pos,
        phase: rng.nextDouble() * math.pi * 2,
        speed: 0.6 + rng.nextDouble() * 0.8,
      ));
      cubeMesh.addInstance(vm.Matrix4.translation(pos));
    }
    scene.add(Node(name: 'data_cubes')..addComponent(InstancedMeshComponent(cubeMesh)));

    return CyberArenaStage(
      panels: panels,
      cubeMesh: cubeMesh,
      cubeSeeds: cubeSeeds,
    );
  }

  void updateAmbient(double elapsedSeconds) {
    cubeMesh.updateInstanceTransforms((list) {
      for (var i = 0; i < cubeSeeds.length && i < list.length; i++) {
        final s = cubeSeeds[i];
        final yOff = math.sin(elapsedSeconds * s.speed + s.phase) * 0.35;
        list[i].setFromTranslationRotationScale(
          vm.Vector3(s.basePos.x, s.basePos.y + yOff, s.basePos.z),
          vm.Quaternion.euler(elapsedSeconds * s.speed * 0.7, elapsedSeconds * s.speed, 0),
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
    required this.orbitCubes,
  });

  final Node outerRing;
  final Node innerRing;
  final PointLight accentLight;
  final PhysicallyBasedMaterial ringMaterial;
  final List<({Node node, double radius, double angle, double height})> orbitCubes;

  static NaviStudioStage attachTo(Scene scene, Color accentColor) {
    final sky = GradientSkySource(
      zenithColor: vm.Vector3(0.015, 0.032, 0.085),
      horizonColor: vm.Vector3(0.035, 0.09, 0.19),
      groundColor: vm.Vector3(0.01, 0.02, 0.045),
      sunDirection: vm.Vector3(0.3, 0.8, -0.5),
      sunColor: vm.Vector3(0.6, 0.9, 1.2),
      sunSharpness: 160.0,
    );
    scene.skybox = Skybox(sky);

    // Studio ACES tone mapping + subtle ambient occlusion + restrained bloom for realistic PBR depth
    scene.environmentSettings = EnvironmentSettings(
      toneMapping: ToneMappingMode.aces,
      exposure: 1.04,
      bloomEnabled: true,
      bloomThreshold: 1.45,
      bloomIntensity: 0.08,
      bloomScatter: 0.40,
      vignetteEnabled: true,
      vignetteIntensity: 0.20,
      ambientOcclusionEnabled: true,
      ambientOcclusionRadius: 0.25,
      ambientOcclusionIntensity: 0.90,
      ambientOcclusionPower: 1.4,
    );

    // Crisp warm-neutral studio key light with real-time shadows for 3D depth
    scene.directionalLight = DirectionalLight(
      direction: vm.Vector3(-0.42, -0.78, 0.48),
      color: vm.Vector3(1.0, 0.97, 0.93),
      intensity: 2.85,
      castsShadow: true,
    );

    // High-contrast back rim light (carves sculpted silhouette & bevel highlights)
    final accentLight = PointLight(
      color: colorToLinearVec3(accentColor),
      intensity: 4.5,
      range: 9.0,
      falloffExponent: 1.65,
    );
    scene.add(
      Node(name: 'studio_rim_light')
        ..position = vm.Vector3(1.4, 2.35, 2.0)
        ..addComponent(PointLightComponent(accentLight)),
    );
    // Cool left fill light for soft metallic gradients
    scene.add(
      Node(name: 'studio_fill_light')
        ..position = vm.Vector3(-2.1, 1.5, -1.9)
        ..addComponent(
          PointLightComponent(
            PointLight(
              color: vm.Vector3(0.58, 0.80, 1.0),
              intensity: 3.0,
              range: 9.0,
              falloffExponent: 1.7,
            ),
          ),
        ),
    );
    // Warm front-right specular catch-light to pop clearcoat armor & facial contours
    scene.add(
      Node(name: 'studio_catch_light')
        ..position = vm.Vector3(2.0, 1.85, -1.6)
        ..addComponent(
          PointLightComponent(
            PointLight(
              color: vm.Vector3(1.0, 0.93, 0.86),
              intensity: 2.2,
              range: 8.5,
              falloffExponent: 1.8,
            ),
          ),
        ),
    );
    // Subtle lower pedestal bounce light
    scene.add(
      Node(name: 'studio_bounce_light')
        ..position = vm.Vector3(0.0, 0.22, -1.05)
        ..addComponent(
          PointLightComponent(
            PointLight(
              color: vm.Vector3(0.52, 0.82, 1.0),
              intensity: 1.25,
              range: 5.5,
              falloffExponent: 2.0,
            ),
          ),
        ),
    );

    // Sleek cyber pedestal
    final pedestalMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF0C182E))
      ..metallicFactor = 0.75
      ..roughnessFactor = 0.30;
    final trimMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(const Color(0xFF1A2C4E))
      ..metallicFactor = 0.62
      ..roughnessFactor = 0.38;
    final ringMat = PhysicallyBasedMaterial()
      ..baseColorFactor = colorToLinearVec4(accentColor)
      ..emissiveFactor = colorToHdrVec4(accentColor, intensity: 0.70)
      ..metallicFactor = 0.15
      ..roughnessFactor = 0.28;

    scene.add(
      Node(
        mesh: Mesh(
          CylinderGeometry(bottomRadius: 1.25, topRadius: 1.08, height: 0.16, radialSegments: 32),
          pedestalMat,
        ),
      )..position = vm.Vector3(0, -0.10, 0),
    );
    scene.add(
      Node(
        mesh: Mesh(
          CylinderGeometry(bottomRadius: 1.48, topRadius: 1.38, height: 0.08, radialSegments: 32),
          trimMat,
        ),
      )..position = vm.Vector3(0, -0.22, 0),
    );

    final outerRing = Node(
      mesh: Mesh(
        TorusGeometry(radius: 1.15, tubeRadius: 0.022, radialSegments: 32, tubularSegments: 12),
        ringMat,
      ),
    )..position = vm.Vector3(0, -0.01, 0);
    scene.add(outerRing);

    final innerRing = Node(
      mesh: Mesh(
        TorusGeometry(radius: 0.78, tubeRadius: 0.016, radialSegments: 28, tubularSegments: 10),
        ringMat,
      ),
    )..position = vm.Vector3(0, 0.01, 0);
    scene.add(innerRing);

    // Floating holographic data crystals orbiting the pedestal
    final orbitCubes =
        <({Node node, double radius, double angle, double height})>[];
    final crystalGeo = IcosphereGeometry(radius: 0.068, subdivisions: 0);
    for (var i = 0; i < 6; i++) {
      final angle = (i / 6.0) * math.pi * 2.0;
      final radius = 1.42 + (i.isEven ? 0.16 : 0.0);
      final height = 0.45 + (i % 3) * 0.42;
      final node = Node(mesh: Mesh(crystalGeo, ringMat))
        ..position = vm.Vector3(math.cos(angle) * radius, height, math.sin(angle) * radius);
      scene.add(node);
      orbitCubes.add((node: node, radius: radius, angle: angle, height: height));
    }

    return NaviStudioStage(
      outerRing: outerRing,
      innerRing: innerRing,
      accentLight: accentLight,
      ringMaterial: ringMat,
      orbitCubes: orbitCubes,
    );
  }

  void updateAccent(Color color) {
    accentLight.color = colorToLinearVec3(color);
    ringMaterial.baseColorFactor = colorToLinearVec4(color);
    ringMaterial.emissiveFactor = colorToHdrVec4(color, intensity: 0.70);
  }

  void animate(double elapsedSeconds) {
    outerRing.rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), elapsedSeconds * 0.5);
    innerRing.rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), -elapsedSeconds * 0.9);
    for (var i = 0; i < orbitCubes.length; i++) {
      final c = orbitCubes[i];
      final a = c.angle + elapsedSeconds * 0.45;
      final y = c.height + math.sin(elapsedSeconds * 2.0 + i) * 0.12;
      c.node.position = vm.Vector3(math.cos(a) * c.radius, y, math.sin(a) * c.radius);
      c.node.rotation = vm.Quaternion.euler(elapsedSeconds * 1.2, elapsedSeconds * 1.6, 0);
    }
  }
}
