import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:netnavi_legends/models/navi_models.dart';
import 'package:netnavi_legends/state/app_state.dart';
import 'package:netnavi_legends/widgets/navi_stage_view.dart';

/// Full-bleed 3D Character Showcase home screen with keyboard arrow-key
/// cycling (`←` / `→`), on-screen cycle arrows, and a floating HUD status
/// layer anchored at the bottom of the character.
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
          backgroundColor: const Color(0xFF0C182E),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFF00FFAA), width: 1.2),
          ),
          title: const Row(
            children: [
              Icon(Icons.download, color: Color(0xFF00FFAA)),
              SizedBox(width: 8),
              Text('Import Navi DNA'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Paste a NAVI1:... share code to add a custom 3D NetNavi to your roster.',
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                maxLines: 3,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                decoration: InputDecoration(
                  hintText: 'NAVI1:eyJpZCI6...',
                  errorText: error,
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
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
              child: const Text('Import'),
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
          color: const Color(0xFF050A15),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Full-bleed live 3D Character Stage (framed cleanly above the bottom status layer)
              NaviStageView(
                profile: active,
                autoRotate: false,
                interactive: true,
                cameraDistance: 3.35,
                cameraTargetY: 0.64,
              ),

              // Subtle bottom gradient scrim so status overlay reads effortlessly
              IgnorePointer(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Container(
                    height: 240,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0x00050A15),
                          Color(0xCC050A15),
                          Color(0xF5050A15),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // Top-left: Character index + arrow-key hint badge
              Positioned(
                top: 14,
                left: 16,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xCC071326),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: active.glowColor.withValues(alpha: 0.6)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: active.glowColor,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: active.glowColor.withValues(alpha: 0.7),
                                  blurRadius: 6,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'CHARACTER ${activeIndex + 1} / ${navis.length}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.1,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (navis.length > 1) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xB3071326),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: const Color(0x3300E5FF)),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.keyboard_arrow_left, size: 14, color: Color(0xFF00E5FF)),
                            Icon(Icons.keyboard_arrow_right, size: 14, color: Color(0xFF00E5FF)),
                            SizedBox(width: 4),
                            Text(
                              'ARROW KEYS TO CYCLE',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.9,
                                color: Color(0xFF9BE7FF),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              // Top-left (below drag badge on right): Quick utility actions
              Positioned(
                top: 46,
                right: 10,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _topActionBtn(
                      icon: Icons.add,
                      label: 'New',
                      color: const Color(0xFF00FFAA),
                      onTap: () {
                        widget.appState.createNewNavi();
                        _focusNode.requestFocus();
                      },
                    ),
                    const SizedBox(width: 6),
                    _topActionBtn(
                      icon: Icons.share,
                      label: 'Share',
                      color: const Color(0xFF00E5FF),
                      onTap: () => _shareDna(context, active),
                    ),
                    const SizedBox(width: 6),
                    _topActionBtn(
                      icon: Icons.download,
                      label: 'Import',
                      color: const Color(0xFF00E5FF),
                      onTap: () => _showImportDialog(context),
                    ),
                    if (navis.length > 1) ...[
                      const SizedBox(width: 6),
                      _topActionBtn(
                        icon: Icons.delete_outline,
                        label: 'Delete',
                        color: Colors.redAccent,
                        onTap: () {
                          widget.appState.deleteNavi(active.id);
                          _focusNode.requestFocus();
                        },
                      ),
                    ],
                  ],
                ),
              ),

              // Left & Right Character Cycle Arrows
              if (navis.length > 1) ...[
                Positioned(
                  left: 20,
                  top: 0,
                  bottom: 150,
                  child: Center(
                    child: _cycleArrowButton(
                      icon: Icons.chevron_left,
                      tooltip: 'Previous character (←)',
                      onTap: () => _cycleCharacter(-1),
                    ),
                  ),
                ),
                Positioned(
                  right: 20,
                  top: 0,
                  bottom: 150,
                  child: Center(
                    child: _cycleArrowButton(
                      icon: Icons.chevron_right,
                      tooltip: 'Next character (→)',
                      onTap: () => _cycleCharacter(1),
                    ),
                  ),
                ),
              ],

              // Floating Character Status Layer anchored at the bottom of the character
              Positioned(
                left: 16,
                right: 16,
                bottom: 14,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 980),
                    child: _buildBottomStatusLayer(context, navis, active),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _topActionBtn({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xCC071326),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: color.withValues(alpha: 0.45)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _cycleArrowButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: const Color(0xCC0A1830),
        shape: const CircleBorder(
          side: BorderSide(color: Color(0x7700E5FF), width: 1.4),
        ),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 48,
            height: 48,
            child: Icon(icon, color: const Color(0xFF00E5FF), size: 30),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomStatusLayer(
    BuildContext context,
    List<NetNaviProfile> navis,
    NetNaviProfile active,
  ) {
    final stats = active.stats;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: const Color(0xDE071326),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: active.glowColor.withValues(alpha: 0.48), width: 1.2),
        boxShadow: const [
          BoxShadow(
            color: Color(0xAA000000),
            blurRadius: 24,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Row 1: Character Name + Loadout Pills + Primary Battle / Customize CTAs
          Wrap(
            spacing: 12,
            runSpacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              // Identity & Loadout tags
              Wrap(
                spacing: 10,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            active.name,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.5,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 8),
                          _swatchDot(active.primaryColor),
                          const SizedBox(width: 4),
                          _swatchDot(active.secondaryColor),
                          const SizedBox(width: 4),
                          _swatchDot(active.glowColor, glow: true),
                        ],
                      ),
                      Text(
                        'OP: ${active.operatorName}  •  ${active.chipFolder.length} Battle Chips',
                        style: const TextStyle(fontSize: 11, color: Colors.white60),
                      ),
                    ],
                  ),
                  _loadoutChip(active.helmet.icon, active.helmet.label),
                  _loadoutChip(active.chassis.icon, active.chassis.label),
                  _loadoutChip(active.weapon.icon, active.weapon.label),
                  _loadoutChip(active.backModule.icon, active.backModule.label),
                  _loadoutChip(
                    active.exAbility.icon,
                    'EX: ${active.exAbility.label}',
                    accent: active.glowColor,
                  ),
                ],
              ),

              // Primary Battle & Customize buttons
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FilledButton.icon(
                    onPressed: widget.onBattle,
                    icon: const Icon(Icons.flash_on, size: 18),
                    label: const Text(
                      'BATTLE',
                      style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 0.9),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFFF2E63),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonalIcon(
                    onPressed: widget.onCustomize,
                    icon: const Icon(Icons.tune, size: 17),
                    label: const Text(
                      'CUSTOMIZE',
                      style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 0.8),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0x2800E5FF),
                      foregroundColor: const Color(0xFF00E5FF),
                      side: const BorderSide(color: Color(0x8800E5FF)),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: 10),
          const Divider(height: 1, color: Color(0x2600E5FF)),
          const SizedBox(height: 10),

          // Row 2: Live Character Status / Combat Specs Bar
          LayoutBuilder(
            builder: (context, constraints) {
              final statsWidgets = [
                _statusMeter(Icons.favorite, 'HP', '${stats.maxHp}', stats.hpLevel, const Color(0xFF00FFAA)),
                _statusMeter(Icons.gps_fixed, 'ATK', '${stats.busterDamage}', stats.attack, const Color(0xFFFF6B6B)),
                _statusMeter(Icons.bolt, 'RAPID', '${(1 / stats.busterCooldown).toStringAsFixed(1)}/s', stats.rapid, const Color(0xFFFFD166)),
                _statusMeter(Icons.battery_charging_full, 'CHARGE', '${stats.chargeDuration.toStringAsFixed(1)}s', stats.charge, const Color(0xFF00E5FF)),
                _statusMeter(Icons.directions_run, 'SPEED', '${(stats.moveCooldown * 1000).round()}ms', stats.mobility, const Color(0xFFB388FF)),
              ];

              if (constraints.maxWidth >= 640) {
                return Row(
                  children: [
                    for (var i = 0; i < statsWidgets.length; i++) ...[
                      Expanded(child: statsWidgets[i]),
                      if (i < statsWidgets.length - 1) const SizedBox(width: 10),
                    ],
                  ],
                );
              }
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final w in statsWidgets) SizedBox(width: 145, child: w),
                ],
              );
            },
          ),

          // Row 3: Compact Roster Selector Strip (click any character or use ←/→)
          if (navis.length > 1) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 34,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: navis.length,
                separatorBuilder: (_, _) => const SizedBox(width: 6),
                itemBuilder: (context, index) {
                  final n = navis[index];
                  final selected = n.id == active.id;
                  return InkWell(
                    onTap: () {
                      widget.appState.selectActiveNavi(n.id);
                      _focusNode.requestFocus();
                    },
                    borderRadius: BorderRadius.circular(18),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 140),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: selected
                            ? n.glowColor.withValues(alpha: 0.22)
                            : const Color(0xFF0E1D38),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: selected ? n.glowColor : const Color(0x26FFFFFF),
                          width: selected ? 1.4 : 1.0,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            n.helmet.icon,
                            size: 14,
                            color: selected ? n.glowColor : Colors.white54,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            n.name,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                              color: selected ? Colors.white : Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _swatchDot(Color color, {bool glow = false}) {
    return Container(
      width: 12,
      height: 12,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white38, width: 1),
        boxShadow: glow
            ? [BoxShadow(color: color.withValues(alpha: 0.65), blurRadius: 6)]
            : null,
      ),
    );
  }

  Widget _loadoutChip(IconData icon, String label, {Color? accent}) {
    final c = accent ?? const Color(0xFF80D8FF);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFF0D1D36),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: c.withValues(alpha: 0.32)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: c),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusMeter(
    IconData icon,
    String label,
    String value,
    int level,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xFF0C1A32),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0x1EFFFFFF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 13, color: color),
              const SizedBox(width: 5),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: Colors.white60,
                ),
              ),
              const Spacer(),
              Text(
                value,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Row(
            children: List.generate(5, (i) {
              final filled = i < level;
              return Expanded(
                child: Container(
                  height: 5,
                  margin: const EdgeInsets.symmetric(horizontal: 1.5),
                  decoration: BoxDecoration(
                    color: filled ? color : const Color(0xFF1A2A44),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}
