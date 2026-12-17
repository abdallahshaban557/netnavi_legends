import 'dart:math' as math;
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/services.dart';
import 'package:flutter_scene/scene.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vector_math/vector_math.dart' as vm;
import 'package:netnavi_legends/battle/battle_engine.dart';
import 'package:netnavi_legends/models/battle_chips.dart';
import 'package:netnavi_legends/models/navi_models.dart';
import 'package:netnavi_legends/scene/cyber_arena_builder.dart';
import 'package:netnavi_legends/scene/navi_model_assets.dart';
import 'package:netnavi_legends/widgets/game_ui.dart';

class BattleResult {
  const BattleResult({
    required this.player1Won,
    required this.rewardZenny,
  });
  final bool player1Won;
  final int rewardZenny;
}

class BattleScreen extends StatefulWidget {
  const BattleScreen({
    super.key,
    required this.player1,
    required this.player2,
    required this.isLocalPvp,
    this.aiDifficulty = 2,
    this.rewardZenny = 150,
  });

  final NetNaviProfile player1;
  final NetNaviProfile player2;
  final bool isLocalPvp;
  final int aiDifficulty;
  final int rewardZenny;

  @override
  State<BattleScreen> createState() => _BattleScreenState();
}

class _BattleScreenState extends State<BattleScreen> {
  final Scene _scene = Scene();
  final FocusNode _focusNode = FocusNode();

  bool _ready = false;
  Object? _error;
  NetBattleEngine? _engine;

