import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:netnavi_legends/models/assistant_models.dart';
import 'package:netnavi_legends/models/battle_chips.dart';
import 'package:netnavi_legends/models/navi_models.dart';
import 'package:netnavi_legends/state/app_state.dart';
import 'package:netnavi_legends/widgets/navi_stage_view.dart';

class NaviLabScreen extends StatefulWidget {
  const NaviLabScreen({super.key, required this.appState});
  final AppState appState;

  @override
  State<NaviLabScreen> createState() => _NaviLabScreenState();
}

class _NaviLabScreenState extends State<NaviLabScreen> {
  int _tabIndex = 0; // 0 = Look, 1 = Abilities, 2 = Chip Folder
  NaviEmote _previewEmote = NaviEmote.idle;
  int _emoteVersion = 0;
  late TextEditingController _nameController;
  late TextEditingController _opController;
  String _syncedNaviId = '';

  static const List<int> _armorSwatches = [
    0xFF1565C0, // Classic Mega Blue
    0xFFD50000, // Proto Crimson
    0xFF00897B, // Cyber Teal
    0xFFFF5722, // Heat Blaze
    0xFF6A1B9A, // Undernet Violet
    0xFFFFB300, // Elec Gold
    0xFF2E7D32, // Wood Emerald
    0xFFE0E7FF, // Titanium White
    0xFF263238, // Stealth Gunmetal
    0xFFE91E63, // Neon Rose
  ];

  static const List<int> _trimSwatches = [
    0xFF0A1D3D,
    0xFF1A1A2E,
    0xFF212121,
    0xFF3E1608,
    0xFF0A2438,
    0xFF1E0B36,
    0xFFECEFF1,
    0xFFFFC107,
    0xFF004D40,
    0xFF4A148C,
  ];

  static const List<int> _glowSwatches = [
    0xFF00E5FF, // Cyber Cyan
    0xFF00FF88, // Matrix Green
    0xFFFFEA00, // Volt Yellow
    0xFFFF5252, // Crimson Core
    0xFFFF6D00, // Plasma Orange
    0xFFE040FB, // Neon Magenta
    0xFFFFFFFF, // Pure White
    0xFF40C4FF, // Ice Blue
  ];

  @override
  void initState() {
    super.initState();
    final navi = widget.appState.activeNavi;
    _syncedNaviId = navi.id;
    _nameController = TextEditingController(text: navi.name);
    _opController = TextEditingController(text: navi.operatorName);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _opController.dispose();
    super.dispose();
  }

  void _syncControllers(NetNaviProfile navi) {
    if (_syncedNaviId != navi.id) {
      _syncedNaviId = navi.id;
      _nameController.text = navi.name;
      _opController.text = navi.operatorName;
    }
  }

  void _triggerPreview(NaviEmote emote) {
    setState(() {
      _previewEmote = emote;
      _emoteVersion++;
    });
  }

