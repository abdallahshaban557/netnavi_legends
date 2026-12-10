import 'package:material_ui/material_ui.dart';
import 'package:netnavi_legends/models/navi_models.dart';
import 'package:netnavi_legends/screens/arena_lobby_screen.dart';
import 'package:netnavi_legends/screens/navi_lab_screen.dart';
import 'package:netnavi_legends/screens/roster_home_screen.dart';
import 'package:netnavi_legends/state/app_state.dart';
import 'package:netnavi_legends/widgets/game_ui.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const NetNaviLegendsApp());
}

class NetNaviLegendsApp extends StatefulWidget {
  const NetNaviLegendsApp({super.key});

  @override
  State<NetNaviLegendsApp> createState() => _NetNaviLegendsAppState();
}

class _NetNaviLegendsAppState extends State<NetNaviLegendsApp> {
  final AppState _appState = AppState();

  @override
  void initState() {
    super.initState();
    _appState.load();
  }

  @override
  void dispose() {
    _appState.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF00E5FF),
      brightness: Brightness.dark,
      surface: const Color(0xFF071021),
    );

    return MaterialApp(
      title: 'NetNavi Legends 3D • PET',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: scheme,
        scaffoldBackgroundColor: GameColors.voidBg,
        cardColor: GameColors.panelSurface,
        sliderTheme: SliderThemeData(
          activeTrackColor: GameColors.cyan,
          inactiveTrackColor: const Color(0xFF142847),
          thumbColor: Colors.white,
          overlayColor: GameColors.cyan.withValues(alpha: 0.22),
          trackHeight: 4,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFF0A162C),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(4),
            borderSide: const BorderSide(color: Color(0x4400E5FF)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(4),
            borderSide: const BorderSide(color: Color(0x3300E5FF)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(4),
            borderSide: const BorderSide(color: GameColors.cyan, width: 1.5),
          ),
        ),
        chipTheme: const ChipThemeData(
          backgroundColor: Color(0xFF0E1D38),
          selectedColor: Color(0xFF143C66),
          side: BorderSide(color: Color(0x3300E5FF)),
        ),
      ),
      home: ListenableBuilder(
        listenable: _appState,
        builder: (context, _) {
          if (!_appState.loaded) {
            return const Scaffold(
              body: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: Color(0xFF00E5FF)),
                    SizedBox(height: 14),
                    Text(
                      'BOOTING PET OPERATING SYSTEM...',
                      style: TextStyle(
                        color: Color(0xFF00E5FF),
                        letterSpacing: 1.8,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }
          return PetHomeShell(appState: _appState);
        },
      ),
    );
  }
}

class PetHomeShell extends StatefulWidget {
  const PetHomeShell({super.key, required this.appState});
  final AppState appState;

  @override
  State<PetHomeShell> createState() => _PetHomeShellState();
}

enum _ShellView { roster, customize, battle }

class _PetHomeShellState extends State<PetHomeShell> {
  _ShellView _view = _ShellView.roster;
  _ShellView _returnAfterCustomize = _ShellView.roster;
  ({List<NetNaviProfile> navis, String activeNaviId})? _customizeSnapshot;

  void _openCustomize() {
    setState(() {
      _returnAfterCustomize = _view == _ShellView.customize ? _ShellView.roster : _view;
      _customizeSnapshot = widget.appState.captureRosterSnapshot();
      _view = _ShellView.customize;
    });
  }

  void _saveCustomize() {
    setState(() {
      _customizeSnapshot = null;
      _view = _returnAfterCustomize;
    });
  }

  void _cancelCustomize() {
    final snap = _customizeSnapshot;
    if (snap != null) {
      widget.appState.restoreRosterSnapshot(snap);
    }
    setState(() {
      _customizeSnapshot = null;
      _view = _returnAfterCustomize;
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.appState;

    // Only mount the active view so only ONE 3D flutter_scene SceneView owns GPU targets at a time!
    final activeBody = switch (_view) {
      _ShellView.roster => RosterHomeScreen(
          appState: state,
          onCustomize: _openCustomize,
          onBattle: () => setState(() => _view = _ShellView.battle),
        ),
      _ShellView.customize => NaviLabScreen(appState: state),
      _ShellView.battle => ArenaLobbyScreen(
          appState: state,
          onReturnToRoster: () => setState(() => _view = _ShellView.roster),
        ),
    };

    final topHud = _buildGameTopBar();

    return Scaffold(
      backgroundColor: GameColors.voidBg,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // On Roster Select, let the 3D showcase bleed edge-to-edge behind the floating game header!
          if (_view == _ShellView.roster) ...[
            activeBody,
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(bottom: false, child: topHud),
            ),
          ] else
            Column(
              children: [
                SafeArea(bottom: false, child: topHud),
                Expanded(child: activeBody),
              ],
            ),
          const GameScanlineOverlay(),
        ],
      ),
    );
  }

  Widget _buildGameTopBar() {
    final isRoster = _view == _ShellView.roster;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isRoster
              ? const [Color(0xDD040915), Color(0x66040915), Color(0x00040915)]
              : const [Color(0xFF071326), Color(0xFF050E1E)],
        ),
        border: isRoster
            ? null
            : const Border(
                bottom: BorderSide(color: Color(0x4400E5FF), width: 1.2),
              ),
      ),
      child: Row(
        children: [
          if (_view == _ShellView.battle) ...[
            GameActionButton(
              label: 'Roster',
              icon: Icons.arrow_back,
              accentColor: GameColors.cyan,
              filled: false,
              compact: true,
              cutSize: 8,
              onPressed: () => setState(() => _view = _ShellView.roster),
            ),
            const SizedBox(width: 12),
          ],
          // Slanted glowing Game Title Emblem
          ClipPath(
            clipper: const ChamferClipper(cutTL: 7, cutBR: 7),
            child: Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0x4400E5FF), Color(0x220066AA)],
                ),
                border: Border.all(color: GameColors.cyan, width: 1.3),
              ),
              child: const Icon(Icons.hub, size: 17, color: GameColors.cyan),
            ),
          ),
          const SizedBox(width: 10),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'NETNAVI',
                style: GameText.display(16, color: Colors.white, glowColor: GameColors.cyan),
              ),
              const SizedBox(width: 5),
              Text(
                'LEGENDS',
                style: GameText.display(16, color: GameColors.cyan, glowColor: GameColors.cyan),
              ),
              const SizedBox(width: 6),
              Transform(
                transform: Matrix4.skewX(-0.2),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  color: GameColors.crimson,
                  child: const Text(
                    '3D',
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const Spacer(),
          if (_view == _ShellView.customize) ...[
            GameActionButton(
              label: 'Cancel',
              icon: Icons.close,
              accentColor: GameColors.crimson,
              filled: false,
              compact: true,
              cutSize: 8,
              onPressed: _cancelCustomize,
            ),
            const SizedBox(width: 10),
            GameActionButton(
              label: 'Save',
              icon: Icons.check,
              accentColor: GameColors.emerald,
              filled: true,
              compact: true,
              cutSize: 8,
              onPressed: _saveCustomize,
            ),
          ] else if (_view == _ShellView.battle)
            GameActionButton(
              label: 'Customize',
              icon: Icons.tune,
              accentColor: GameColors.cyan,
              filled: false,
              compact: true,
              cutSize: 8,
              onPressed: _openCustomize,
            ),
        ],
      ),
    );
  }
}