  bool _showingChipSelect = false;
  final List<int> _selectedHandIndices = [];
  final ValueNotifier<int> _hudTick = ValueNotifier<int>(0);
  double _uiSyncAccumulator = 0.0;
  String _lastHudSig = '';

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onHardwareKey);
    if (kDebugMode) {
      NaviModelAssets.reloadVersion.addListener(_onAssetsHotReloaded);
    }
    _initArena();
  }

  void _onAssetsHotReloaded() {
    if (!mounted || !_ready) return;
    _engine?.hotReloadModels();
  }

  bool _onHardwareKey(KeyEvent event) {
    if (!mounted) return false;
    return _handleKeyEvent(_focusNode, event) == KeyEventResult.handled;
  }

  Future<void> _initArena() async {
    try {
      await Scene.initializeStaticResources();
      await NaviModelAssets.preload();
      if (!mounted) return;
      _scene.renderQuality.tier = RenderQualityTier.medium;
      final stage = CyberArenaStage.attachTo(_scene);
      final engine = NetBattleEngine(
        scene: _scene,
        stage: stage,
        player1Profile: widget.player1,
        player2Profile: widget.player2,
        isLocalPvp: widget.isLocalPvp,
        aiDifficulty: widget.aiDifficulty,
      );
      setState(() {
        _engine = engine;
        _ready = true;
        _error = null;
        _showingChipSelect = engine.awaitingOpeningChips;
        _selectedHandIndices.clear();
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focusNode.requestFocus();
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  String _computeHudSignature(NetBattleEngine e) {
    final p1 = e.p1;
    final p2 = e.p2;
    final nextChipId = p1.chipQueue.isEmpty ? '' : p1.chipQueue.first.id;
    final activeBanner = e.bannerTimer > 0 ? e.bannerText : '';
    return '${p1.hp}|${p1.barrierHp}|${p1.stunTimer > 0}|'
        '${(p1.exGauge * 50).round()}|${p1.charging}|${(p1.chargeRatio * 20).round()}|'
        '${p1.chipQueue.length}|$nextChipId|'
        '${p2.hp}|${p2.barrierHp}|${p2.stunTimer > 0}|${(p2.exGauge * 50).round()}|'
        '${(e.customGauge * 100).round()}|${e.isCustomReady}|'
        '${e.awaitingOpeningChips}|${e.paused}|$activeBanner|'
        '${e.popups.length}|${e.battleOver}|${e.isDeathSequenceFinished}|${e.player1Won}';
  }

  void _onTick(Duration elapsed, double dt) {
    final engine = _engine;
    if (engine == null) return;
    engine.update(dt);

    // Dirty-checked HUD refresh: only notify when visible HUD state actually
    // changes (or at ~20Hz while floating combat popups are actively animating),
    // avoiding unnecessary CanvasKit/WebGL2 2D shadow repaints on quiet frames!
    _uiSyncAccumulator += dt;
    if (!mounted) return;
    final sig = _computeHudSignature(engine);
    final stateChanged = sig != _lastHudSig;
    final animatePopups = engine.popups.isNotEmpty && _uiSyncAccumulator >= 0.05;
    if (stateChanged || animatePopups) {
      _lastHudSig = sig;
      _uiSyncAccumulator = 0.0;
      _hudTick.value++;
    }
  }

  PerspectiveCamera _buildCamera(Duration elapsed) {
    final t = elapsed.inMicroseconds / 1e6;
    final swayX = math.sin(t * 0.45) * 0.25;
    final swayY = math.cos(t * 0.35) * 0.08;
    return PerspectiveCamera(
      position: vm.Vector3(swayX, 4.95 + swayY, -7.65),
      target: vm.Vector3(0, 0.55, 0.20),
    );
  }

  void _openCustomSelect() {
    final engine = _engine;
    if (engine == null || !engine.isCustomReady || _showingChipSelect) return;
    engine.openCustomChipScreen();
    setState(() {
      _showingChipSelect = true;
      _selectedHandIndices.clear();
    });
  }

  void _toggleHandChip(int index) {
    final engine = _engine;
    if (engine == null) return;
    setState(() {
      if (_selectedHandIndices.contains(index)) {
        _selectedHandIndices.remove(index);
      } else {
        final selectedChips =
            _selectedHandIndices.map((i) => engine.customHand[i]).toList();
        final candidate = engine.customHand[index];
        if (BattleChipCatalog.canSelectTogether(candidate, selectedChips)) {
          _selectedHandIndices.add(index);
        }
      }
    });
  }

  void _confirmChips() {
    final engine = _engine;
    if (engine == null) return;
    final chosen = _selectedHandIndices.map((i) => engine.customHand[i]).toList();
    engine.confirmSelectedChips(chosen);
    _lastHudSig = '';
    setState(() {
      _showingChipSelect = false;
      _selectedHandIndices.clear();
    });
    _hudTick.value++;
    _focusNode.requestFocus();
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    final engine = _engine;
    if (engine == null || engine.battleOver) return KeyEventResult.ignored;

    final key = event.logicalKey;
    final isDown = event is KeyDownEvent;
    final isUp = event is KeyUpEvent;

    if (_showingChipSelect || engine.awaitingOpeningChips) {
      if (isDown && (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.space)) {
        _confirmChips();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }
    if (engine.paused) return KeyEventResult.ignored;

    // Player 1 Controls: WASD + Space (Buster/Charge) + E (Chip) + Q (EX) + Tab/C (Custom)
    if (isDown) {
      if (key == LogicalKeyboardKey.keyW) {
        engine.moveFighter(engine.p1, 1, 0);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyS) {
        engine.moveFighter(engine.p1, -1, 0);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyA) {
        engine.moveFighter(engine.p1, 0, -1);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyD) {
        engine.moveFighter(engine.p1, 0, 1);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.space || key == LogicalKeyboardKey.keyJ) {
        engine.setCharging(engine.p1, true);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyE || key == LogicalKeyboardKey.keyK) {
        engine.useNextChip(engine.p1);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyQ || key == LogicalKeyboardKey.keyL) {
        engine.useExAbility(engine.p1);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.tab || key == LogicalKeyboardKey.keyC) {
        _openCustomSelect();
        return KeyEventResult.handled;
      }

      // If 1P mode, also allow Arrow Keys for Player 1!
      if (!widget.isLocalPvp) {
        if (key == LogicalKeyboardKey.arrowUp) {
          engine.moveFighter(engine.p1, 1, 0);
          return KeyEventResult.handled;
        }
        if (key == LogicalKeyboardKey.arrowDown) {
          engine.moveFighter(engine.p1, -1, 0);
          return KeyEventResult.handled;
        }
        if (key == LogicalKeyboardKey.arrowLeft) {
          engine.moveFighter(engine.p1, 0, -1);
          return KeyEventResult.handled;
        }
        if (key == LogicalKeyboardKey.arrowRight) {
          engine.moveFighter(engine.p1, 0, 1);
          return KeyEventResult.handled;
        }
      } else {
        // Local 2P PvP: Arrow Keys + Enter (Buster/Charge) + ShiftRight/Slash (Chip) + Period (EX)
        if (key == LogicalKeyboardKey.arrowUp) {
          engine.moveFighter(engine.p2, 1, 0);
          return KeyEventResult.handled;
        }
        if (key == LogicalKeyboardKey.arrowDown) {
          engine.moveFighter(engine.p2, -1, 0);
          return KeyEventResult.handled;
        }
        if (key == LogicalKeyboardKey.arrowLeft) {
          engine.moveFighter(engine.p2, 0, -1);
          return KeyEventResult.handled;
        }
        if (key == LogicalKeyboardKey.arrowRight) {
          engine.moveFighter(engine.p2, 0, 1);
          return KeyEventResult.handled;
        }
        if (key == LogicalKeyboardKey.enter) {
          engine.setCharging(engine.p2, true);
          return KeyEventResult.handled;
        }
        if (key == LogicalKeyboardKey.shiftRight || key == LogicalKeyboardKey.slash) {
          engine.useNextChip(engine.p2);
          return KeyEventResult.handled;
        }
        if (key == LogicalKeyboardKey.period) {
          engine.useExAbility(engine.p2);
          return KeyEventResult.handled;
        }
      }
    }

    if (isUp) {
      if (key == LogicalKeyboardKey.space || key == LogicalKeyboardKey.keyJ) {
        engine.setCharging(engine.p1, false);
        return KeyEventResult.handled;
      }
      if (widget.isLocalPvp && key == LogicalKeyboardKey.enter) {
        engine.setCharging(engine.p2, false);
        return KeyEventResult.handled;
      }
    }

    return KeyEventResult.ignored;
  }

  void _finishAndExit() {
    final engine = _engine;
    final won = engine?.player1Won ?? false;
    Navigator.of(context).pop(
      BattleResult(player1Won: won, rewardZenny: widget.rewardZenny),
    );
  }

  void _rematch() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<BattleResult>(
        builder: (_) => BattleScreen(
          player1: widget.player1,
          player2: widget.player2,
          isLocalPvp: widget.isLocalPvp,
          aiDifficulty: widget.aiDifficulty,
          rewardZenny: widget.rewardZenny,
        ),
      ),
    );
  }

  @override
  void dispose() {
    if (kDebugMode) {
      NaviModelAssets.reloadVersion.removeListener(_onAssetsHotReloaded);
    }
    HardwareKeyboard.instance.removeHandler(_onHardwareKey);
    _hudTick.dispose();
    _focusNode.dispose();
    _scene.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final engine = _engine;

    return Scaffold(
      backgroundColor: const Color(0xFF040812),
      body: Focus(
        focusNode: _focusNode,
        autofocus: true,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Full-bleed 3D flutter_scene Battle Arena (never rebuilt by HUD ticks!)
            if (_error != null)
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('3D Arena Error: $_error', style: const TextStyle(color: Colors.redAccent)),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Return to Character Selection'),
                    ),
                  ],
                ),
              )
            else if (!_ready)
              const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: Color(0xFF00E5FF)),
                    SizedBox(height: 14),
                    Text(
                      'JACKING INTO 3D CYBER ARENA...',
                      style: TextStyle(
                        color: Color(0xFF00E5FF),
                        letterSpacing: 1.8,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              )
            else
              RepaintBoundary(
                child: SceneView(
                  _scene,
                  cameraBuilder: _buildCamera,
                  onTick: _onTick,
                  maxFrameRate: 60,
                ),
              ),

            // Decoupled HUD overlay isolated in its own RepaintBoundary
            if (engine != null)
              RepaintBoundary(
                child: ValueListenableBuilder<int>(
                  valueListenable: _hudTick,
                  builder: (context, _, _) => Stack(
                    fit: StackFit.expand,
                    children: [
                      SafeArea(
                        child: Column(
                          children: [
                            _buildTopHud(engine),
                            const SizedBox(height: 8),
                            if (engine.bannerTimer > 0) _buildBanner(engine.bannerText),
                          ],
                        ),
                      ),
                      ..._buildPopups(engine),
                      if (!engine.battleOver && !_showingChipSelect)
                        Positioned(
                          left: 12,
                          right: 12,
                          bottom: 12,
                          child: SafeArea(
                            top: false,
                            child: _buildBottomControls(engine),
                          ),
                        ),
                      if (_showingChipSelect && !engine.battleOver)
                        _buildChipSelectOverlay(engine),
                      if (engine.isDeathSequenceFinished)
                        _buildBattleOverOverlay(engine),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopHud(NetBattleEngine engine) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Exit button
          IconButton.filledTonal(
            tooltip: 'Jack Out',
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close, size: 18),
            style: IconButton.styleFrom(
              backgroundColor: const Color(0xBB0A162B),
              foregroundColor: Colors.white70,
            ),
          ),
          const SizedBox(width: 8),
          // Player 1 HUD
          Expanded(flex: 11, child: _fighterHudCard(engine.p1, alignRight: false)),
          const SizedBox(width: 10),
          // Prominent Central Custom Gauge (tap or press Tab/C when 100% READY!)
          Expanded(flex: 9, child: _buildCustomGaugeWidget(engine)),
          const SizedBox(width: 10),
          // Player 2 / Rival HUD
          Expanded(flex: 11, child: _fighterHudCard(engine.p2, alignRight: true)),
        ],
      ),
    );
  }

  Widget _fighterHudCard(FighterState f, {required bool alignRight}) {
    final hpRatio = (f.hp / f.maxHp).clamp(0.0, 1.0);
    final hpColor = hpRatio > 0.45
        ? GameColors.emerald
        : (hpRatio > 0.22 ? GameColors.gold : GameColors.crimson);
    final sideAccent = alignRight ? GameColors.crimson : GameColors.cyan;

    return GameHudFrame(
      accentColor: sideAccent,
      borderAlpha: 0.72,
      cutTL: alignRight ? 0 : 12,
      cutTR: alignRight ? 12 : 0,
      cutBR: alignRight ? 0 : 12,
      cutBL: alignRight ? 12 : 0,
      showCornerBrackets: false,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      backgroundColor: const Color(0xD8071326),
      child: Column(
        crossAxisAlignment:
            alignRight ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment:
                alignRight ? MainAxisAlignment.end : MainAxisAlignment.start,
            children: [
              if (!alignRight) ...[
                Icon(f.profile.helmet.icon, size: 15, color: f.profile.glowColor),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(
                  f.profile.name.toUpperCase(),
                  overflow: TextOverflow.ellipsis,
                  style: GameText.display(13.5, color: Colors.white, glowColor: sideAccent),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${f.hp}/${f.maxHp}',
                style: GameText.mono(14, color: hpColor),
              ),
              if (alignRight) ...[
                const SizedBox(width: 6),
                Icon(f.profile.helmet.icon, size: 15, color: f.profile.glowColor),
              ],
            ],
          ),
          const SizedBox(height: 6),
          GameSkewBar(
            value: hpRatio,
            color: hpColor,
            height: 10,
            reverseFill: alignRight,
          ),
          const SizedBox(height: 5),
          Row(
            mainAxisAlignment:
                alignRight ? MainAxisAlignment.end : MainAxisAlignment.start,
            children: [
              Text(
                'EX ${(f.exGauge * 100).round()}%',
                style: GameText.mono(
                  10,
                  color: f.exGauge >= 1.0 ? GameColors.gold : Colors.white60,
                ),
              ),
              if (f.barrierHp > 0) ...[
                const SizedBox(width: 8),
                Text(
                  'SHIELD ${f.barrierHp}',
                  style: GameText.mono(10, color: GameColors.cyan),
                ),
              ],
              if (f.stunTimer > 0) ...[
                const SizedBox(width: 8),
                Text(
                  'STUNNED',
                  style: GameText.mono(10, color: GameColors.gold),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCustomGaugeWidget(NetBattleEngine engine) {
    final ready = engine.isCustomReady;
    final gaugeVal = engine.customGauge.clamp(0.0, 1.0);
    final pct = (gaugeVal * 100).round();
    final accent = ready ? GameColors.emerald : GameColors.cyan;
    final highlightColor = ready ? GameColors.gold : const Color(0xFF7CF8FF);

    return GestureDetector(
      onTap: ready ? _openCustomSelect : null,
      child: GameHudFrame(
        accentColor: ready ? GameColors.gold : accent,
          borderAlpha: ready ? 1.0 : 0.78,
          strokeWidth: ready ? 2.2 : 1.6,
          cutTL: 12,
          cutTR: 12,
          cutBR: 12,
          cutBL: 12,
          showCornerBrackets: false,
          glowShadow: true,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          backgroundColor:
              ready ? const Color(0xEE064430) : const Color(0xE407162E),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            ready ? Icons.bolt : Icons.memory,
                            size: 15,
                            color: ready ? GameColors.gold : accent,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            ready ? 'CUSTOM READY! [TAB]' : 'CUSTOM GAUGE',
                            style: GameText.display(
                              12.0,
                              color: ready ? const Color(0xFFFFF59D) : Colors.white,
                              glowColor: accent,
                              letterSpacing: 1.1,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '$pct%',
                    style: GameText.mono(
                      12.5,
                      color: highlightColor,
                      weight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 7),
              // High-visibility 16px skewed bar with dark track, luminous fill & quarter ticks
              Transform(
                transform: Matrix4.skewX(-0.22),
                alignment: Alignment.center,
                child: Container(
                  height: 16,
                  decoration: BoxDecoration(
                    color: const Color(0xFF061022),
                    border: Border.all(
                      color: ready
                          ? GameColors.gold.withValues(alpha: 0.95)
                          : accent.withValues(alpha: 0.65),
                      width: 1.3,
                    ),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: gaugeVal,
                          heightFactor: 1.0,
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: ready
                                    ? const [
                                        Color(0xFFD8FFE8),
                                        GameColors.emerald,
                                        Color(0xFF00B870),
                                      ]
                                    : const [
                                        Color(0xFFA8FAFF),
                                        GameColors.cyan,
                                        Color(0xFF0084CC),
                                      ],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: accent.withValues(alpha: ready ? 0.85 : 0.65),
                                  blurRadius: ready ? 12 : 8,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      // Subtle 25% / 50% / 75% segmented tick markers for crisp readability
                      Row(
                        children: [
                          const Spacer(),
                          Container(width: 1.2, color: const Color(0x55040B1A)),
                          const Spacer(),
                          Container(width: 1.5, color: const Color(0x77040B1A)),
                          const Spacer(),
                          Container(width: 1.2, color: const Color(0x55040B1A)),
                          const Spacer(),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
    );
  }

  Widget _buildBanner(String text) {
    return GameHudFrame(
      accentColor: GameColors.cyan,
      borderAlpha: 0.85,
      cutTL: 10,
      cutBR: 10,
      showCornerBrackets: false,
      glowShadow: true,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 7),
      backgroundColor: const Color(0xDE051329),
      child: Text(
        text,
        style: GameText.display(13.5, color: const Color(0xFF9BF8FF), glowColor: GameColors.cyan),
      ),
    );
  }

  List<Widget> _buildPopups(NetBattleEngine engine) {
    return [
      for (final p in engine.popups)
        Positioned(
          left: p.isLeftSide ? MediaQuery.of(context).size.width * 0.24 : null,
          right: p.isLeftSide ? null : MediaQuery.of(context).size.width * 0.24,
          top: MediaQuery.of(context).size.height * 0.36 - p.age * 55,
          child: IgnorePointer(
            child: Opacity(
              opacity: (1.0 - p.age / 1.1).clamp(0.0, 1.0),
              child: Text(
                p.text,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: p.color,
                  shadows: const [Shadow(color: Colors.black, blurRadius: 8)],
                ),
              ),
            ),
          ),
        ),
    ];
  }

  Widget _buildBottomControls(NetBattleEngine engine) {
    final nextChip = engine.p1.chipQueue.isNotEmpty ? engine.p1.chipQueue.first : null;
    final exReady = engine.p1.exGauge >= 1.0;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        // Touch D-Pad (also displays WASD hint)
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: const Color(0xBB071326),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0x4400E5FF)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _dpadBtn(Icons.keyboard_arrow_up, () => engine.moveFighter(engine.p1, 1, 0)),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _dpadBtn(Icons.keyboard_arrow_left, () => engine.moveFighter(engine.p1, 0, -1)),
                  const SizedBox(width: 28),
                  _dpadBtn(Icons.keyboard_arrow_right, () => engine.moveFighter(engine.p1, 0, 1)),
                ],
              ),
              _dpadBtn(Icons.keyboard_arrow_down, () => engine.moveFighter(engine.p1, -1, 0)),
            ],
          ),
        ),
        const SizedBox(width: 12),

        // Center Active Chip Queue & Controls legend
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xBB071326),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0x4400E5FF)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text(
                      'CHIP QUEUE:',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF00E5FF),
                        letterSpacing: 1.0,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            if (engine.p1.chipQueue.isEmpty)
                              const Text(
                                'Empty — Wait for Custom Gauge!',
                                style: TextStyle(color: Colors.white38, fontSize: 11),
                              )
                            else
                              for (var i = 0; i < engine.p1.chipQueue.length; i++)
                                Container(
                                  margin: const EdgeInsets.only(right: 6),
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: i == 0
                                        ? const Color(0xFF153864)
                                        : const Color(0xFF0B1930),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: i == 0
                                          ? const Color(0xFF00E5FF)
                                          : Colors.white24,
                                    ),
                                  ),
                                  child: Text(
                                    '${engine.p1.chipQueue[i].name} [${engine.p1.chipQueue[i].code}]',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: i == 0 ? FontWeight.w800 : FontWeight.w500,
                                    ),
                                  ),
                                ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  widget.isLocalPvp
                      ? 'P1: WASD Move • SPACE Buster/Charge • E Chip • Q EX  |  P2: Arrows • ENTER Buster • R-SHIFT Chip • . EX'
                      : 'Keys: WASD/Arrows Move • SPACE Tap Buster / Hold Charge • E Use Chip • Q EX Skill • TAB Custom Screen',
                  style: const TextStyle(color: Colors.white54, fontSize: 10),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),

        // Action Buttons (Hold Buster to Charge, Tap Chip, Tap EX)
        Wrap(
          spacing: 8,
          children: [
            GestureDetector(
              onTapDown: (_) => engine.setCharging(engine.p1, true),
              onTapUp: (_) => engine.setCharging(engine.p1, false),
              onTapCancel: () => engine.setCharging(engine.p1, false),
              child: Builder(
                builder: (context) {
                  final chg = engine.p1.chargeRatio;
                  final isCharging = engine.p1.charging;
                  final isFull = isCharging && chg >= 0.99;
                  final accent = isFull ? const Color(0xFFFFD600) : const Color(0xFF00E5FF);
                  return Container(
                    width: 86,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                    decoration: BoxDecoration(
                      color: isFull
                          ? const Color(0xFF4A3800)
                          : isCharging
                              ? const Color(0xFF004C59)
                              : const Color(0xCC0D2345),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: accent, width: isFull ? 2.2 : 1.5),
                      boxShadow: isCharging
                          ? [
                              BoxShadow(
                                color: accent.withValues(alpha: isFull ? 0.65 : 0.35),
                                blurRadius: isFull ? 16 : 8,
                              ),
                            ]
                          : null,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isFull ? Icons.bolt : Icons.my_location,
                          color: accent,
                          size: 20,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          isFull
                              ? 'MAX 100%'
                              : isCharging
                                  ? 'CHG ${(chg * 100).round()}%'
                                  : 'BUSTER',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            color: isFull ? const Color(0xFFFFF59D) : Colors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: LinearProgressIndicator(
                            value: isCharging ? chg : 0.0,
                            minHeight: 4,
                            backgroundColor: Colors.white12,
                            valueColor: AlwaysStoppedAnimation<Color>(accent),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            InkWell(
              onTap: nextChip != null ? () => engine.useNextChip(engine.p1) : null,
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                decoration: BoxDecoration(
                  color: nextChip != null
                      ? const Color(0xCC12382B)
                      : const Color(0x880B1626),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: nextChip != null ? const Color(0xFF00FFAA) : Colors.white24,
                    width: 1.5,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      nextChip?.icon ?? Icons.style,
                      color: nextChip != null ? const Color(0xFF00FFAA) : Colors.white30,
                      size: 20,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      nextChip?.name ?? 'NO CHIP',
                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
            ),
            InkWell(
              onTap: exReady ? () => engine.useExAbility(engine.p1) : null,
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                decoration: BoxDecoration(
                  color: exReady ? const Color(0xDD5A189A) : const Color(0x880B1626),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: exReady ? const Color(0xFFFFEA00) : Colors.white24,
                    width: 1.5,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      widget.player1.exAbility.icon,
                      color: exReady ? const Color(0xFFFFEA00) : Colors.white30,
                      size: 20,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      exReady ? 'EX READY!' : 'EX ${(engine.p1.exGauge * 100).round()}%',
                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _dpadBtn(IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 34,
        height: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xFF102546),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, size: 20, color: const Color(0xFF80F0FF)),
      ),
    );
  }

  Widget _buildChipSelectOverlay(NetBattleEngine engine) {
    final isOpening = engine.awaitingOpeningChips;
    final selectedChips =
        _selectedHandIndices.map((i) => engine.customHand[i]).toList();

    return Container(
      color: const Color(0xCC030A18),
      alignment: Alignment.center,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 620),
        margin: const EdgeInsets.all(20),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFF0A172E),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isOpening ? GameColors.gold : const Color(0xFF00E5FF),
            width: 2,
          ),
          boxShadow: [
            BoxShadow(
              color: (isOpening ? GameColors.gold : const Color(0xFF00E5FF))
                  .withValues(alpha: 0.32),
              blurRadius: 24,
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  isOpening ? Icons.flash_on : Icons.memory,
                  color: isOpening ? GameColors.gold : const Color(0xFF00FFAA),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isOpening ? 'OPENING CHIP SELECT' : 'CUSTOM CHIP SELECT',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                      letterSpacing: 1.3,
                      color: isOpening ? GameColors.gold : const Color(0xFF00FFAA),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              isOpening
                  ? 'Pick your opening battle chips to start the match! (Same letter code or * wildcards.)'
                  : 'Pick chips sharing the same letter code (or * wildcards) to queue combos!',
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: List.generate(engine.customHand.length, (i) {
                final chip = engine.customHand[i];
                final isPicked = _selectedHandIndices.contains(i);
                final canPick = isPicked ||
                    BattleChipCatalog.canSelectTogether(chip, selectedChips);

                return InkWell(
                  onTap: canPick ? () => _toggleHandChip(i) : null,
                  borderRadius: BorderRadius.circular(12),
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 120),
                    opacity: canPick ? 1.0 : 0.35,
                    child: Container(
                      width: 110,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: isPicked
                            ? const Color(0xFF143C66)
                            : const Color(0xFF0D1D38),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isPicked
                              ? const Color(0xFF00FFAA)
                              : chip.rarity.color.withValues(alpha: 0.55),
                          width: isPicked ? 2.2 : 1.2,
                        ),
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '[${chip.code}]',
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFFFFEA00),
                                ),
                              ),
                              Text(
                                '${chip.damage}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white70,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Icon(chip.icon, size: 24, color: chip.accentColor),
                          const SizedBox(height: 5),
                          Text(
                            chip.name,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          ChipRangeGrid(
                            hitCells: chip.rangePreviewCells,
                            accentColor: chip.accentColor,
                            isSelf: chip.isSelfRange,
                            isLockOn: chip.isLockOnRange,
                            cellSize: 7.5,
                            label: chip.rangeLabel,
                          ),
                          if (isPicked)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                '#${_selectedHandIndices.indexOf(i) + 1}',
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFF00FFAA),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text(
                  'Queued: ${_selectedHandIndices.length} chip(s)',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
                const Spacer(),
                FilledButton.icon(
                  onPressed: _confirmChips,
                  icon: const Icon(Icons.play_arrow),
                  label: Text(isOpening ? 'START BATTLE' : 'EXECUTE'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBattleOverOverlay(NetBattleEngine engine) {
    final won = engine.player1Won ?? false;
    final zenny = won ? widget.rewardZenny : (widget.rewardZenny * 0.25).round();

    return Container(
      color: const Color(0xBB030A18),
      alignment: Alignment.center,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: GameHudFrame(
            accentColor: won ? GameColors.emerald : GameColors.crimson,
            borderAlpha: 0.9,
            strokeWidth: 2.0,
            cutTL: 18,
            cutBR: 18,
            glowShadow: true,
            padding: const EdgeInsets.all(26),
            backgroundColor: const Color(0xEE081428),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  won ? Icons.emoji_events : Icons.shield_outlined,
                  size: 52,
                  color: won ? GameColors.gold : GameColors.crimson,
                ),
                const SizedBox(height: 12),
                Text(
                  widget.isLocalPvp
                      ? (won
                          ? '${widget.player1.name.toUpperCase()} WINS!'
                          : '${widget.player2.name.toUpperCase()} WINS!')
                      : (won ? 'ENEMY DELETED!' : 'NAVI DELETED'),
                  style: GameText.display(
                    26,
                    color: won ? GameColors.emerald : GameColors.crimson,
                    glowColor: won ? GameColors.emerald : GameColors.crimson,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  won
                      ? 'Victory! Earned +$zenny Zenny combat reward.'
                      : 'Good fight! Earned +$zenny Zenny battle data.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const SizedBox(height: 22),
                Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: [
                    GameActionButton(
                      label: 'Rematch',
                      icon: Icons.replay,
                      accentColor: GameColors.cyan,
                      filled: false,
                      compact: true,
                      onPressed: _rematch,
                    ),
                    GameActionButton(
                      label: 'Return to Character Selection',
                      icon: Icons.check,
                      accentColor: won ? GameColors.emerald : GameColors.crimson,
                      filled: true,
                      compact: true,
                      onPressed: _finishAndExit,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
