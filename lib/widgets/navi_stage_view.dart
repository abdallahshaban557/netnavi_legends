import 'dart:math' as math;
import 'package:flutter_scene/scene.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vector_math/vector_math.dart' as vm;
import 'package:netnavi_legends/models/assistant_models.dart';
import 'package:netnavi_legends/models/navi_models.dart';
import 'package:netnavi_legends/scene/cyber_arena_builder.dart';
import 'package:netnavi_legends/scene/navi_mesh_builder.dart';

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
    this.cameraTargetY = 0.82,
    this.overlayBottom,
  });

  final NetNaviProfile profile;
  final NaviEmote emote;
  final int emoteVersion;
  final bool autoRotate;
  final bool interactive;
  final double cameraDistance;
  final double cameraTargetY;
  final Widget? overlayBottom;

  @override
  State<NaviStageView> createState() => _NaviStageViewState();
}

class _NaviStageViewState extends State<NaviStageView> {
  final Scene _scene = Scene();
  bool _ready = false;
  Object? _initError;

  NaviStudioStage? _stage;
  NaviRig? _rig;

  double _yaw = 0.28;
  double _pitch = 0.16;
  double _distance = 3.2;
  bool _dragging = false;

  double _elapsed = 0.0;
  double _emoteTimer = 0.0;
  NaviEmote _activeEmote = NaviEmote.idle;

  @override
  void initState() {
    super.initState();
    _distance = widget.cameraDistance;
    _activeEmote = widget.emote;
    _initScene();
  }

  Future<void> _initScene() async {
    try {
      await Scene.initializeStaticResources();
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

  void _rebuildNaviRig(NetNaviProfile profile) {
    if (_rig != null) {
      _scene.root.remove(_rig!.root);
    }
    final nextRig = NaviMeshBuilder.build(profile);
    // Rotate Navi by PI around Y so its front (+Z local) faces the -Z camera cleanly.
    nextRig.root.rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), math.pi);
    nextRig.root.position = vm.Vector3(0, 0.0, 0);
    _scene.add(nextRig.root);
    _rig = nextRig;
    _stage?.updateAccent(profile.glowColor);
  }

  @override
  void didUpdateWidget(covariant NaviStageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_ready && _visualSignature(oldWidget.profile) != _visualSignature(widget.profile)) {
      _rebuildNaviRig(widget.profile);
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
      '${p.id}|${p.helmet.index}|${p.chassis.index}|${p.weapon.index}|'
      '${p.backModule.index}|${p.element.index}|${p.primaryColorValue}|'
      '${p.secondaryColorValue}|${p.glowColorValue}|'
      '${p.metallic.toStringAsFixed(2)}|${p.roughness.toStringAsFixed(2)}';

  void _onTick(Duration elapsed, double dt) {
    final safeDt = dt.clamp(0.0, 0.05);
    _elapsed += safeDt;

    if (widget.autoRotate && !_dragging) {
      _yaw += safeDt * 0.34;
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

    final view = SceneView(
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
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        if (widget.interactive)
          GestureDetector(
            onPanStart: (_) => _dragging = true,
            onPanEnd: (_) => _dragging = false,
            onPanCancel: () => _dragging = false,
            onPanUpdate: (details) {
              _yaw -= details.delta.dx * 0.012;
              _pitch = (_pitch + details.delta.dy * 0.008).clamp(-0.22, 0.72);
            },
            child: view,
          )
        else
          view,
        if (widget.interactive)
          Positioned(
            top: 10,
            right: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xAA071326),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0x5500E5FF)),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.threed_rotation, size: 14, color: Color(0xFF00E5FF)),
                  SizedBox(width: 5),
                  Text(
                    'DRAG TO ORBIT',
                    style: TextStyle(
                      color: Color(0xFF9BE7FF),
                      fontSize: 10,
                      letterSpacing: 1.1,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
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