  Future<void> _showShareDialog(NetNaviProfile navi) async {
    final code = navi.toShareCode();
    await Clipboard.setData(ClipboardData(text: code));
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF0C182E),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFF00E5FF), width: 1.2),
        ),
        title: const Row(
          children: [
            Icon(Icons.qr_code_2, color: Color(0xFF00E5FF)),
            SizedBox(width: 8),
            Text('Navi DNA Share Code'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Copied ${navi.name}\'s DNA to clipboard! Send this code to a friend so they can battle or import your custom 3D NetNavi:',
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF050B16),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0x4400E5FF)),
              ),
              child: SelectableText(
                code,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11,
                  color: Color(0xFF00E5FF),
                ),
                maxLines: 5,
              ),
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  Future<void> _showImportDialog() async {
    final ctrl = TextEditingController();
    String? error;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF0C182E),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFF00FFAA), width: 1.2),
          ),
          title: const Text('Import Custom Navi DNA'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Paste another player\'s NAVI1:... share code to add their custom 3D NetNavi to your roster.',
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
              child: const Text('Import Navi'),
            ),
          ],
        ),
      ),
    );
    ctrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final navi = widget.appState.activeNavi;
    _syncControllers(navi);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 860;
        final stagePanel = _buildStagePanel(navi);
        final editorPanel = _buildEditorPanel(navi);

        if (isWide) {
          return Row(
            children: [
              Expanded(flex: 5, child: stagePanel),
              const VerticalDivider(width: 1, color: Color(0x3300E5FF)),
              Expanded(flex: 6, child: editorPanel),
            ],
          );
        }
        return Column(
          children: [
            SizedBox(height: 300, child: stagePanel),
            const Divider(height: 1, color: Color(0x3300E5FF)),
            Expanded(child: editorPanel),
          ],
        );
      },
    );
  }

  Widget _buildStagePanel(NetNaviProfile navi) {
    return Container(
      color: const Color(0xFF050A15),
      child: Stack(
        fit: StackFit.expand,
        children: [
          NaviStageView(
            profile: navi,
            emote: _previewEmote,
            emoteVersion: _emoteVersion,
            autoRotate: true,
            interactive: true,
            cameraDistance: 3.15,
          ),
          // Top-left Navi Roster selector
          Positioned(
            top: 10,
            left: 10,
            right: 120,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final n in widget.appState.navis)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        selected: n.id == navi.id,
                        label: Text(
                          n.name,
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                        ),
                        avatar: Icon(n.element.icon, size: 14, color: n.glowColor),
                        onSelected: (_) => widget.appState.selectActiveNavi(n.id),
                      ),
                    ),
                  ActionChip(
                    avatar: const Icon(Icons.add, size: 15, color: Color(0xFF00FFAA)),
                    label: const Text('New', style: TextStyle(fontSize: 11)),
                    onPressed: () {
                      widget.appState.createNewNavi();
                      _triggerPreview(NaviEmote.celebrate);
                    },
                  ),
                ],
              ),
            ),
          ),
          // Bottom Emote & Share Bar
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
                      _miniEmoteBtn(Icons.waving_hand, 'Wave', NaviEmote.wave),
                      const SizedBox(width: 6),
                      _miniEmoteBtn(Icons.bolt, 'Charge', NaviEmote.charge),
                      const SizedBox(width: 6),
                      _miniEmoteBtn(Icons.radar, 'Scan', NaviEmote.scan),
                      const SizedBox(width: 6),
                      _miniEmoteBtn(Icons.auto_awesome, 'Sync', NaviEmote.focusSync),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => _showShareDialog(navi),
                        icon: const Icon(Icons.share, size: 14),
                        label: const Text('Share DNA', style: TextStyle(fontSize: 11)),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          minimumSize: Size.zero,
                        ),
                      ),
                      const SizedBox(width: 6),
                      OutlinedButton.icon(
                        onPressed: _showImportDialog,
                        icon: const Icon(Icons.download, size: 14),
                        label: const Text('Import', style: TextStyle(fontSize: 11)),
                        style: OutlinedButton.styleFrom(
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

  Widget _miniEmoteBtn(IconData icon, String tip, NaviEmote emote) {
    final active = _previewEmote == emote;
    return Tooltip(
      message: tip,
      child: InkWell(
        onTap: () => _triggerPreview(emote),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: active ? const Color(0x4400E5FF) : const Color(0xFF0E1F3A),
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

  Widget _buildEditorPanel(NetNaviProfile navi) {
    return Column(
      children: [
        // Sub-tab bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          color: const Color(0xFF091428),
          child: Row(
            children: [
              _tabPill(0, Icons.palette, '3D LOOK'),
              const SizedBox(width: 8),
              _tabPill(1, Icons.tune, 'ABILITIES'),
              const SizedBox(width: 8),
              _tabPill(2, Icons.style, 'CHIP FOLDER (${navi.chipFolder.length}/12)'),
              const Spacer(),
              if (widget.appState.navis.length > 1)
                IconButton(
                  tooltip: 'Delete this Navi',
                  icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 19),
                  onPressed: () => widget.appState.deleteNavi(navi.id),
                ),
            ],
          ),
        ),
        Expanded(
          child: switch (_tabIndex) {
            0 => _buildLookTab(navi),
            1 => _buildAbilitiesTab(navi),
            _ => _buildFolderTab(navi),
          },
        ),
      ],
    );
  }

  Widget _tabPill(int index, IconData icon, String label) {
    final selected = _tabIndex == index;
    return InkWell(
      onTap: () => setState(() => _tabIndex = index),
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
                letterSpacing: 0.7,
                color: selected ? Colors.white : Colors.white70,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLookTab(NetNaviProfile navi) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Identity Row
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'NetNavi Name',
                  prefixIcon: Icon(Icons.smart_toy_outlined, size: 18),
                  isDense: true,
                ),
                onChanged: (v) {
                  if (v.trim().isNotEmpty) {
                    widget.appState.updateActiveNavi(navi.copyWith(name: v.trim()));
                  }
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _opController,
                decoration: const InputDecoration(
                  labelText: 'Operator Name',
                  prefixIcon: Icon(Icons.person_outline, size: 18),
                  isDense: true,
                ),
                onChanged: (v) {
                  if (v.trim().isNotEmpty) {
                    widget.appState.updateActiveNavi(navi.copyWith(operatorName: v.trim()));
                  }
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),

        // Element Affinity
        _sectionHeader('ELEMENTAL AFFINITY', navi.element.weaknessSummary),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final el in NaviElement.values)
              ChoiceChip(
                selected: navi.element == el,
                avatar: Icon(el.icon, size: 16, color: el.glowColor),
                label: Text(el.label),
                onSelected: (_) => widget.appState.updateActiveNavi(
                  navi.copyWith(
                    element: el,
                    glowColorValue: el.glowColor.toARGB32(),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 18),

        // Helmet Style
        _sectionHeader('HELMET & CREST', navi.helmet.description),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final h in HelmetStyle.values)
              ChoiceChip(
                selected: navi.helmet == h,
                label: Text(h.label),
                onSelected: (_) =>
                    widget.appState.updateActiveNavi(navi.copyWith(helmet: h)),
              ),
          ],
        ),
        const SizedBox(height: 16),

        // Chassis Build
        _sectionHeader('CHASSIS FRAME', navi.chassis.description),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final c in ChassisStyle.values)
              ChoiceChip(
                selected: navi.chassis == c,
                label: Text(c.label),
                onSelected: (_) =>
                    widget.appState.updateActiveNavi(navi.copyWith(chassis: c)),
              ),
          ],
        ),
        const SizedBox(height: 16),

        // Weapon Rig
        _sectionHeader('ARM WEAPON RIG', navi.weapon.description),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final w in WeaponStyle.values)
              ChoiceChip(
                selected: navi.weapon == w,
                label: Text(w.label),
                onSelected: (_) {
                  widget.appState.updateActiveNavi(navi.copyWith(weapon: w));
                  _triggerPreview(NaviEmote.charge);
                },
              ),
          ],
        ),
        const SizedBox(height: 16),

        // Back Module
        _sectionHeader('BACK MODULE', navi.backModule.description),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final b in BackModuleStyle.values)
              ChoiceChip(
                selected: navi.backModule == b,
                label: Text(b.label),
                onSelected: (_) =>
                    widget.appState.updateActiveNavi(navi.copyWith(backModule: b)),
              ),
          ],
        ),
        const SizedBox(height: 20),

        // Color Palettes
        _sectionHeader('PRIMARY ARMOR COLOR', ''),
        _colorRow(_armorSwatches, navi.primaryColorValue, (v) {
          widget.appState.updateActiveNavi(navi.copyWith(primaryColorValue: v));
        }),
        const SizedBox(height: 14),
        _sectionHeader('SECONDARY TRIM COLOR', ''),
        _colorRow(_trimSwatches, navi.secondaryColorValue, (v) {
          widget.appState.updateActiveNavi(navi.copyWith(secondaryColorValue: v));
        }),
        const SizedBox(height: 14),
        _sectionHeader('CORE / VISOR HDR GLOW', ''),
        _colorRow(_glowSwatches, navi.glowColorValue, (v) {
          widget.appState.updateActiveNavi(navi.copyWith(glowColorValue: v));
        }),
        const SizedBox(height: 18),

        // PBR Finish sliders
        _sectionHeader('ARMOR PBR SURFACE FINISH', 'Live Metallic & Roughness shaders'),
        Row(
          children: [
            const SizedBox(width: 78, child: Text('Metallic', style: TextStyle(fontSize: 12))),
            Expanded(
              child: Slider(
                value: navi.metallic,
                min: 0.0,
                max: 1.0,
                onChanged: (v) =>
                    widget.appState.updateActiveNavi(navi.copyWith(metallic: v)),
              ),
            ),
            SizedBox(
              width: 38,
              child: Text('${(navi.metallic * 100).round()}%', style: const TextStyle(fontSize: 11)),
            ),
          ],
        ),
        Row(
          children: [
            const SizedBox(width: 78, child: Text('Roughness', style: TextStyle(fontSize: 12))),
            Expanded(
              child: Slider(
                value: navi.roughness,
                min: 0.1,
                max: 0.9,
                onChanged: (v) =>
                    widget.appState.updateActiveNavi(navi.copyWith(roughness: v)),
              ),
            ),
            SizedBox(
              width: 38,
              child: Text('${(navi.roughness * 100).round()}%', style: const TextStyle(fontSize: 11)),
            ),
          ],
        ),
      ],
    );
  }

  Widget _colorRow(List<int> swatches, int selected, ValueChanged<int> onPick) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final value in swatches)
          GestureDetector(
            onTap: () => onPick(value),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: Color(value),
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected == value ? Colors.white : Colors.white24,
                  width: selected == value ? 3 : 1,
                ),
                boxShadow: selected == value
                    ? [BoxShadow(color: Color(value).withValues(alpha: 0.7), blurRadius: 10)]
                    : null,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildAbilitiesTab(NetNaviProfile navi) {
    final stats = navi.stats;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Personality Matrix
        _sectionHeader(
          'PET PERSONALITY MATRIX',
          'Shapes how ${navi.name} talks & advises you as your Personal Assistant',
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final p in NaviPersonality.values)
              ChoiceChip(
                selected: navi.personality == p,
                label: Text(p.label),
                onSelected: (_) {
                  widget.appState.updateActiveNavi(navi.copyWith(personality: p));
                  _triggerPreview(NaviEmote.wave);
                },
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          navi.personality.description,
          style: const TextStyle(color: Colors.white60, fontSize: 12),
        ),
        const SizedBox(height: 20),

        // Signature EX Ability
        _sectionHeader(
          'SIGNATURE EX ABILITY (SOUL UNISON)',
          'Unleash when your EX Gauge reaches 100% in NetBattles',
        ),
        for (final ex in ExAbility.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              onTap: () {
                widget.appState.updateActiveNavi(navi.copyWith(exAbility: ex));
                _triggerPreview(NaviEmote.charge);
              },
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: navi.exAbility == ex
                      ? const Color(0x2800E5FF)
                      : const Color(0xFF0D1B33),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: navi.exAbility == ex
                        ? const Color(0xFF00E5FF)
                        : const Color(0x22FFFFFF),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      ex.icon,
                      color: navi.exAbility == ex ? const Color(0xFF00E5FF) : Colors.white54,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${ex.label}  •  PWR ${ex.basePower}',
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            ex.description,
                            style: const TextStyle(color: Colors.white60, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                    if (navi.exAbility == ex)
                      const Icon(Icons.check_circle, color: Color(0xFF00FFAA), size: 20),
                  ],
                ),
              ),
            ),
          ),

        const SizedBox(height: 16),

        // NaviCust Stat Allocator
        _sectionHeader(
          'NAVICUST MEMORY ALLOCATOR',
          'Remaining Memory Points: ${stats.remainingPoints} / ${NaviStats.maxPoints}',
        ),
        _statRow(
          label: 'HP Core',
          detail: '${stats.maxHp} HP',
          value: stats.hpLevel,
          canIncrease: stats.remainingPoints > 0 && stats.hpLevel < 5,
          onChange: (next) => widget.appState.updateActiveNavi(
            navi.copyWith(stats: stats.copyWith(hpLevel: next)),
          ),
        ),
        _statRow(
          label: 'Buster ATK',
          detail: '${stats.busterDamage} / Chg ${stats.chargeShotDamage}',
          value: stats.attack,
          canIncrease: stats.remainingPoints > 0 && stats.attack < 5,
          onChange: (next) => widget.appState.updateActiveNavi(
            navi.copyWith(stats: stats.copyWith(attack: next)),
          ),
        ),
        _statRow(
          label: 'Rapid Fire',
          detail: '${(1 / stats.busterCooldown).toStringAsFixed(1)} shots/s',
          value: stats.rapid,
          canIncrease: stats.remainingPoints > 0 && stats.rapid < 5,
          onChange: (next) => widget.appState.updateActiveNavi(
            navi.copyWith(stats: stats.copyWith(rapid: next)),
          ),
        ),
        _statRow(
          label: 'Charge Speed',
          detail: '${stats.chargeDuration.toStringAsFixed(2)}s full',
          value: stats.charge,
          canIncrease: stats.remainingPoints > 0 && stats.charge < 5,
          onChange: (next) => widget.appState.updateActiveNavi(
            navi.copyWith(stats: stats.copyWith(charge: next)),
          ),
        ),
        _statRow(
          label: 'Grid Mobility',
          detail: '${(stats.moveCooldown * 1000).round()}ms step',
          value: stats.mobility,
          canIncrease: stats.remainingPoints > 0 && stats.mobility < 5,
          onChange: (next) => widget.appState.updateActiveNavi(
            navi.copyWith(stats: stats.copyWith(mobility: next)),
          ),
        ),
      ],
    );
  }

  Widget _statRow({
    required String label,
    required String detail,
    required int value,
    required bool canIncrease,
    required ValueChanged<int> onChange,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF0D1B33),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0x2200E5FF)),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 112,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                  Text(detail, style: const TextStyle(color: Color(0xFF80D8FF), fontSize: 10)),
                ],
              ),
            ),
            Expanded(
              child: Row(
                children: List.generate(5, (i) {
                  final filled = i < value;
                  return Expanded(
                    child: Container(
                      height: 10,
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      decoration: BoxDecoration(
                        color: filled ? const Color(0xFF00E5FF) : const Color(0xFF1A2A44),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  );
                }),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              icon: const Icon(Icons.remove_circle_outline, size: 20),
              onPressed: value > 1 ? () => onChange(value - 1) : null,
            ),
            IconButton(
              icon: const Icon(Icons.add_circle_outline, size: 20),
              onPressed: canIncrease ? () => onChange(value + 1) : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFolderTab(NetNaviProfile navi) {
    final folder = List<String>.from(navi.chipFolder);
    final unlocked = widget.appState.unlockedChips;

    void addChip(String id) {
      if (folder.length >= 12) return;
      final count = folder.where((c) => c == id).length;
      final chip = BattleChipCatalog.byId(id);
      final maxCopies = chip.rarity == ChipRarity.giga
          ? 1
          : (chip.rarity == ChipRarity.mega ? 2 : 3);
      if (count >= maxCopies) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Max $maxCopies copies of ${chip.name} per folder.')),
        );
        return;
      }
      folder.add(id);
      widget.appState.updateActiveNavi(navi.copyWith(chipFolder: folder));
    }

    void removeChipAt(int index) {
      if (folder.length <= 4) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Keep at least 4 Battle Chips in your folder.')),
        );
        return;
      }
      folder.removeAt(index);
      widget.appState.updateActiveNavi(navi.copyWith(chipFolder: folder));
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _sectionHeader(
          'ACTIVE BATTLE FOLDER (${folder.length} / 12)',
          'Tap any equipped chip to remove. Pair matching letter codes or * wildcards!',
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < folder.length; i++)
              Builder(
                builder: (_) {
                  final chip = BattleChipCatalog.byId(folder[i]);
                  return InputChip(
                    avatar: Icon(chip.icon, size: 15, color: chip.element.glowColor),
                    label: Text(
                      '${chip.name} [${chip.code}]',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                    onDeleted: () => removeChipAt(i),
                    backgroundColor: const Color(0xFF102240),
                    side: BorderSide(color: chip.rarity.color.withValues(alpha: 0.65)),
                  );
                },
              ),
          ],
        ),
        const SizedBox(height: 20),
        _sectionHeader(
          'UNLOCKED CHIP PACK',
          'Tap + to add to folder • Unlock Mega/Giga chips in the Arena Chip Shop',
        ),
        for (final chip in BattleChipCatalog.all)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: unlocked.contains(chip.id)
                    ? const Color(0xFF0D1B33)
                    : const Color(0xFF081020),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: unlocked.contains(chip.id)
                      ? chip.rarity.color.withValues(alpha: 0.45)
                      : Colors.white12,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: chip.element.deepColor.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(chip.icon, color: chip.element.glowColor, size: 18),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              '${chip.name}  [${chip.code}]',
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                              decoration: BoxDecoration(
                                color: chip.rarity.color.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                chip.rarity.label,
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  color: chip.rarity.color,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'PWR ${chip.damage}',
                              style: const TextStyle(color: Colors.amberAccent, fontSize: 11),
                            ),
                          ],
                        ),
                        Text(
                          chip.description,
                          style: const TextStyle(color: Colors.white60, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  if (unlocked.contains(chip.id))
                    FilledButton.tonal(
                      onPressed: folder.length < 12 ? () => addChip(chip.id) : null,
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        minimumSize: Size.zero,
                      ),
                      child: const Text('+ Add', style: TextStyle(fontSize: 11)),
                    )
                  else
                    Text(
                      '${chip.costZenny} Z',
                      style: const TextStyle(
                        color: Colors.white38,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _sectionHeader(String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Color(0xFF00E5FF),
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
            ),
          ),
          if (subtitle.isNotEmpty)
            Text(
              subtitle,
              style: const TextStyle(color: Colors.white60, fontSize: 11),
            ),
        ],
      ),
    );
  }
}
