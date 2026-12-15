import 'dart:math' as math;
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

/// Preloads and caches all modular Blender 3D asset packs compiled by
/// `flutter_scene`'s build hook (`hook/build.dart`):
///
/// - `assets/models/aero_netnavi.glb`      — 14 articulated NetNavi base limbs (`Part_*`)
/// - `assets/models/navi_accessories.glb`  — Helmet crests, Back modules, Mega Buster morph (`Acc_*`)
/// - `assets/models/battle_assets.glb`     — Arm weapons, Projectiles, Elemental & Combat VFX (`Vfx_*`)
/// - `assets/models/stage_assets.glb`      — Studio Pedestal, Cyber Arena Deck & Beveled Panel (`Stage_*`)
///
/// Every game instance clones preloaded template nodes synchronously (sharing
/// heavy GPU geometry & texture buffers across the roster and battle entities)
/// while reskinning per-instance PBR materials cleanly by material name.
class NaviModelAssets {
  NaviModelAssets._();

  static const String baseModelAssetPath = 'assets/models/aero_netnavi.glb';
  static const String accessoriesAssetPath = 'assets/models/navi_accessories.glb';
  static const String battleAssetsPath = 'assets/models/battle_assets.glb';
  static const String stageAssetsPath = 'assets/models/stage_assets.glb';

  static Future<void>? _loadFuture;
  static bool _baseLoaded = false;
  static final Map<String, Node> _assets = {};

  /// Whether the 14-limb Blender master character base is loaded & ready.
  static bool get isLoaded => _baseLoaded && _assets.containsKey('Part_Torso');

  /// Returns whether a named Blender asset (`Part_*`, `Acc_*`, `Vfx_*`, `Stage_*`)
  /// is preloaded and ready for synchronous cloning.
  static bool hasAsset(String name) => _assets.containsKey(name);

  /// Idempotently preloads all 4 Blender `.glb` asset packs in parallel so
  /// character, weapon, VFX, and stage builders run synchronously at 0 ms cost.
  static Future<void> preload() {
    if (_baseLoaded) return Future<void>.value();
    return _loadFuture ??= _doLoadAll();
  }

  static Future<void> _doLoadAll() async {
    await Future.wait([
      _loadPack(baseModelAssetPath, requiredPrefixes: const ['Part_'], markBase: true),
      _loadPack(accessoriesAssetPath, requiredPrefixes: const ['Acc_']),
      _loadPack(battleAssetsPath, requiredPrefixes: const ['Vfx_']),
      _loadPack(stageAssetsPath, requiredPrefixes: const ['Stage_']),
    ]);
    if (!_baseLoaded) {
      _loadFuture = null;
    }
  }

  static Future<void> _loadPack(
    String assetPath, {
    required List<String> requiredPrefixes,
    bool markBase = false,
  }) async {
    try {
      final root = await loadScene(assetPath);
      var count = 0;
      void walk(Node n) {
        if (n.mesh != null) {
          final cleanName = n.name.split('.').first;
          if (requiredPrefixes.any(cleanName.startsWith)) {
            _assets[cleanName] = n;
            count++;
          }
        }
        for (final child in n.children) {
          walk(child);
        }
      }

      walk(root);
      if (markBase && count >= 14) {
        _baseLoaded = true;
      }
    } catch (e) {
      debugPrint('NaviModelAssets: could not load $assetPath ($e); using procedural fallback.');
    }
  }

  /// Clones a single named Blender asset (`Part_*`, `Acc_*`, `Vfx_*`, `Stage_*`)
  /// centered at its exported origin, optionally rotating 180° around Y so
  /// Blender's forward (`-Y`) aligns with `flutter_scene`'s `+Z` forward axis,
  /// and reskins its material slots via [reskin].
  static Node? clonePart(
    String assetName, {
    bool flipZForward = true,
    Material Function(String materialName, Material original)? reskin,
  }) {
    final template = _assets[assetName];
    if (template == null) return null;

    // `flutter_scene`'s glTF importer negates Z when converting right-handed
    // glTF to native space; a 180° Y rotation restores exact `+Z` forward
    // orientation for forward-facing Blender assets.
    final cloned = template.clone(recursive: false)
      ..localTransform = flipZForward
          ? vm.Matrix4.compose(
              vm.Vector3.zero(),
              vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), math.pi),
              vm.Vector3.all(1.0),
            )
          : vm.Matrix4.identity();
    final mesh = cloned.mesh;
    if (mesh != null && reskin != null) {
      for (final prim in mesh.primitives) {
        final orig = prim.material;
        prim.material = reskin(orig.name, orig);
      }
    }
    return cloned;
  }
}
