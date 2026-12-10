import 'package:material_ui/material_ui.dart';
import 'package:netnavi_legends/screens/arena_lobby_screen.dart';
import 'package:netnavi_legends/screens/assistant_screen.dart';
import 'package:netnavi_legends/screens/navi_lab_screen.dart';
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

class _PetHomeShellState extends State<PetHomeShell> {
  // 0 = PET Assistant, 1 = Navi Lab (3D Creator), 2 = NetBattle Arena
  int _navIndex = 0;

  @override
  Widget build(BuildContext context) {
    final state = widget.appState;
    final navi = state.activeNavi;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF071326),
        surfaceTintColor: Colors.transparent,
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
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'NETNAVI LEGENDS 3D',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                    letterSpacing: 1.5,
                    color: Colors.white,
                  ),
                ),
                Text(
                  'PET TERMINAL • FLUTTER_SCENE GPU ENGINE',
                  style: TextStyle(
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
          _hudChip(Icons.military_tech, state.rank, const Color(0xFF00FFAA)),
          const SizedBox(width: 8),
          _hudChip(Icons.monetization_on, '${state.zenny} Z', const Color(0xFFFFD166)),
          const SizedBox(width: 8),
          if (MediaQuery.of(context).size.width > 640)
            Padding(
              padding: const EdgeInsets.only(right: 14),
              child: _hudChip(navi.element.icon, navi.name, navi.glowColor),
            )
          else
            const SizedBox(width: 6),
        ],
      ),
      // Only mount the active tab so only ONE 3D flutter_scene SceneView owns GPU targets at a time!
      body: switch (_navIndex) {
        0 => AssistantScreen(
            appState: state,
            onJumpToArena: () => setState(() => _navIndex = 2),
            onJumpToLab: () => setState(() => _navIndex = 1),
          ),
        1 => NaviLabScreen(appState: state),
        _ => ArenaLobbyScreen(appState: state),
      },
      bottomNavigationBar: NavigationBar(
        backgroundColor: const Color(0xFF071326),
        indicatorColor: const Color(0x3300E5FF),
        selectedIndex: _navIndex,
        onDestinationSelected: (i) => setState(() => _navIndex = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.smart_toy_outlined),
            selectedIcon: Icon(Icons.smart_toy, color: Color(0xFF00E5FF)),
            label: 'PET Assistant',
          ),
          NavigationDestination(
            icon: Icon(Icons.palette_outlined),
            selectedIcon: Icon(Icons.palette, color: Color(0xFF00E5FF)),
            label: 'Navi Lab 3D',
          ),
          NavigationDestination(
            icon: Icon(Icons.flash_on_outlined),
            selectedIcon: Icon(Icons.flash_on, color: Color(0xFFFF2E63)),
            label: 'NetBattle Arena',
          ),
        ],
      ),
    );
  }

  Widget _hudChip(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFF0D1F3C),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.55)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
