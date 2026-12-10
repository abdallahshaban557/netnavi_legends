import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:netnavi_legends/models/assistant_models.dart';
import 'package:netnavi_legends/models/battle_chips.dart';
import 'package:netnavi_legends/models/navi_models.dart';
import 'package:netnavi_legends/state/app_state.dart';
import 'package:netnavi_legends/widgets/game_ui.dart';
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
            autoRotate: false,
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
                        avatar: Icon(Icons.smart_toy, size: 14, color: n.glowColor),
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
          // Bottom Share & Import Bar
          Positioned(
            right: 12,
            bottom: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xCC071326),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0x4400E5FF)),
              ),
              child: Row(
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
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEditorPanel(NetNaviProfile navi) {
    return Container(
      color: const Color(0xFF060E1E),
      child: Column(
        children: [
          // Hangar Mode Tabs
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: const BoxDecoration(
              color: Color(0xFF081326),
              border: Border(bottom: BorderSide(color: Color(0x3300E5FF))),
            ),
            child: Row(
              children: [
                GameModeTab(
                  code: '01',
                  label: '3D Armor',
                  icon: Icons.palette,
                  selected: _tabIndex == 0,
                  onTap: () => setState(() => _tabIndex = 0),
                ),
                const SizedBox(width: 8),
                GameModeTab(
                  code: '02',
                  label: 'Abilities',
                  icon: Icons.tune,
                  selected: _tabIndex == 1,
                  onTap: () => setState(() => _tabIndex = 1),
                ),
                const SizedBox(width: 8),
                GameModeTab(
                  code: '03',
                  label: 'Deck (${navi.chipFolder.length}/12)',
                  icon: Icons.style,
                  selected: _tabIndex == 2,
                  onTap: () => setState(() => _tabIndex = 2),
                ),
                const Spacer(),
                if (widget.appState.navis.length > 1)
                  IconButton(
                    tooltip: 'Delete this Navi',
                    icon: const Icon(Icons.delete_outline, color: GameColors.crimson, size: 19),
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
      ),
    );
  }

  Widget _buildLookTab(NetNaviProfile navi) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Identity Card
        _lookSectionCard(
          icon: Icons.badge_outlined,
          title: 'NAVI IDENTITY',
          subtitle: 'Set your NetNavi designation and Operator callsign',
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  controller: _nameController,
                  maxLength: 10,
                  maxLengthEnforcement: MaxLengthEnforcement.enforced,
                  inputFormatters: [LengthLimitingTextInputFormatter(10)],
                  decoration: const InputDecoration(
                    labelText: 'Name',
                    prefixIcon: Icon(Icons.smart_toy_outlined, size: 18),
                    isDense: true,
                  ),
                  onChanged: (v) {
                    final trimmed = v.trim();
                    if (trimmed.isNotEmpty) {
                      final clamped = trimmed.length > 10 ? trimmed.substring(0, 10) : trimmed;
                      widget.appState.updateActiveNavi(navi.copyWith(name: clamped));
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
        ),
        const SizedBox(height: 14),

        // Helmet Style
        _lookSectionCard(
          icon: Icons.engineering,
          title: 'HELMET & CREST',
          subtitle: 'Choose head silhouette, visor shape, and crest emitters',
          child: _buildLookOptionGrid<HelmetStyle>(
            items: HelmetStyle.values,
            selected: navi.helmet,
            iconOf: (h) => h.icon,
            labelOf: (h) => h.label,
            descriptionOf: (h) => h.description,
            onSelect: (h) =>
                widget.appState.updateActiveNavi(navi.copyWith(helmet: h)),
          ),
        ),
        const SizedBox(height: 14),

        // Chassis Build
        _lookSectionCard(
          icon: Icons.accessibility_new,
          title: 'CHASSIS FRAME',
          subtitle: 'Select body armor proportions and chest core build',
          child: _buildLookOptionGrid<ChassisStyle>(
            items: ChassisStyle.values,
            selected: navi.chassis,
            iconOf: (c) => c.icon,
            labelOf: (c) => c.label,
            descriptionOf: (c) => c.description,
            onSelect: (c) =>
                widget.appState.updateActiveNavi(navi.copyWith(chassis: c)),
          ),
        ),
        const SizedBox(height: 14),

        // Weapon Rig
        _lookSectionCard(
          icon: Icons.bolt,
          title: 'ARM WEAPON RIG',
          subtitle: 'Equip your primary forearm combat attachment',
          child: _buildLookOptionGrid<WeaponStyle>(
            items: WeaponStyle.values,
            selected: navi.weapon,
            iconOf: (w) => w.icon,
            labelOf: (w) => w.label,
            descriptionOf: (w) => w.description,
            onSelect: (w) =>
                widget.appState.updateActiveNavi(navi.copyWith(weapon: w)),
          ),
        ),
        const SizedBox(height: 14),

        // Back Module
        _lookSectionCard(
          icon: Icons.rocket_launch,
          title: 'BACK MODULE',
          subtitle: 'Attach thrusters, hard-light wings, halo, or mantle',
          child: _buildLookOptionGrid<BackModuleStyle>(
            items: BackModuleStyle.values,
            selected: navi.backModule,
            iconOf: (b) => b.icon,
            labelOf: (b) => b.label,
            descriptionOf: (b) => b.description,
            onSelect: (b) =>
                widget.appState.updateActiveNavi(navi.copyWith(backModule: b)),
          ),
        ),
        const SizedBox(height: 14),

        // Color Palettes Card
        _lookSectionCard(
          icon: Icons.palette,
          title: 'COLORS & HDR GLOW',
          subtitle: 'Customize armor plates, trim accents, and emissive core',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _colorSubSection(
                icon: Icons.format_color_fill,
                label: 'Primary Armor',
                hint: 'Main body & chest plates',
                swatches: _armorSwatches,
                selected: navi.primaryColorValue,
                onPick: (v) => widget.appState
                    .updateActiveNavi(navi.copyWith(primaryColorValue: v)),
              ),
              const SizedBox(height: 14),
              _colorSubSection(
                icon: Icons.brush,
                label: 'Secondary Trim',
                hint: 'Joints & accent framing',
                swatches: _trimSwatches,
                selected: navi.secondaryColorValue,
                onPick: (v) => widget.appState
                    .updateActiveNavi(navi.copyWith(secondaryColorValue: v)),
              ),
              const SizedBox(height: 14),
              _colorSubSection(
                icon: Icons.flare,
                label: 'Core / Visor HDR Glow',
                hint: 'Visor lens & energy emitters',
                swatches: _glowSwatches,
                selected: navi.glowColorValue,
                onPick: (v) => widget.appState
                    .updateActiveNavi(navi.copyWith(glowColorValue: v)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // PBR Finish Sliders Card
        _lookSectionCard(
          icon: Icons.auto_awesome,
          title: 'ARMOR PBR SURFACE FINISH',
          subtitle: 'Live Metallic & Roughness shader controls',
          child: Column(
            children: [
              _pbrSliderRow(
                icon: Icons.diamond_outlined,
                label: 'Metallic',
                hint: 'Matte to chrome',
                value: navi.metallic,
                min: 0.0,
                max: 1.0,
                onChanged: (v) =>
                    widget.appState.updateActiveNavi(navi.copyWith(metallic: v)),
              ),
              const SizedBox(height: 6),
              _pbrSliderRow(
                icon: Icons.texture,
                label: 'Roughness',
                hint: 'Glossy to brushed',
                value: navi.roughness,
                min: 0.1,
                max: 0.9,
                onChanged: (v) =>
                    widget.appState.updateActiveNavi(navi.copyWith(roughness: v)),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _lookSectionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    return GameHudFrame(
      accentColor: GameColors.cyan,
      borderAlpha: 0.34,
      cutTL: 12,
      cutBR: 12,
      padding: const EdgeInsets.all(14),
      backgroundColor: const Color(0xFF091529),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(title, subtitle, icon: icon),
          const SizedBox(height: 6),
          child,
        ],
      ),
    );
  }

  Widget _buildLookOptionGrid<T>({
    required List<T> items,
    required T selected,
    required IconData Function(T) iconOf,
    required String Function(T) labelOf,
    required String Function(T) descriptionOf,
    required ValueChanged<T> onSelect,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 300 ? 2 : 1;
        const spacing = 8.0;
        final tileWidth = (constraints.maxWidth - spacing * (cols - 1)) / cols;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final item in items)
              SizedBox(
                width: tileWidth,
                child: _lookOptionTile(
                  icon: iconOf(item),
                  label: labelOf(item),
                  description: descriptionOf(item),
                  isSelected: item == selected,
                  onTap: () => onSelect(item),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _lookOptionTile({
    required IconData icon,
    required String label,
    required String description,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: ClipPath(
          clipper: const ChamferClipper(cutTL: 8, cutBR: 8),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            decoration: BoxDecoration(
              gradient: isSelected
                  ? const LinearGradient(
                      colors: [Color(0x3800E5FF), Color(0x180066AA)],
                    )
                  : null,
              color: isSelected ? null : const Color(0xFF0E1D38),
              border: Border(
                left: BorderSide(
                  color: isSelected ? GameColors.cyan : Colors.white12,
                  width: isSelected ? 3.0 : 1.0,
                ),
                top: BorderSide(
                  color: isSelected ? const Color(0x8800E5FF) : const Color(0x1AFFFFFF),
                ),
                right: BorderSide(
                  color: isSelected ? const Color(0x8800E5FF) : const Color(0x1AFFFFFF),
                ),
                bottom: BorderSide(
                  color: isSelected ? const Color(0x8800E5FF) : const Color(0x1AFFFFFF),
                ),
              ),
            ),
            child: Row(
              children: [
                ClipPath(
                  clipper: const ChamferClipper(cutTL: 5, cutBR: 5),
                  child: Container(
                    width: 34,
                    height: 34,
                    color: isSelected ? const Color(0x3800E5FF) : const Color(0xFF15294D),
                    child: Icon(
                      icon,
                      size: 18,
                      color: isSelected ? GameColors.cyan : Colors.white70,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w900,
                          fontStyle: FontStyle.italic,
                          letterSpacing: 0.6,
                          color: isSelected ? Colors.white : Colors.white.withValues(alpha: 0.9),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          height: 1.2,
                          color: isSelected ? const Color(0xFFB3E5FC) : Colors.white54,
                        ),
                      ),
                    ],
                  ),
                ),
                if (isSelected) ...[
                  const SizedBox(width: 4),
                  const Icon(Icons.bolt, size: 16, color: GameColors.emerald),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _colorSubSection({
    required IconData icon,
    required String label,
    required String hint,
    required List<int> swatches,
    required int selected,
    required ValueChanged<int> onPick,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 15, color: const Color(0xFF80D8FF)),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                hint,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 10.5, color: Colors.white54),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _colorRow(swatches, selected, onPick),
      ],
    );
  }

  Widget _pbrSliderRow({
    required IconData icon,
    required String label,
    required String hint,
    required double value,
    required double min,
    required double max,
    required ValueChanged<double> onChanged,
  }) {
    return Row(
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: const Color(0xFF15294D),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 16, color: const Color(0xFF00E5FF)),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 96,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              Text(hint, style: const TextStyle(fontSize: 10, color: Colors.white54)),
            ],
          ),
        ),
        Expanded(
          child: Slider(
            value: value,
            min: min,
            max: max,
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 38,
          child: Text(
            '${(value * 100).round()}%',
            textAlign: TextAlign.end,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
          ),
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
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: Color(value),
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected == value ? Colors.white : Colors.white24,
                  width: selected == value ? 2.5 : 1,
                ),
                boxShadow: selected == value
                    ? [BoxShadow(color: Color(value).withValues(alpha: 0.7), blurRadius: 10)]
                    : null,
              ),
              child: selected == value
                  ? Icon(
                      Icons.check,
                      size: 16,
                      color: Color(value).computeLuminance() > 0.5
                          ? Colors.black87
                          : Colors.white,
                    )
                  : null,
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

        // Memory Stat Allocator
        _sectionHeader(
          'MEMORY ALLOCATOR',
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
      child: GameHudFrame(
        accentColor: GameColors.cyan,
        borderAlpha: 0.30,
        cutTL: 8,
        cutBR: 8,
        showCornerBrackets: false,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        backgroundColor: const Color(0xFF0B1830),
        child: Row(
          children: [
            SizedBox(
              width: 118,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label.toUpperCase(), style: GameText.display(11.5, letterSpacing: 0.8)),
                  const SizedBox(height: 2),
                  Text(detail, style: GameText.mono(10, color: const Color(0xFF80D8FF))),
                ],
              ),
            ),
            Expanded(
              child: GameSegmentedGauge(filled: value, color: GameColors.cyan, height: 10),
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

    void removeOneChip(String id) {
      if (folder.length <= 4) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Keep at least 4 Battle Chips in your folder.')),
        );
        return;
      }
      final idx = folder.lastIndexOf(id);
      if (idx >= 0) {
        folder.removeAt(idx);
        widget.appState.updateActiveNavi(navi.copyWith(chipFolder: folder));
      }
    }

    // Group equipped chips by ID and sort by combo code so matching codes sit together!
    final Map<String, int> countsById = {};
    final Map<String, int> countsByCode = {};
    for (final id in folder) {
      countsById[id] = (countsById[id] ?? 0) + 1;
      final code = BattleChipCatalog.byId(id).code;
      countsByCode[code] = (countsByCode[code] ?? 0) + 1;
    }

    final groupedEntries = countsById.entries
        .map((e) => (chip: BattleChipCatalog.byId(e.key), count: e.value))
        .toList()
      ..sort((a, b) {
        // Put wildcard '*' last, otherwise sort alphabetically by code then name
        if (a.chip.code == '*' && b.chip.code != '*') return 1;
        if (b.chip.code == '*' && a.chip.code != '*') return -1;
        final c = a.chip.code.compareTo(b.chip.code);
        return c != 0 ? c : a.chip.name.compareTo(b.chip.name);
      });

    final sortedCodes = countsByCode.entries.toList()
      ..sort((a, b) {
        if (a.key == '*') return 1;
        if (b.key == '*') return -1;
        return a.key.compareTo(b.key);
      });

    Color codeColor(String code) => switch (code) {
          '*' => GameColors.emerald,
          'A' => GameColors.cyan,
          'B' => const Color(0xFF40C4FF),
          'C' => GameColors.gold,
          'S' => const Color(0xFFE040FB),
          _ => GameColors.crimson,
        };

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        GameHudFrame(
          accentColor: GameColors.cyan,
          borderAlpha: 0.42,
          cutTL: 14,
          cutBR: 14,
          padding: const EdgeInsets.all(14),
          backgroundColor: const Color(0xFF091529),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: _sectionHeader(
                      'ACTIVE BATTLE DECK (${folder.length} / 12)',
                      'Grouped by combo letter code — pair matching codes or * wildcards',
                      icon: Icons.layers,
                    ),
                  ),
                  if (folder.length < 12)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0x2200FF9C),
                        border: Border.all(color: const Color(0x6600FF9C)),
                      ),
                      child: Text(
                        '${12 - folder.length} OPEN',
                        style: GameText.mono(10, color: GameColors.emerald),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              // 12-slot deck capacity gauge
              GameSegmentedGauge(
                filled: folder.length,
                total: 12,
                color: folder.length == 12 ? GameColors.emerald : GameColors.cyan,
                height: 6,
              ),
              const SizedBox(height: 10),
              // Code Synergy Summary Bar
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('CODE SYNERGY:', style: GameText.mono(9.5, color: Colors.white54)),
                  for (final entry in sortedCodes)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: codeColor(entry.key).withValues(alpha: 0.16),
                        border: Border.all(
                          color: codeColor(entry.key).withValues(alpha: 0.65),
                        ),
                      ),
                      child: Text(
                        '[${entry.key}] ×${entry.value}',
                        style: GameText.mono(10, color: codeColor(entry.key)),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              // Visual Grouped Battle Card Grid
              LayoutBuilder(
                builder: (context, constraints) {
                  final cols = constraints.maxWidth >= 520
                      ? 3
                      : (constraints.maxWidth >= 320 ? 2 : 1);
                  const spacing = 8.0;
                  final cardWidth =
                      (constraints.maxWidth - spacing * (cols - 1)) / cols;
                  return Wrap(
                    spacing: spacing,
                    runSpacing: spacing,
                    children: [
                      for (final item in groupedEntries)
                        SizedBox(
                          width: cardWidth,
                          child: _activeDeckCard(
                            chip: item.chip,
                            count: item.count,
                            codeAccent: codeColor(item.chip.code),
                            canAddMore: folder.length < 12 &&
                                item.count <
                                    (item.chip.rarity == ChipRarity.giga
                                        ? 1
                                        : (item.chip.rarity == ChipRarity.mega
                                            ? 2
                                            : 3)),
                            canRemove: folder.length > 4,
                            onAdd: () => addChip(item.chip.id),
                            onRemove: () => removeOneChip(item.chip.id),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        _sectionHeader(
          'UNLOCKED CHIP PACK',
          'Blue dot = your Navi • Lit tiles = attack range • Unlock Mega/Giga in Arena',
          icon: Icons.style,
        ),
        for (final chip in BattleChipCatalog.all)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GameHudFrame(
              accentColor: unlocked.contains(chip.id)
                  ? chip.rarity.color
                  : Colors.white24,
              borderAlpha: unlocked.contains(chip.id) ? 0.55 : 0.16,
              cutTL: 10,
              cutBR: 10,
              showCornerBrackets: false,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              backgroundColor: unlocked.contains(chip.id)
                  ? const Color(0xFF0C1A33)
                  : const Color(0xFF081020),
              child: Row(
                children: [
                  ClipPath(
                    clipper: const ChamferClipper(cutTL: 6, cutBR: 6),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: chip.accentColor.withValues(alpha: 0.18),
                        border: Border.all(color: chip.accentColor.withValues(alpha: 0.5)),
                      ),
                      child: Icon(chip.icon, color: chip.accentColor, size: 18),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              '${chip.name.toUpperCase()} [${chip.code}]',
                              style: GameText.display(12, letterSpacing: 0.6),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                              color: chip.rarity.color.withValues(alpha: 0.22),
                              child: Text(
                                chip.rarity.label,
                                style: GameText.mono(9, color: chip.rarity.color),
                              ),
                            ),
                            Text(
                              'PWR ${chip.damage}',
                              style: GameText.mono(10.5, color: GameColors.gold),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          chip.description,
                          style: const TextStyle(color: Colors.white60, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  ChipRangeGrid(
                    hitCells: chip.rangePreviewCells,
                    accentColor: chip.accentColor,
                    isSelf: chip.isSelfRange,
                    isLockOn: chip.isLockOnRange,
                    cellSize: 8.5,
                    label: chip.rangeLabel,
                  ),
                  const SizedBox(width: 12),
                  if (unlocked.contains(chip.id))
                    GameActionButton(
                      label: '+ Add',
                      accentColor: GameColors.cyan,
                      filled: false,
                      compact: true,
                      cutSize: 7,
                      onPressed: folder.length < 12 ? () => addChip(chip.id) : null,
                    )
                  else
                    Text(
                      '${chip.costZenny} Z',
                      style: GameText.mono(11, color: Colors.white38),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _activeDeckCard({
    required BattleChip chip,
    required int count,
    required Color codeAccent,
    required bool canAddMore,
    required bool canRemove,
    required VoidCallback onAdd,
    required VoidCallback onRemove,
  }) {
    return ClipPath(
      clipper: const ChamferClipper(cutTL: 8, cutBR: 8),
      child: Container(
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              chip.accentColor.withValues(alpha: 0.16),
              const Color(0xFF0D1B33),
            ],
          ),
          border: Border(
            left: BorderSide(color: codeAccent, width: 3.0),
            top: BorderSide(color: chip.rarity.color.withValues(alpha: 0.45)),
            right: BorderSide(color: chip.rarity.color.withValues(alpha: 0.30)),
            bottom: BorderSide(color: chip.rarity.color.withValues(alpha: 0.45)),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top bar: Combo Code badge + Chip Name + Copy count
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  color: codeAccent,
                  child: Text(
                    chip.code,
                    style: GameText.mono(10, color: const Color(0xFF040812)),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    chip.name.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GameText.display(11, letterSpacing: 0.4),
                  ),
                ),
                const SizedBox(width: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    color: const Color(0xFF061124),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: Text(
                    '×$count',
                    style: GameText.mono(10, color: Colors.white),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            // Middle: Icon + PWR/Range + Visual 5×3 Range Grid
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                ClipPath(
                  clipper: const ChamferClipper(cutTL: 5, cutBR: 5),
                  child: Container(
                    width: 30,
                    height: 30,
                    color: chip.accentColor.withValues(alpha: 0.2),
                    child: Icon(chip.icon, size: 16, color: chip.accentColor),
                  ),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'PWR ${chip.damage}',
                        style: GameText.mono(10.5, color: GameColors.gold),
                      ),
                      Text(
                        chip.rangeLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GameText.mono(9, color: chip.accentColor),
                      ),
                    ],
                  ),
                ),
                ChipRangeGrid(
                  hitCells: chip.rangePreviewCells,
                  accentColor: chip.accentColor,
                  isSelf: chip.isSelfRange,
                  isLockOn: chip.isLockOnRange,
                  cellSize: 6.5,
                ),
              ],
            ),
            const SizedBox(height: 8),
            // Bottom quick copy controls (− / +)
            Row(
              children: [
                Expanded(
                  child: _deckQtyBtn(
                    icon: Icons.remove,
                    label: 'REMOVE',
                    color: GameColors.crimson,
                    enabled: canRemove,
                    onTap: onRemove,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _deckQtyBtn(
                    icon: Icons.add,
                    label: 'COPY',
                    color: GameColors.cyan,
                    enabled: canAddMore,
                    onTap: onAdd,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _deckQtyBtn({
    required IconData icon,
    required String label,
    required Color color,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    final c = enabled ? color : Colors.white24;
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        onTap: enabled ? onTap : null,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 4),
          decoration: BoxDecoration(
            color: enabled ? c.withValues(alpha: 0.14) : const Color(0xFF0A1426),
            border: Border.all(color: c.withValues(alpha: enabled ? 0.55 : 0.18)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 12, color: c),
              const SizedBox(width: 3),
              Text(label, style: GameText.mono(8.8, color: c)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionHeader(String title, String subtitle, {IconData? icon}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (icon != null) ...[
            ClipPath(
              clipper: const ChamferClipper(cutTL: 6, cutBR: 6),
              child: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: const Color(0x2800E5FF),
                  border: Border.all(color: const Color(0x6600E5FF)),
                ),
                child: Icon(icon, size: 15, color: GameColors.cyan),
              ),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GameText.display(12.5, color: GameColors.cyan, letterSpacing: 1.3),
                ),
                if (subtitle.isNotEmpty)
                  Text(
                    subtitle,
                    style: const TextStyle(color: Colors.white60, fontSize: 11),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
