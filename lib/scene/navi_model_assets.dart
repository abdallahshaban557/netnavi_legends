import 'dart:math' as math;
import 'package:flutter/foundation.dart' show ValueNotifier, debugPrint, kDebugMode;
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

/// Preloads and caches all modular Blender 3D asset packs compiled by
/// `flutter_scene`'s build hook (`hook/build.dart`):
///
/// - `assets/models/aero_netnavi.glb`      — Rigged 14-limb NetNavi base + Blender NLA Actions (`Idle`, `CombatStance`, `BusterAim`, `SwordSlash`, etc.)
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
  static Node? _baseSceneRoot;
  static final Map<String, Node> _packRoots = {};
  static final Map<String, Node> _assets = {};

  /// Increments whenever `flutter_scene` hot-reloads any compiled `.glb` pack
  /// in debug mode (triggered by Hot Reload `r` after re-exporting from Blender).
  /// Active 3D views listen to this notifier to swap in fresh clones in place.
  static final ValueNotifier<int> reloadVersion = ValueNotifier<int>(0);

  /// Whether the 14-limb Blender master character base is loaded & ready.
  static bool get isLoaded => _baseLoaded && _assets.containsKey('Part_Torso');

  /// Whether the loaded Blender character base also includes authored NLA
  /// animations (`Idle`, `CombatStance`, `BusterAim`, `SwordSlash`, etc.).
  static bool get hasAnimatedBase =>
      isLoaded &&
      _baseSceneRoot != null &&
      _baseSceneRoot!.parsedAnimations.isNotEmpty;

  /// Names of all Blender NLA animations bundled in `aero_netnavi.glb`.
  static List<String> get baseAnimationNames =>
      _baseSceneRoot?.parsedAnimations.map((a) => a.name).toList() ?? const [];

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

  static int _indexPackRoot(
    Node root, {
    required List<String> requiredPrefixes,
    required bool markBase,
  }) {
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
      _baseSceneRoot = root;
      _baseLoaded = true;
    }
    return count;
  }

  static Future<void> _loadPack(
    String assetPath, {
    required List<String> requiredPrefixes,
    bool markBase = false,
  }) async {
    try {
      final root = await loadScene(
        assetPath,
        onReload: kDebugMode
            ? (updatedRoot) {
                _packRoots[assetPath] = updatedRoot;
                final count = _indexPackRoot(
                  updatedRoot,
                  requiredPrefixes: requiredPrefixes,
                  markBase: markBase,
                );
                debugPrint(
                  'NaviModelAssets: hot-reloaded $assetPath ($count meshes, '
                  '${updatedRoot.parsedAnimations.length} animations)',
                );
                reloadVersion.value++;
              }
            : null,
      );
      // Keep strong references to every loaded pack root so flutter_scene's
      // HotReloadCoordinator (which tracks roots via WeakReference) continues
      // watching all 4 `.glb` packs across hot reloads.
      _packRoots[assetPath] = root;
      _indexPackRoot(
        root,
        requiredPrefixes: requiredPrefixes,
        markBase: markBase,
      );
    } catch (e) {
      debugPrint('NaviModelAssets: could not load $assetPath ($e); using procedural fallback.');
    }
  }

  /// Clones the full rigged & animated Blender base character tree from
  /// `assets/models/aero_netnavi.glb` (including its `Aero_Armature` bone
  /// hierarchy, 14 `Part_*` meshes, 4 `Socket_*` attachment points, and all
  /// parsed Blender NLA `Animation`s), reskinning every mesh material via
  /// [reskin] while sharing underlying GPU geometry & texture buffers.
  static Node? cloneAnimatedBase({
    Material Function(String materialName, Material original)? reskin,
  }) {
    final template = _baseSceneRoot;
    if (template == null) return null;

    final cloned = template.clone(recursive: true);
    if (reskin != null) {
      void walk(Node n) {
        final mesh = n.mesh;
        if (mesh != null) {
          for (final prim in mesh.primitives) {
            final orig = prim.material;
            prim.material = reskin(orig.name, orig);
          }
        }
        for (final child in n.children) {
          walk(child);
        }
      }

      walk(cloned);
    }
    return cloned;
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
