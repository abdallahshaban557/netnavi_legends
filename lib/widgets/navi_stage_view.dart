import 'dart:math' as math;
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_scene/scene.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vector_math/vector_math.dart' as vm;
import 'package:netnavi_legends/models/assistant_models.dart';
import 'package:netnavi_legends/models/navi_models.dart';
import 'package:netnavi_legends/scene/cyber_arena_builder.dart';
import 'package:netnavi_legends/scene/navi_mesh_builder.dart';
import 'package:netnavi_legends/scene/navi_model_assets.dart';

/// Interactive 3D `flutter_scene` viewer that renders a custom [NetNaviProfile]
/// on an illuminated cyber-pedestal with drag-to-orbit, zoom, and live emotes.
class NaviStageView extends StatefulWidget {
  const NaviStageView({
    super.key,
    required this.profile,
    this.emote = NaviEmote.idle,
    this.emoteVersion = 0,
    this.autoRotate = true,
    this.interactive = true,
    this.cameraDistance = 3.2,
    this.cameraTargetY = 0.88,
    this.overlayBottom,
    this.swipeOnCharacterChange = false,
    this.transitionDirection = 1,
    this.onHorizontalSwipe,
  });

  final NetNaviProfile profile;
  final NaviEmote emote;
  final int emoteVersion;
  final bool autoRotate;
  final bool interactive;
  final double cameraDistance;
  final double cameraTargetY;
  final Widget? overlayBottom;
  final bool swipeOnCharacterChange;
  final int transitionDirection;
  final ValueChanged<int>? onHorizontalSwipe;

  @override
  State<NaviStageView> createState() => _NaviStageViewState();
}

class _NaviStageViewState extends State<NaviStageView> {
  final Scene _scene = Scene();
  bool _ready = false;
  Object? _initError;

  NaviStudioStage? _stage;
  NaviRig? _rig;
  NaviRig? _exitingRig;

  // Small LRU cache of built NaviRigs keyed by visual signature so cycling
  // between Aero/Crimson/Phantom in Character Select is instant (0ms rebuild &
  // zero GPU buffer re-uploads; flutter_scene retains GPU buffers on unmount).
  final Map<String, NaviRig> _rigCache = {};
  static const int _maxCachedRigs = 4;

  // 3D swipe-away / slide-in transition state
  double _transitionProgress = 1.0;
  static const double _transitionDuration = 0.36;
  int _activeTransitionDir = 1;
  vm.Vector3 _exitStartPos = vm.Vector3.zero();
  double _exitStartScale = 1.0;
  Color _fromAccentColor = const Color(0xFF00E5FF);
  Color _toAccentColor = const Color(0xFF00E5FF);

  double _yaw = 0.28;
  double _pitch = 0.16;
  double _distance = 3.2;
  bool _dragging = false;
  double _panStartTime = 0.0;
  double _panTotalDx = 0.0;
  double _panTotalDy = 0.0;
  double _panStartYaw = 0.28;
  double _panStartPitch = 0.16;
  bool _resetCameraToHero = false;

  double _elapsed = 0.0;
  double _emoteTimer = 0.0;
  NaviEmote _activeEmote = NaviEmote.idle;

  @override
  void initState() {
    super.initState();
    _distance = widget.cameraDistance;
    _activeEmote = widget.emote;
    if (kDebugMode) {
      NaviModelAssets.reloadVersion.addListener(_onAssetsHotReloaded);
    }
    _initScene();
  }

  void _onAssetsHotReloaded() {
    if (!mounted || !_ready) return;
    _stage?.hotReloadBlenderPedestal(_scene);
    if (_exitingRig != null) {
      _scene.root.remove(_exitingRig!.root);
      _exitingRig = null;
    }
    if (_rig != null) {
      _scene.root.remove(_rig!.root);
      _rig = null;
    }
    _rigCache.clear();
    _transitionProgress = 1.0;
    _rebuildNaviRig(widget.profile);
  }

  Future<void> _initScene() async {
    try {
      await Scene.initializeStaticResources();
      await NaviModelAssets.preload();
      if (!mounted) return;
      _stage = NaviStudioStage.attachTo(_scene, widget.profile.glowColor);
      _rebuildNaviRig(widget.profile);
      setState(() {
        _ready = true;
        _initError = null;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _initError = e);
      }
    }
  }

