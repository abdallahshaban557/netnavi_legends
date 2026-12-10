import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:netnavi_legends/models/battle_chips.dart';
import 'package:netnavi_legends/models/navi_models.dart';
import 'package:netnavi_legends/screens/battle_screen.dart';
import 'package:netnavi_legends/state/app_state.dart';

class ArenaLobbyScreen extends StatefulWidget {
  const ArenaLobbyScreen({super.key, required this.appState});
  final AppState appState;

  @override
  State<ArenaLobbyScreen> createState() => _ArenaLobbyScreenState();
}

class _ArenaLobbyScreenState extends State<ArenaLobbyScreen> {
  int _section = 0; // 0 = NetBattle League, 1 = PvP & DNA Code, 2 = Chip Shop
  final TextEditingController _dnaInputCtrl = TextEditingController();
  String? _dnaError;
  String? _p2SelectedNaviId;

  @override
  void dispose() {
    _dnaInputCtrl.dispose();
    super.dispose();
  }

  Future<void> _launchBattle({
    required NetNaviProfile opponent,
    required bool isLocalPvp,
    int aiDifficulty = 2,
    int rewardZenny = 150,
  }) async {
    final result = await Navigator.of(context).push<BattleResult>(
      MaterialPageRoute(
        builder: (_) => BattleScreen(
          player1: widget.appState.activeNavi,
          player2: opponent,
          isLocalPvp: isLocalPvp,
          aiDifficulty: aiDifficulty,
          rewardZenny: rewardZenny,
        ),
      ),
    );
    if (result != null && mounted) {
      widget.appState.recordBattleResult(
        won: result.player1Won,
        rewardZenny: result.rewardZenny,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.appState.activeNavi;

    return Column(
      children: [
        // Arena Header Strip
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          color: const Color(0xFF091428),
          child: Wrap(
            spacing: 10,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _sectionPill(0, Icons.emoji_events, 'NETBATTLE LEAGUE'),
                  const SizedBox(width: 8),
                  _sectionPill(1, Icons.people_alt, 'PVP / FRIEND NAVI'),
                  const SizedBox(width: 8),
                  _sectionPill(2, Icons.shopping_bag, 'CHIP TRADER'),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFF102443),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: active.glowColor.withValues(alpha: 0.6)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(active.element.icon, size: 15, color: active.glowColor),
                    const SizedBox(width: 6),
                    Text(
                      'FIGHTER: ${active.name} (${active.stats.maxHp} HP)',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: switch (_section) {
            0 => _buildLeagueView(),
            1 => _buildPvpView(),
            _ => _buildChipShopView(),
          },
        ),
      ],
    );
  }

  Widget _sectionPill(int idx, IconData icon, String label) {
    final selected = _section == idx;
    return InkWell(
      onTap: () => setState(() => _section = idx),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? const Color(0x3300E5FF) : const Color(0xFF0E1D38),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? const Color(0xFF00E5FF) : const Color(0x22FFFFFF),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: selected ? const Color(0xFF00E5FF) : Colors.white60),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : Colors.white70,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLeagueView() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'CYBER-NET ARENA LADDER',
          style: TextStyle(
            color: Color(0xFF00E5FF),
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.3,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Jack into the 3D 6×3 Battle Grid against rival NetNavis. Earn Zenny to unlock Mega & Giga Battle Chips!',
          style: TextStyle(color: Colors.white60, fontSize: 12),
        ),
        const SizedBox(height: 16),
        for (final entry in RivalLeague.rivals)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF0C1A33),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: entry.navi.glowColor.withValues(alpha: 0.45),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: entry.navi.primaryColor.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: entry.navi.glowColor),
                  ),
                  child: Icon(
                    entry.navi.element.icon,
                    color: entry.navi.glowColor,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            entry.navi.name,
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: entry.navi.element.deepColor.withValues(alpha: 0.5),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'TIER ${entry.tier} • ${entry.navi.element.label.toUpperCase()}',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: entry.navi.element.glowColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        entry.tagline,
                        style: const TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${entry.navi.stats.maxHp} HP • EX: ${entry.navi.exAbility.label} • Reward: +${entry.rewardZenny} Z',
                        style: const TextStyle(color: Color(0xFFFFD166), fontSize: 11),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                FilledButton.icon(
                  onPressed: () => _launchBattle(
                    opponent: entry.navi,
                    isLocalPvp: false,
                    aiDifficulty: entry.tier,
                    rewardZenny: entry.rewardZenny,
                  ),
                  icon: const Icon(Icons.flash_on, size: 16),
                  label: const Text('JACK IN'),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildPvpView() {
    final allFighters = <NetNaviProfile>[
      ...widget.appState.navis,
      ...RivalLeague.rivals.map((r) => r.navi),
    ];
    final selectedP2 = allFighters.firstWhere(
      (n) => n.id == _p2SelectedNaviId,
      orElse: () => allFighters.length > 1 ? allFighters[1] : allFighters.first,
    );

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Card 1: Battle Friend's Custom Navi via DNA Share Code!
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF0C1A33),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0x8800E5FF)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.qr_code_scanner, color: Color(0xFF00E5FF)),
                  SizedBox(width: 8),
                  Text(
                    'BATTLE ANOTHER PLAYER\'S CUSTOM NAVI (DNA CODE)',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      color: Color(0xFF00E5FF),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                'Paste any friend\'s NAVI1:... Share Code to materialize their exact custom 3D Navi (armor, colors, stats, EX ability, and chip folder) and fight them!',
                style: TextStyle(color: Colors.white70, fontSize: 12),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _dnaInputCtrl,
                maxLines: 2,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
                decoration: InputDecoration(
                  hintText: 'Paste friend\'s NAVI1:... DNA code here',
                  errorText: _dnaError,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: () {
                      final parsed = NetNaviProfile.tryFromShareCode(_dnaInputCtrl.text);
                      if (parsed == null) {
                        setState(() => _dnaError = 'Invalid Navi DNA code. Ask your friend to click "Copy My DNA".');
                        return;
                      }
                      setState(() => _dnaError = null);
                      _launchBattle(
                        opponent: parsed,
                        isLocalPvp: false,
                        aiDifficulty: 3,
                        rewardZenny: 220,
                      );
                    },
                    icon: const Icon(Icons.flash_on, size: 16),
                    label: const Text('Fight Friend Navi (AI)'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () {
                      final parsed = NetNaviProfile.tryFromShareCode(_dnaInputCtrl.text);
                      if (parsed == null) {
                        setState(() => _dnaError = 'Invalid Navi DNA code.');
                        return;
                      }
                      setState(() => _dnaError = null);
                      _launchBattle(
                        opponent: parsed,
                        isLocalPvp: true,
                        rewardZenny: 160,
                      );
                    },
                    icon: const Icon(Icons.sports_esports, size: 16),
                    label: const Text('Fight Friend Navi (2P Local)'),
                  ),
                  TextButton.icon(
                    onPressed: () async {
                      final code = widget.appState.activeNavi.toShareCode();
                      await Clipboard.setData(ClipboardData(text: code));
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Copied ${widget.appState.activeNavi.name}\'s DNA code!'),
                        ),
                      );
                    },
                    icon: const Icon(Icons.copy, size: 15),
                    label: const Text('Copy My Navi DNA'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Card 2: Local 2-Player Versus (Same Keyboard!)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF0C1A33),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0x88FF2E63)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.sports_esports, color: Color(0xFFFF2E63)),
                  SizedBox(width: 8),
                  Text(
                    'LOCAL 2-PLAYER VERSUS (HEAD-TO-HEAD)',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      color: Color(0xFFFF6B8B),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                'Battle a friend live on the same keyboard! Player 1 uses WASD + SPACE (Buster/Charge) + E (Chip) + Q (EX). Player 2 uses Arrow Keys + ENTER + R-SHIFT (Chip) + Period (EX).',
                style: TextStyle(color: Colors.white70, fontSize: 12),
              ),
              const SizedBox(height: 12),
              const Text(
                'SELECT PLAYER 2 NETNAVI:',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white70),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final n in allFighters)
                    ChoiceChip(
                      selected: selectedP2.id == n.id,
                      avatar: Icon(n.element.icon, size: 15, color: n.glowColor),
                      label: Text('${n.name} (${n.stats.maxHp} HP)'),
                      onSelected: (_) => setState(() => _p2SelectedNaviId = n.id),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: () => _launchBattle(
                  opponent: selectedP2,
                  isLocalPvp: true,
                  rewardZenny: 150,
                ),
                icon: const Icon(Icons.flash_on),
                label: Text(
                  'START 2P BATTLE: ${widget.appState.activeNavi.name} vs ${selectedP2.name}',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildChipShopView() {
    final unlocked = widget.appState.unlockedChips;
    final shopChips = BattleChipCatalog.all.where((c) => c.costZenny > 0).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'HIGSBY\'S CYBER CHIP TRADER',
                    style: TextStyle(
                      color: Color(0xFFFFD166),
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.3,
                    ),
                  ),
                  Text(
                    'Spend Zenny earned from NetBattles or PET Assistant Tasks to unlock Mega & Giga Chips!',
                    style: TextStyle(color: Colors.white60, fontSize: 12),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF1F1A0D),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFFD166)),
              ),
              child: Text(
                '${widget.appState.zenny} ZENNY',
                style: const TextStyle(
                  color: Color(0xFFFFD166),
                  fontWeight: FontWeight.w900,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        for (final chip in shopChips)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF0C1A33),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: chip.rarity.color.withValues(alpha: 0.55)),
            ),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: chip.element.deepColor.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(chip.icon, color: chip.element.glowColor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            '${chip.name} [${chip.code}]',
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${chip.rarity.label} • PWR ${chip.damage}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: chip.rarity.color,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        chip.description,
                        style: const TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                if (unlocked.contains(chip.id))
                  const Chip(
                    label: Text('OWNED', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                    avatar: Icon(Icons.check_circle, size: 16, color: Color(0xFF00FFAA)),
                  )
                else
                  FilledButton(
                    onPressed: widget.appState.zenny >= chip.costZenny
                        ? () {
                            if (widget.appState.unlockChip(chip)) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Unlocked ${chip.name}! Equip it in Navi Lab → Chip Folder.',
                                  ),
                                ),
                              );
                            }
                          }
                        : null,
                    child: Text('Buy ${chip.costZenny} Z'),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
