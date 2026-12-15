import 'dart:math' as math;
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

/// Preloads and caches the articulated Blender 3D base NetNavi model
/// (`assets/models/aero_netnavi.glb`) compiled by `flutter_scene`'s build hook.
///
/// Every character instance clones the 14 per-limb template nodes synchronously
/// (sharing GPU geometry & 1024×1024 UV face/eye textures across the entire
/// roster) and reassigns per-character PBR materials cleanly by material name.
class NaviModelAssets {
  NaviModelAssets._();

  static const String baseModelAssetPath = 'assets/models/aero_netnavi.glb';

  static Future<void>? _loadFuture;
  static bool _loaded = false;
  static final Map<String, Node> _parts = {};

  /// Whether the 14-limb Blender master character template is loaded & ready.
  static bool get isLoaded => _loaded && _parts.isNotEmpty;

  /// Idempotently preloads `assets/models/aero_netnavi.glb` into memory so
  /// [NaviMeshBuilder.build] can construct characters synchronously at 0 ms cost.
  static Future<void> preload() {
    if (_loaded) return Future<void>.value();
    return _loadFuture ??= _doLoad();
  }

  static Future<void> _doLoad() async {
    try {
      final root = await loadScene(baseModelAssetPath);
      final discovered = <String, Node>{};
      void walk(Node n) {
        if (n.name.startsWith('Part_') && n.mesh != null) {
          discovered[n.name] = n;
        }
        for (final child in n.children) {
          walk(child);
        }
      }

      walk(root);
      if (discovered.length >= 14) {
        _parts
          ..clear()
          ..addAll(discovered);
        _loaded = true;
      } else {
        debugPrint(
          'NaviModelAssets: expected 14 Part_* limbs in $baseModelAssetPath, '
          'found ${discovered.length}: ${discovered.keys.join(', ')}',
        );
      }
    } catch (e) {
      debugPrint('NaviModelAssets: could not load $baseModelAssetPath ($e); using procedural fallback.');
      _loadFuture = null;
    }
  }

  /// Clones a single named Blender limb (`Part_Torso`, `Part_HeadFace`, etc.)
  /// with its vertices centered on the joint pivot and rotated 180° around Y so
  /// Blender's forward axis aligns with `flutter_scene`'s `+Z` forward axis,
  /// then reskins its material slots via [reskin].
  static Node? clonePart(
    String partName, {
    required Material Function(String materialName, Material original) reskin,
  }) {
    final template = _parts[partName];
    if (template == null) return null;

    // `flutter_scene`'s glTF importer negates Z when converting right-handed
    // glTF to its native space; a 180° Y rotation restores exact `+Z` forward
    // orientation for every limb (note: this also mirrors local X -> -X, so
    // Blender `NegX` limbs mount onto `+X` right pivots and `PosX` onto `-X`).
    final cloned = template.clone(recursive: false)
      ..localTransform = vm.Matrix4.compose(
        vm.Vector3.zero(),
        vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), math.pi),
        vm.Vector3.all(1.0),
      );
    final mesh = cloned.mesh;
    if (mesh != null) {
      for (final prim in mesh.primitives) {
        final orig = prim.material;
        prim.material = reskin(orig.name, orig);
      }
    }
    return cloned;
  }
}
