import 'package:material_ui/material_ui.dart';
import 'package:netnavi_legends/models/assistant_models.dart';
import 'package:netnavi_legends/models/battle_chips.dart';
import 'package:netnavi_legends/models/navi_models.dart';
import 'package:netnavi_legends/state/app_state.dart';
import 'package:netnavi_legends/widgets/navi_stage_view.dart';

class AssistantScreen extends StatelessWidget {
  const AssistantScreen({
    super.key,
    required this.appState,
    required this.onJumpToArena,
    required this.onJumpToLab,
  });

  final AppState appState;
  final VoidCallback onJumpToArena;
  final VoidCallback onJumpToLab;

  String _formatTimer(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final navi = appState.activeNavi;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 860;
        final naviPanel = _buildNaviTerminalPanel(navi);
        final deskPanel = _buildPetDashboard(navi);

        if (isWide) {
          return Row(
            children: [
              Expanded(flex: 6, child: naviPanel),
              const VerticalDivider(width: 1, color: Color(0x3300E5FF)),
              Expanded(flex: 5, child: deskPanel),
            ],
          );
        }
        return Column(
          children: [
            SizedBox(height: 300, child: naviPanel),
            const Divider(height: 1, color: Color(0x3300E5FF)),
            Expanded(child: deskPanel),
          ],
        );
      },
    );
  }

  Widget _buildNaviTerminalPanel(NetNaviProfile navi) {
    final activeEmote =
        appState.isFocusActive ? NaviEmote.focusSync : appState.currentEmote;

    return Container(
      color: const Color(0xFF050A15),
      child: Stack(
        fit: StackFit.expand,
        children: [
          NaviStageView(
            profile: navi,
            emote: activeEmote,
            emoteVersion: appState.emoteVersion,
            autoRotate: false,
            interactive: true,
            cameraDistance: 3.05,
          ),
          // Top-left PET Navi Status Badge
          Positioned(
            top: 12,
            left: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xCC071326),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: navi.glowColor.withValues(alpha: 0.55)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.smart_toy, size: 15, color: navi.glowColor),
                      const SizedBox(width: 6),
                      Text(
                        navi.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Operator: ${navi.operatorName} • ${navi.personality.label} • ${navi.stats.maxHp} HP',
                    style: const TextStyle(color: Colors.white70, fontSize: 10),
                  ),
                ],
              ),
            ),
          ),
          // Bottom Emote Bar
          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xCC071326),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0x4400E5FF)),
              ),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _emoteBtn(Icons.waving_hand, 'Wave', NaviEmote.wave),
                      const SizedBox(width: 6),
                      _emoteBtn(Icons.bolt, 'Charge', NaviEmote.charge),
                      const SizedBox(width: 6),
                      _emoteBtn(Icons.radar, 'Scan', NaviEmote.scan),
                      const SizedBox(width: 6),
                      _emoteBtn(Icons.celebration, 'Celebrate', NaviEmote.celebrate),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      OutlinedButton.icon(
                        onPressed: onJumpToLab,
                        icon: const Icon(Icons.build_outlined, size: 14),
                        label: const Text('Customize', style: TextStyle(fontSize: 11)),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          minimumSize: Size.zero,
                        ),
                      ),
                      const SizedBox(width: 6),
                      FilledButton.icon(
                        onPressed: onJumpToArena,
                        icon: const Icon(Icons.flash_on, size: 14),
                        label: const Text('NetBattle!', style: TextStyle(fontSize: 11)),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          minimumSize: Size.zero,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _emoteBtn(IconData icon, String tip, NaviEmote emote) {
    final active = appState.currentEmote == emote && !appState.isFocusActive;
    return Tooltip(
      message: tip,
      child: InkWell(
        onTap: () => appState.triggerEmote(emote),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: active ? const Color(0x3300E5FF) : const Color(0xFF0E1F3A),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: active ? const Color(0xFF00E5FF) : const Color(0x33FFFFFF),
            ),
          ),
          child: Icon(icon, size: 16, color: const Color(0xFF00E5FF)),
        ),
      ),
    );
  }

  Widget _buildPetDashboard(NetNaviProfile navi) {
    final chips = navi.chipFolder.map(BattleChipCatalog.byId).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // NetLink Focus Sync Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF0C1A33),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: appState.isFocusActive
                  ? const Color(0xFF00FFAA)
                  : const Color(0x4400E5FF),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    appState.isFocusActive ? Icons.sync : Icons.timer_outlined,
                    size: 18,
                    color: appState.isFocusActive
                        ? const Color(0xFF00FFAA)
                        : const Color(0xFF00E5FF),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'NETLINK FOCUS SYNC',
                    style: TextStyle(
                      color: Color(0xFF00E5FF),
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.1,
                    ),
                  ),
                  const Spacer(),
                  if (appState.isFocusActive)
                    Text(
                      _formatTimer(appState.focusRemainingSeconds),
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF00FFAA),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                appState.isFocusActive
                    ? '${navi.name} is holding Full Synchro while you focus. Finish to claim +75 Zenny!'
                    : 'Run a distraction-free focus session with ${navi.name} to earn +75 Zenny for the Chip Trader.',
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
              const SizedBox(height: 12),
              if (appState.isFocusActive) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: appState.focusProgress,
                    minHeight: 8,
                    color: const Color(0xFF00FFAA),
                    backgroundColor: const Color(0xFF14223B),
                  ),
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: OutlinedButton.icon(
                    onPressed: appState.stopFocusTimer,
                    icon: const Icon(Icons.stop, size: 16, color: Colors.redAccent),
                    label: const Text('Cancel Sync'),
                  ),
                ),
              ] else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final mins in [5, 15, 25, 45])
                      FilledButton.tonal(
                        onPressed: () => appState.startFocusTimer(mins),
                        child: Text('${mins}m Sync'),
                      ),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Navi Diagnostics Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF0C1A33),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0x3300E5FF)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'NAVI DIAGNOSTICS',
                style: TextStyle(
                  color: Color(0xFF00E5FF),
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.1,
                ),
              ),
              const SizedBox(height: 12),
              _infoRow('NetBattler Rank', '${appState.rank} (${appState.wins}W / ${appState.losses}L)'),
              _infoRow('Architecture', '${navi.helmet.label} • ${navi.chassis.label}'),
              _infoRow('Armament', '${navi.weapon.label} • ${navi.backModule.label}'),
              _infoRow('Core Stats', '${navi.stats.maxHp} HP • Buster ${navi.stats.busterDamage} / Chg ${navi.stats.chargeShotDamage}'),
              _infoRow('EX Ability', '${navi.exAbility.label} (PWR ${navi.exAbility.basePower})'),
              _infoRow('Personality', '${navi.personality.label} — ${navi.personality.description}'),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Active Chip Folder Summary
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF0C1A33),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0x3300E5FF)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'EQUIPPED CHIP FOLDER (${chips.length})',
                    style: const TextStyle(
                      color: Color(0xFF00E5FF),
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.1,
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: onJumpToLab,
                    child: const Text('Edit Folder', style: TextStyle(fontSize: 11)),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final chip in chips)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF102240),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: chip.rarity.color.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(chip.icon, size: 13, color: chip.accentColor),
                          const SizedBox(width: 5),
                          Text(
                            '${chip.name} [${chip.code}]',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 116,
            child: Text(
              label,
              style: const TextStyle(color: Colors.white54, fontSize: 12),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}