  NaviRig _obtainRig(NetNaviProfile profile) {
    final sig = _visualSignature(profile);
    final cached = _rigCache.remove(sig);
    if (cached != null) {
      // Promote to most-recently-used and restore full visibility cleanly
      _rigCache[sig] = cached;
      cached.root.visible = true;
      cached.bodyPivot.visible = true;
      cached.baseRingNode.visible = true;
      return cached;
    }

    final built = NaviMeshBuilder.build(profile);
    _rigCache[sig] = built;
    // Evict oldest inactive rig if cache exceeds limit
    while (_rigCache.length > _maxCachedRigs) {
      String? evictKey;
      for (final entry in _rigCache.entries) {
        if (!identical(entry.value, _rig) &&
            !identical(entry.value, _exitingRig) &&
            !identical(entry.value, built)) {
          evictKey = entry.key;
          break;
        }
      }
      if (evictKey == null) break;
      _rigCache.remove(evictKey);
    }
    return built;
  }

  void _rebuildNaviRig(NetNaviProfile profile, {bool animateSwipe = false, int direction = 1}) {
    final nextRig = _obtainRig(profile);
    if (identical(nextRig, _rig)) {
      _stage?.updateAccent(profile.glowColor);
      return;
    }
    // If user rapidly cycled back to the rig currently whipping away, detach it cleanly first
    if (identical(nextRig, _exitingRig)) {
      _scene.root.remove(_exitingRig!.root);
      _exitingRig = null;
    }
    // Rotate Navi by PI around Y so its front (+Z local) faces the -Z camera cleanly.
    nextRig.root.rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), math.pi);

    if (animateSwipe && _rig != null) {
      // Remove any previously exiting rig if user cycles rapidly
      if (_exitingRig != null) {
        _scene.root.remove(_exitingRig!.root);
      }
      _exitingRig = _rig;
      _exitStartPos = _exitingRig!.root.position.clone();
      _exitStartScale = _exitingRig!.root.scale.x;

      _activeTransitionDir = direction >= 0 ? 1 : -1;
      _transitionProgress = 0.0;
      _fromAccentColor = _toAccentColor;
      _toAccentColor = profile.glowColor;

      final screenRight = _screenRightVector();
      final forward = _horizontalForwardVector();
      nextRig.root.position = screenRight * (_activeTransitionDir * 5.2) - forward * 0.35;
      nextRig.root.scale = vm.Vector3.all(0.72);
      nextRig.root.rotation = vm.Quaternion.axisAngle(
        vm.Vector3(0, 1, 0),
        math.pi + _activeTransitionDir * 0.45,
      );
      _scene.add(nextRig.root);
      _rig = nextRig;
    } else {
      if (_exitingRig != null) {
        _scene.root.remove(_exitingRig!.root);
        _exitingRig = null;
      }
      if (_rig != null) {
        _scene.root.remove(_rig!.root);
      }
      nextRig.root.position = vm.Vector3.zero();
      nextRig.root.scale = vm.Vector3.all(1.0);
      _scene.add(nextRig.root);
      _rig = nextRig;
      _transitionProgress = 1.0;
      _fromAccentColor = profile.glowColor;
      _toAccentColor = profile.glowColor;
      _stage?.updateAccent(profile.glowColor);
    }
  }

  vm.Vector3 _screenRightVector() => vm.Vector3(-math.cos(_yaw), 0.0, math.sin(_yaw));

  vm.Vector3 _horizontalForwardVector() => vm.Vector3(math.sin(_yaw), 0.0, math.cos(_yaw));

  @override
  void didUpdateWidget(covariant NaviStageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_ready && _visualSignature(oldWidget.profile) != _visualSignature(widget.profile)) {
      final switchedCharacter = oldWidget.profile.id != widget.profile.id;
      _rebuildNaviRig(
        widget.profile,
        animateSwipe: widget.swipeOnCharacterChange && switchedCharacter,
        direction: widget.transitionDirection,
      );
    }
    if (oldWidget.emoteVersion != widget.emoteVersion ||
        oldWidget.emote != widget.emote) {
      _activeEmote = widget.emote;
      _emoteTimer = widget.emote == NaviEmote.focusSync ? 9999.0 : 2.2;
    }
    if (oldWidget.cameraDistance != widget.cameraDistance) {
      _distance = widget.cameraDistance;
    }
  }

  String _visualSignature(NetNaviProfile p) =>
      '${p.id}|${p.helmet.index}|${p.chassis.index}|'
      '${p.backModule.index}|${p.primaryColorValue}|'
      '${p.secondaryColorValue}|${p.glowColorValue}|'
      '${p.metallic.toStringAsFixed(2)}|${p.roughness.toStringAsFixed(2)}';

  void _onTick(Duration elapsed, double dt) {
    final safeDt = dt.clamp(0.0, 0.05);
    _elapsed += safeDt;

    if (widget.autoRotate && !_dragging) {
      _yaw += safeDt * 0.34;
    }

    if (_resetCameraToHero && !_dragging) {
      final k = 1.0 - math.exp(-10.0 * safeDt);
      _yaw += (0.28 - _yaw) * k;
      _pitch += (0.16 - _pitch) * k;
      if ((_yaw - 0.28).abs() < 0.005 && (_pitch - 0.16).abs() < 0.005) {
        _yaw = 0.28;
        _pitch = 0.16;
        _resetCameraToHero = false;
      }
    }

    if (_transitionProgress < 1.0) {
      _transitionProgress = (_transitionProgress + safeDt / _transitionDuration).clamp(0.0, 1.0);
      final t = _transitionProgress;
      // Snappy whip-away curve for outgoing fighter + crisp ease-out settle for incoming fighter
      final tOut = 1.0 - math.pow(1.0 - t, 2.3).toDouble();
      final tIn = 1.0 - math.pow(1.0 - t, 3.2).toDouble();
      final dir = _activeTransitionDir.toDouble();
      final screenRight = _screenRightVector();
      final forward = _horizontalForwardVector();

      if (_exitingRig != null) {
        final exitTarget = -screenRight * (dir * 5.2) + forward * 0.65;
        _exitingRig!.root.position = _exitStartPos + (exitTarget - _exitStartPos) * tOut;
        final exitScale = _exitStartScale + (0.60 - _exitStartScale) * tOut;
        _exitingRig!.root.scale = vm.Vector3.all(exitScale);
        _exitingRig!.root.rotation = vm.Quaternion.euler(
          math.pi - dir * 0.55 * tOut,
          0.0,
          dir * 0.16 * tOut,
        );
        _exitingRig!.animate(time: _elapsed, dt: safeDt);
      }

      if (_rig != null) {
        final enterStart = screenRight * (dir * 5.2) - forward * 0.35;
        final enterPos = enterStart * (1.0 - tIn);
        // Subtle heroic hop arc as the incoming fighter lands on the pedestal
        enterPos.y = math.sin(tIn * math.pi) * 0.14;
        _rig!.root.position = enterPos;
        final enterScale = 0.72 + 0.28 * tIn;
        _rig!.root.scale = vm.Vector3.all(enterScale);
        _rig!.root.rotation = vm.Quaternion.euler(
          math.pi + dir * 0.45 * (1.0 - tIn),
          0.0,
          -dir * 0.12 * (1.0 - tIn),
        );
      }

      final blendedAccent = Color.lerp(_fromAccentColor, _toAccentColor, tIn) ?? _toAccentColor;
      _stage?.updateAccent(blendedAccent);

      if (_transitionProgress >= 1.0) {
        if (_exitingRig != null) {
          _scene.root.remove(_exitingRig!.root);
          _exitingRig = null;
        }
        if (_rig != null) {
          _rig!.root.position = vm.Vector3.zero();
          _rig!.root.scale = vm.Vector3.all(1.0);
          _rig!.root.rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), math.pi);
        }
        _stage?.updateAccent(_toAccentColor);
      }
    }

    if (_activeEmote != NaviEmote.focusSync && _emoteTimer > 0) {
      _emoteTimer = (_emoteTimer - safeDt).clamp(0.0, 10.0);
      if (_emoteTimer <= 0) {
        _activeEmote = NaviEmote.idle;
      }
    }

    _stage?.animate(_elapsed);
    _rig?.animate(
      time: _elapsed,
      dt: safeDt,
      emote: _activeEmote,
      emoteTimer: _emoteTimer,
      chargeRatio: _activeEmote == NaviEmote.charge ? 0.85 : 0.0,
    );
  }

  PerspectiveCamera _buildCamera(Duration _) {
    final cosPitch = math.cos(_pitch);
    final x = -math.sin(_yaw) * cosPitch * _distance;
    final y = widget.cameraTargetY + math.sin(_pitch) * _distance;
    final z = -math.cos(_yaw) * cosPitch * _distance;
    return PerspectiveCamera(
      position: vm.Vector3(x, y, z),
      target: vm.Vector3(0, widget.cameraTargetY, 0),
    );
  }

  @override
  void dispose() {
    if (kDebugMode) {
      NaviModelAssets.reloadVersion.removeListener(_onAssetsHotReloaded);
    }
    _rigCache.clear();
    _rig = null;
    _exitingRig = null;
    _scene.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_initError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, color: Colors.amberAccent, size: 36),
              const SizedBox(height: 8),
              Text(
                '3D Engine init failed:\n$_initError',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
              const SizedBox(height: 10),
              FilledButton(
                onPressed: _initScene,
                child: const Text('Retry 3D Render'),
              ),
            ],
          ),
        ),
      );
    }

    if (!_ready) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: Color(0xFF00E5FF)),
            SizedBox(height: 12),
            Text(
              'SYNCHRONIZING 3D NAVI MATRIX...',
              style: TextStyle(
                color: Color(0xFF00E5FF),
                fontSize: 11,
                letterSpacing: 1.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      );
    }

    final view = RepaintBoundary(
      child: SceneView(
        _scene,
        cameraBuilder: _buildCamera,
        onTick: _onTick,
        errorBuilder: (context, error, retry) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Scene Error: $error', style: const TextStyle(color: Colors.redAccent)),
              const SizedBox(height: 8),
              FilledButton(onPressed: retry, child: const Text('Retry')),
            ],
          ),
        ),
      ),
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        if (widget.interactive)
          GestureDetector(
            onPanStart: (_) {
              _dragging = true;
              _resetCameraToHero = false;
              _panStartTime = _elapsed;
              _panTotalDx = 0.0;
              _panTotalDy = 0.0;
              _panStartYaw = _yaw;
              _panStartPitch = _pitch;
            },
            onPanEnd: (details) {
              _dragging = false;
              if (widget.onHorizontalSwipe != null) {
                final panDuration = _elapsed - _panStartTime;
                final vx = details.velocity.pixelsPerSecond.dx;
                final vy = details.velocity.pixelsPerSecond.dy;
                final isQuickSwipe = panDuration < 0.38 &&
                    _panTotalDx.abs() > 44 &&
                    _panTotalDx.abs() > _panTotalDy.abs() * 1.5 &&
                    (vx.abs() > 480 || (_panTotalDx.abs() > 110 && vx.abs() > vy.abs() * 1.4));
                if (isQuickSwipe) {
                  // Undo the brief orbit jitter from the swipe and re-center smoothly
                  _yaw = _panStartYaw;
                  _pitch = _panStartPitch;
                  _resetCameraToHero = true;
                  // Swipe left (dx < 0) advances to next (+1); swipe right (dx > 0) goes to previous (-1)
                  final swipeDir = _panTotalDx < 0 ? 1 : -1;
                  widget.onHorizontalSwipe!(swipeDir);
                }
              }
            },
            onPanCancel: () => _dragging = false,
            onPanUpdate: (details) {
              _panTotalDx += details.delta.dx;
              _panTotalDy += details.delta.dy;
              _yaw -= details.delta.dx * 0.012;
              _pitch = (_pitch + details.delta.dy * 0.008).clamp(-0.22, 0.72);
            },
            child: view,
          )
        else
          view,
        if (widget.overlayBottom != null)
          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: widget.overlayBottom!,
          ),
      ],
    );
  }
}
