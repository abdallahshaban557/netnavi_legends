import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:flutter_scene/scene.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vector_math/vector_math.dart' as vm;
import 'package:netnavi_legends/battle/battle_engine.dart';
import 'package:netnavi_legends/models/battle_chips.dart';
import 'package:netnavi_legends/models/navi_models.dart';
import 'package:netnavi_legends/scene/cyber_arena_builder.dart';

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

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onHardwareKey);
    _initArena();
  }

  bool _onHardwareKey(KeyEvent event) {
    if (!mounted) return false;
    return _handleKeyEvent(_focusNode, event) == KeyEventResult.handled;
  }

  Future<void> _initArena() async {
    try {
      await Scene.initializeStaticResources();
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
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focusNode.requestFocus();
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  void _onTick(Duration elapsed, double dt) {
    final engine = _engine;
    if (engine == null) return;
    engine.update(dt);

    // Refresh only the lightweight HUD overlay at ~15Hz; SceneView never rebuilds!
    _uiSyncAccumulator += dt;
    if (_uiSyncAccumulator >= 0.066 && mounted) {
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
    setState(() {
      _showingChipSelect = false;
      _selectedHandIndices.clear();
    });
    _focusNode.requestFocus();
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    final engine = _engine;
    if (engine == null) return KeyEventResult.ignored;

    final key = event.logicalKey;
    final isDown = event is KeyDownEvent;
    final isUp = event is KeyUpEvent;

    if (_showingChipSelect) {
      if (isDown && (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.space)) {
        _confirmChips();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }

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
                      child: const Text('Return to PET'),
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
              SceneView(
                _scene,
                cameraBuilder: _buildCamera,
                onTick: _onTick,
                maxFrameRate: 60,
              ),

            // Decoupled HUD overlay driven by _hudTick
            if (engine != null)
              ValueListenableBuilder<int>(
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
                    if (_showingChipSelect) _buildChipSelectOverlay(engine),
                    if (engine.battleOver) _buildBattleOverOverlay(engine),
                  ],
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
          Expanded(child: _fighterHudCard(engine.p1, alignRight: false)),
          const SizedBox(width: 10),
          // Central Custom Gauge (tap or press Tab/C when full!)
          _buildCustomGaugeWidget(engine),
          const SizedBox(width: 10),
          // Player 2 / Rival HUD
          Expanded(child: _fighterHudCard(engine.p2, alignRight: true)),
        ],
      ),
    );
  }

  Widget _fighterHudCard(FighterState f, {required bool alignRight}) {
    final hpRatio = (f.hp / f.maxHp).clamp(0.0, 1.0);
    final hpColor = hpRatio > 0.45
        ? const Color(0xFF00E676)
        : (hpRatio > 0.22 ? Colors.amberAccent : const Color(0xFFFF3D57));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xCC071326),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: (alignRight ? const Color(0xFFFF2E63) : const Color(0xFF00E5FF))
              .withValues(alpha: 0.7),
          width: 1.4,
        ),
      ),
      child: Column(
        crossAxisAlignment:
            alignRight ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment:
                alignRight ? MainAxisAlignment.end : MainAxisAlignment.start,
            children: [
              if (!alignRight) ...[
                Icon(f.profile.element.icon, size: 14, color: f.profile.element.glowColor),
                const SizedBox(width: 5),
              ],
              Flexible(
                child: Text(
                  f.profile.name,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${f.hp}/${f.maxHp}',
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontWeight: FontWeight.w900,
                  fontSize: 14,
                  color: hpColor,
                ),
              ),
              if (alignRight) ...[
                const SizedBox(width: 5),
                Icon(f.profile.element.icon, size: 14, color: f.profile.element.glowColor),
              ],
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: hpRatio,
              minHeight: 8,
              color: hpColor,
              backgroundColor: const Color(0xFF14223B),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment:
                alignRight ? MainAxisAlignment.end : MainAxisAlignment.start,
            children: [
              Text(
                'EX ${(f.exGauge * 100).round()}%',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: f.exGauge >= 1.0 ? const Color(0xFFFFEA00) : Colors.white60,
                ),
              ),
              if (f.barrierHp > 0) ...[
                const SizedBox(width: 8),
                Text(
                  'SHIELD ${f.barrierHp}',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF00E5FF),
                  ),
                ),
              ],
              if (f.stunTimer > 0) ...[
                const SizedBox(width: 8),
                const Text(
                  'STUNNED',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFFFFEA00),
                  ),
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
    return GestureDetector(
      onTap: ready ? _openCustomSelect : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 155,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: ready ? const Color(0xDD004D40) : const Color(0xCC071326),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: ready ? const Color(0xFF00FFAA) : const Color(0x5500E5FF),
            width: ready ? 2.0 : 1.2,
          ),
          boxShadow: ready
              ? [const BoxShadow(color: Color(0x6600FFAA), blurRadius: 16)]
              : null,
        ),
        child: Column(
          children: [
            Text(
              ready ? 'CUSTOM READY! [TAB]' : 'CUSTOM GAUGE',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.7,
                color: ready ? const Color(0xFF00FFAA) : const Color(0xFF80D8FF),
              ),
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: engine.customGauge,
                minHeight: 8,
                color: ready ? const Color(0xFF00FFAA) : const Color(0xFF00E5FF),
                backgroundColor: const Color(0xFF14223B),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBanner(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xCC051329),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0x8800E5FF)),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Color(0xFF80F8FF),
          fontWeight: FontWeight.w900,
          fontSize: 12,
          letterSpacing: 1.4,
        ),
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
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                decoration: BoxDecoration(
                  color: engine.p1.charging
                      ? const Color(0xFF006064)
                      : const Color(0xCC0D2345),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFF00E5FF), width: 1.5),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.my_location, color: Color(0xFF00E5FF), size: 20),
                    const SizedBox(height: 2),
                    Text(
                      engine.p1.charging
                          ? 'CHG ${(engine.p1.chargeRatio * 100).round()}%'
                          : 'BUSTER',
                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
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
          border: Border.all(color: const Color(0xFF00E5FF), width: 2),
          boxShadow: const [BoxShadow(color: Color(0x5500E5FF), blurRadius: 24)],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              children: [
                Icon(Icons.memory, color: Color(0xFF00FFAA)),
                SizedBox(width: 8),
                Text(
                  'CUSTOM SCREEN — SELECT BATTLE CHIPS',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                    letterSpacing: 1.2,
                    color: Color(0xFF00FFAA),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Pick chips sharing the same letter code (or * wildcards) to queue combos!',
              style: TextStyle(color: Colors.white70, fontSize: 12),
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
                          Icon(chip.icon, size: 28, color: chip.element.glowColor),
                          const SizedBox(height: 8),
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
                  label: const Text('OK! EXECUTE'),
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
      child: Container(
        constraints: const BoxConstraints(maxWidth: 420),
        margin: const EdgeInsets.all(20),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: const Color(0xFF0A172E),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: won ? const Color(0xFF00FFAA) : const Color(0xFFFF3D57),
            width: 2,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              won ? Icons.emoji_events : Icons.shield_outlined,
              size: 48,
              color: won ? const Color(0xFFFFD166) : const Color(0xFFFF5252),
            ),
            const SizedBox(height: 12),
            Text(
              widget.isLocalPvp
                  ? (won
                      ? '${widget.player1.name} WINS!'
                      : '${widget.player2.name} WINS!')
                  : (won ? 'ENEMY DELETED!' : 'NAVI DELETED'),
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.4,
                color: won ? const Color(0xFF00FFAA) : const Color(0xFFFF5252),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              won
                  ? 'Victory! Earned +$zenny Zenny for your PET!'
                  : 'Good fight! Earned +$zenny Zenny battle data.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: _rematch,
                  icon: const Icon(Icons.replay),
                  label: const Text('Rematch'),
                ),
                const SizedBox(width: 12),
                FilledButton.icon(
                  onPressed: _finishAndExit,
                  icon: const Icon(Icons.check),
                  label: const Text('Return to PET'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
