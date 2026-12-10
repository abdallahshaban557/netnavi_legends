import 'package:material_ui/material_ui.dart';
import 'package:netnavi_legends/screens/arena_lobby_screen.dart';
import 'package:netnavi_legends/screens/navi_lab_screen.dart';
import 'package:netnavi_legends/screens/roster_home_screen.dart';
import 'package:netnavi_legends/state/app_state.dart';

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
        scaffoldBackgroundColor: const Color(0xFF050B16),
        cardColor: const Color(0xFF0C1A33),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFF0B1830),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Color(0x4400E5FF)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Color(0x3300E5FF)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Color(0xFF00E5FF), width: 1.5),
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

  @override
  Widget build(BuildContext context) {
    final state = widget.appState;
    final activeNavi = state.activeNavi;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF071326),
        surfaceTintColor: Colors.transparent,
        automaticallyImplyLeading: false,
        leading: _view == _ShellView.roster
            ? null
            : IconButton(
                tooltip: 'Back to Character Roster',
                icon: const Icon(Icons.arrow_back, color: Color(0xFF00E5FF)),
                onPressed: () => setState(() => _view = _ShellView.roster),
              ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: Color(0x4400E5FF)),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: const Color(0x2200E5FF),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF00E5FF)),
              ),
              child: const Icon(Icons.hub, size: 18, color: Color(0xFF00E5FF)),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'NETNAVI LEGENDS 3D',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                    letterSpacing: 1.5,
                    color: Colors.white,
                  ),
                ),
                Text(
                  switch (_view) {
                    _ShellView.roster => 'CHARACTER ROSTER',
                    _ShellView.customize => 'CUSTOMIZE • ${activeNavi.name.toUpperCase()}',
                    _ShellView.battle => 'NETBATTLE ARENA • ${activeNavi.name.toUpperCase()}',
                  },
                  style: const TextStyle(
                    fontSize: 9,
                    letterSpacing: 1.2,
                    color: Color(0xFF64D8FF),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          if (_view == _ShellView.customize)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilledButton.icon(
                onPressed: () => setState(() => _view = _ShellView.battle),
                icon: const Icon(Icons.flash_on, size: 15),
                label: const Text(
                  'Battle',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFFF2E63),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  minimumSize: Size.zero,
                ),
              ),
            )
          else if (_view == _ShellView.battle)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: OutlinedButton.icon(
                onPressed: () => setState(() => _view = _ShellView.customize),
                icon: const Icon(Icons.tune, size: 15),
                label: const Text(
                  'Customize',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  minimumSize: Size.zero,
                ),
              ),
            ),
        ],
      ),
      // Only mount the active view so only ONE 3D flutter_scene SceneView owns GPU targets at a time!
      body: switch (_view) {
        _ShellView.roster => RosterHomeScreen(
            appState: state,
            onCustomize: () => setState(() => _view = _ShellView.customize),
            onBattle: () => setState(() => _view = _ShellView.battle),
          ),
        _ShellView.customize => NaviLabScreen(appState: state),
        _ShellView.battle => ArenaLobbyScreen(
            appState: state,
            onReturnToRoster: () => setState(() => _view = _ShellView.roster),
          ),
      },
    );
  }
}
