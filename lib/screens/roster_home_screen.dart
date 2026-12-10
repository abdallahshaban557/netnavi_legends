import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:netnavi_legends/models/navi_models.dart';
import 'package:netnavi_legends/state/app_state.dart';
import 'package:netnavi_legends/widgets/game_ui.dart';
import 'package:netnavi_legends/widgets/navi_stage_view.dart';

/// Full-bleed Arcade / Fighting-Game 3D Character Select screen with keyboard
/// arrow-key cycling (`←` / `→`), dramatic fighter nameplate, chamfered bottom
/// status HUD layer, skewed stat gauges, and interactive character slots.
class RosterHomeScreen extends StatefulWidget {
  const RosterHomeScreen({
    super.key,
    required this.appState,
    required this.onCustomize,
    required this.onBattle,
  });

  final AppState appState;
  final VoidCallback onCustomize;
  final VoidCallback onBattle;

  @override
  State<RosterHomeScreen> createState() => _RosterHomeScreenState();
}

class _RosterHomeScreenState extends State<RosterHomeScreen> {
  final FocusNode _focusNode = FocusNode(debugLabel: 'roster_keyboard_focus');
  bool _dialogOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  void _cycleCharacter(int delta) {
    final list = widget.appState.navis;
    if (list.length <= 1) return;
    final currentIdx = list.indexWhere((n) => n.id == widget.appState.activeNavi.id);
    final safeIdx = currentIdx < 0 ? 0 : currentIdx;
    final nextIdx = (safeIdx + delta) % list.length;
    widget.appState.selectActiveNavi(
      list[nextIdx < 0 ? nextIdx + list.length : nextIdx].id,
    );
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (_dialogOpen) return KeyEventResult.ignored;
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
      _cycleCharacter(-1);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
      _cycleCharacter(1);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Future<void> _showImportDialog(BuildContext context) async {
    final ctrl = TextEditingController();
    String? error;
    _dialogOpen = true;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF0A162B),
          shape: const BeveledRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(14)),
            side: BorderSide(color: GameColors.emerald, width: 1.4),
          ),
          title: Row(
            children: [
              const Icon(Icons.download, color: GameColors.emerald),
              const SizedBox(width: 8),
              Text('IMPORT NAVI DNA', style: GameText.display(16, color: GameColors.emerald)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Paste a NAVI1:... share code to deploy a custom 3D NetNavi into your roster.',
                style: TextStyle(color: Colors.white70, fontSize: 12.5),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                maxLines: 3,
                style: GameText.mono(11.5, color: GameColors.cyan),
                decoration: InputDecoration(
                  hintText: 'NAVI1:eyJpZCI6...',
                  errorText: error,
                ),
              ),
            ],
          ),
          actions: [
            GameActionButton(
              label: 'Cancel',
              accentColor: Colors.white54,
              filled: false,
              compact: true,
              onPressed: () => Navigator.of(ctx).pop(),
            ),
            GameActionButton(
              label: 'Deploy',
              icon: Icons.download,
              accentColor: GameColors.emerald,
              filled: true,
              compact: true,
              onPressed: () {
                final imported = widget.appState.importNaviFromShareCode(ctrl.text);
                if (imported == null) {
                  setDialogState(() => error = 'Invalid Navi DNA code.');
                } else {
                  Navigator.of(ctx).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Imported ${imported.name}!')),
                  );
                }
              },
            ),
          ],
        ),
      ),
    );
    _dialogOpen = false;
    ctrl.dispose();
    if (mounted) _focusNode.requestFocus();
  }

  Future<void> _shareDna(BuildContext context, NetNaviProfile navi) async {
    final code = navi.toShareCode();
    await Clipboard.setData(ClipboardData(text: code));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Copied ${navi.name}\'s DNA code to clipboard!')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final navis = widget.appState.navis;
    final active = widget.appState.activeNavi;
    final activeIndex = navis
        .indexWhere((n) => n.id == active.id)
        .clamp(0, navis.length - 1);

    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _handleKeyEvent,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => _focusNode.requestFocus(),
        child: Container(
          color: GameColors.voidBg,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Full-bleed live 3D Character Stage framed cleanly above the bottom HUD layer
              NaviStageView(
                profile: active,
                autoRotate: false,
                interactive: true,
                cameraDistance: 3.35,
                cameraTargetY: 0.60,
              ),

              // Dramatic radial edge vignette + bottom scrim for fighting-game depth
              IgnorePointer(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0.0, 0.52, 0.80, 1.0],
                      colors: [
                        const Color(0x55040812),
                        const Color(0x00040812),
                        const Color(0xCC040812),
                        const Color(0xFA040812),
                      ],
                    ),
                  ),
                ),
              ),

              // Dramatic Floating Fighter Callsign Nameplate (upper-left below game top bar)
              Positioned(
                top: 74,
                left: 22,
                child: IgnorePointer(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Transform(
                            transform: Matrix4.skewX(-0.2),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              color: active.glowColor,
                              child: Text(
                                'UNIT ${(activeIndex + 1).toString().padLeft(2, '0')} / ${navis.length.toString().padLeft(2, '0')}',
                                style: GameText.mono(10.5, color: const Color(0xFF040812)),
                              ),
                            ),
                          ),
                          if (navis.length > 1) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: const Color(0xAA071326),
                                border: Border.all(color: const Color(0x4400E5FF)),
                              ),
                              child: Text(
                                '◄ / ► CYCLE',
                                style: GameText.mono(9.5, color: const Color(0xFF9BE7FF)),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        active.name.toUpperCase(),
                        style: GameText.display(
                          34,
                          color: Colors.white,
                          glowColor: active.glowColor,
                          letterSpacing: 2.0,
                        ),
                      ),
                      const SizedBox(height: 4),
                      // Glowing diagonal energy accent underline
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Transform(
                            transform: Matrix4.skewX(-0.3),
                            child: Container(
                              width: 72,
                              height: 3.5,
                              decoration: BoxDecoration(
                                color: active.glowColor,
                                boxShadow: [
                                  BoxShadow(
                                    color: active.glowColor.withValues(alpha: 0.8),
                                    blurRadius: 10,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${active.chassis.label.toUpperCase()}  //  ${active.weapon.label.toUpperCase()}',
                            style: GameText.mono(10.5, color: Colors.white70),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              // Top-right Utility Controls (below DRAG TO ORBIT badge)
              Positioned(
                top: 74,
                right: 16,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _hudMiniBtn(
                      icon: Icons.add,
                      label: 'NEW',
                      color: GameColors.emerald,
                      onTap: () {
                        widget.appState.createNewNavi();
                        _focusNode.requestFocus();
                      },
                    ),
                    const SizedBox(width: 6),
                    _hudMiniBtn(
                      icon: Icons.share,
                      label: 'DNA',
                      color: GameColors.cyan,
                      onTap: () => _shareDna(context, active),
                    ),
                    const SizedBox(width: 6),
                    _hudMiniBtn(
                      icon: Icons.download,
                      label: 'IMPORT',
                      color: GameColors.cyan,
                      onTap: () => _showImportDialog(context),
                    ),
                    if (navis.length > 1) ...[
                      const SizedBox(width: 6),
                      _hudMiniBtn(
                        icon: Icons.delete_outline,
                        label: 'DEL',
                        color: GameColors.crimson,
                        onTap: () {
                          widget.appState.deleteNavi(active.id);
                          _focusNode.requestFocus();
                        },
                      ),
                    ],
                  ],
                ),
              ),

              // Left & Right Angled Wing Cycle Triggers
              if (navis.length > 1) ...[
                Positioned(
                  left: 18,
                  top: 0,
                  bottom: 170,
                  child: Center(
                    child: _wingArrowButton(
                      icon: Icons.chevron_left,
                      tooltip: 'Previous Fighter (←)',
                      accent: active.glowColor,
                      onTap: () => _cycleCharacter(-1),
                    ),
                  ),
                ),
                Positioned(
                  right: 18,
                  top: 0,
                  bottom: 170,
                  child: Center(
                    child: _wingArrowButton(
                      icon: Icons.chevron_right,
                      tooltip: 'Next Fighter (→)',
                      accent: active.glowColor,
                      onTap: () => _cycleCharacter(1),
                    ),
                  ),
                ),
              ],

              // Floating Chamfered Fighting-Game Status Dock at Bottom of Character
              Positioned(
                left: 16,
                right: 16,
                bottom: 14,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1020),
                    child: _buildBottomGameDock(context, navis, active),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _hudMiniBtn({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: ClipPath(
          clipper: const ChamferClipper(cutTL: 6, cutBR: 6),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0xCC071326),
              border: Border.all(color: color.withValues(alpha: 0.55)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 13, color: color),
                const SizedBox(width: 4),
                Text(label, style: GameText.mono(10, color: color)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _wingArrowButton({
    required IconData icon,
    required String tooltip,
    required Color accent,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: onTap,
          child: ClipPath(
            clipper: const ChamferClipper(cutTL: 10, cutBR: 10),
            child: Container(
              width: 44,
              height: 68,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    accent.withValues(alpha: 0.25),
                    const Color(0xCC061021),
                    accent.withValues(alpha: 0.18),
                  ],
                ),
                border: Border.all(color: accent.withValues(alpha: 0.7), width: 1.4),
              ),
              child: Icon(icon, color: accent, size: 32),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomGameDock(
    BuildContext context,
    List<NetNaviProfile> navis,
    NetNaviProfile active,
  ) {
    final stats = active.stats;
    return GameHudFrame(
      accentColor: active.glowColor,
      borderAlpha: 0.55,
      cutTL: 18,
      cutBR: 18,
      glowShadow: true,
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xE80A1830), Color(0xF0050C1B)],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Row 1: Loadout Spec Tags + Heroic BATTLE / CUSTOMIZE Buttons
          Wrap(
            spacing: 12,
            runSpacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _specTag(active.helmet.icon, active.helmet.label),
                  _specTag(active.chassis.icon, active.chassis.label),
                  _specTag(active.weapon.icon, active.weapon.label),
                  _specTag(active.backModule.icon, active.backModule.label),
                  _specTag(
                    active.exAbility.icon,
                    'EX // ${active.exAbility.label}',
                    accent: active.glowColor,
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GameActionButton(
                    label: 'Jack In // Battle',
                    icon: Icons.flash_on,
                    accentColor: GameColors.crimson,
                    filled: true,
                    cutSize: 10,
                    onPressed: widget.onBattle,
                  ),
                  const SizedBox(width: 10),
                  GameActionButton(
                    label: 'Customize',
                    icon: Icons.tune,
                    accentColor: GameColors.cyan,
                    filled: false,
                    cutSize: 10,
                    onPressed: widget.onCustomize,
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: 11),

          // Row 2: Skewed Arcade Combat Stat Gauges
          LayoutBuilder(
            builder: (context, constraints) {
              final meters = [
                _arcadeStatCell('HP', '${stats.maxHp}', stats.hpLevel, GameColors.emerald),
                _arcadeStatCell('ATK', '${stats.busterDamage}', stats.attack, GameColors.crimson),
                _arcadeStatCell('RPD', '${(1 / stats.busterCooldown).toStringAsFixed(1)}/s', stats.rapid, GameColors.gold),
                _arcadeStatCell('CHG', '${stats.chargeDuration.toStringAsFixed(1)}s', stats.charge, GameColors.cyan),
                _arcadeStatCell('MOB', '${(stats.moveCooldown * 1000).round()}ms', stats.mobility, GameColors.violet),
              ];
              if (constraints.maxWidth >= 620) {
                return Row(
                  children: [
                    for (var i = 0; i < meters.length; i++) ...[
                      Expanded(child: meters[i]),
                      if (i < meters.length - 1) const SizedBox(width: 10),
                    ],
                  ],
                );
              }
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [for (final m in meters) SizedBox(width: 145, child: m)],
              );
            },
          ),

          const SizedBox(height: 11),

          // Row 3: Arcade Fighter Select Slots
          SizedBox(
            height: 52,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: navis.length + 1,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                if (index == navis.length) {
                  return MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      onTap: () {
                        widget.appState.createNewNavi();
                        _focusNode.requestFocus();
                      },
                      child: ClipPath(
                        clipper: const ChamferClipper(cutTL: 7, cutBR: 7),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0A1B33),
                            border: Border.all(color: GameColors.emerald.withValues(alpha: 0.5)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.add, size: 15, color: GameColors.emerald),
                              const SizedBox(width: 5),
                              Text('NEW UNIT', style: GameText.mono(10.5, color: GameColors.emerald)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }

                final n = navis[index];
                final selected = n.id == active.id;
                return MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: () {
                      widget.appState.selectActiveNavi(n.id);
                      _focusNode.requestFocus();
                    },
                    child: ClipPath(
                      clipper: const ChamferClipper(cutTL: 8, cutBR: 8),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          gradient: selected
                              ? LinearGradient(
                                  colors: [
                                    n.glowColor.withValues(alpha: 0.28),
                                    n.primaryColor.withValues(alpha: 0.35),
                                  ],
                                )
                              : null,
                          color: selected ? null : const Color(0xFF0C1830),
                          border: Border(
                            bottom: BorderSide(
                              color: selected ? n.glowColor : Colors.white12,
                              width: selected ? 3.0 : 1.0,
                            ),
                            top: BorderSide(
                              color: selected ? n.glowColor.withValues(alpha: 0.6) : Colors.white10,
                            ),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              (index + 1).toString().padLeft(2, '0'),
                              style: GameText.mono(
                                10,
                                color: selected ? n.glowColor : Colors.white38,
                              ),
                            ),
                            const SizedBox(width: 7),
                            Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: n.primaryColor.withValues(alpha: 0.55),
                                border: Border.all(color: n.glowColor.withValues(alpha: 0.8)),
                              ),
                              child: Icon(n.helmet.icon, size: 14, color: n.glowColor),
                            ),
                            const SizedBox(width: 8),
                            Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  n.name.toUpperCase(),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w900,
                                    fontStyle: FontStyle.italic,
                                    letterSpacing: 0.6,
                                    color: selected ? Colors.white : Colors.white70,
                                  ),
                                ),
                                Text(
                                  '${n.stats.maxHp} HP',
                                  style: GameText.mono(9, color: selected ? n.glowColor : Colors.white38),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _specTag(IconData icon, String label, {Color? accent}) {
    final c = accent ?? const Color(0xFF80D8FF);
    return ClipPath(
      clipper: const ChamferClipper(cutTL: 5, cutBR: 5),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xFF0C1A33),
          border: Border.all(color: c.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: c),
            const SizedBox(width: 5),
            Text(
              label.toUpperCase(),
              style: GameText.mono(9.8, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }

  Widget _arcadeStatCell(String label, String value, int level, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xAA08152A),
        border: Border(left: BorderSide(color: color, width: 2.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(label, style: GameText.label(9.5, color: Colors.white60)),
              const Spacer(),
              Text(value, style: GameText.mono(11, color: color)),
            ],
          ),
          const SizedBox(height: 5),
          GameSegmentedGauge(filled: level, color: color, height: 6),
        ],
      ),
    );
  }
}
