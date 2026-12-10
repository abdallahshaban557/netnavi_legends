import 'dart:async';
import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:netnavi_legends/models/assistant_models.dart';
import 'package:netnavi_legends/models/battle_chips.dart';
import 'package:netnavi_legends/models/navi_models.dart';

class AppState extends ChangeNotifier {
  final SharedPreferencesAsync _prefs = SharedPreferencesAsync();

  static const _kNavisKey = 'nnl_navis_v1';
  static const _kRosterSeededKey = 'nnl_roster_seeded_v1';
  static const _kActiveIdKey = 'nnl_active_navi_v1';
  static const _kZennyKey = 'nnl_zenny_v1';
  static const _kWinsKey = 'nnl_wins_v1';
  static const _kLossesKey = 'nnl_losses_v1';
  static const _kUnlockedChipsKey = 'nnl_unlocked_chips_v1';

  bool _loaded = false;
  bool get loaded => _loaded;

  List<NetNaviProfile> _navis = NetNaviProfile.defaultRoster();
  String _activeNaviId = NetNaviProfile.defaultStarter().id;
  int _zenny = 350;
  int _wins = 0;
  int _losses = 0;
  Set<String> _unlockedChips = BattleChipCatalog.defaultUnlockedIds.toSet();

  // Live focus timer state
  Timer? _focusTimer;
  int _focusRemainingSeconds = 0;
  int _focusTotalSeconds = 0;
  bool get isFocusActive => _focusRemainingSeconds > 0;
  int get focusRemainingSeconds => _focusRemainingSeconds;
  double get focusProgress => _focusTotalSeconds > 0
      ? 1.0 - (_focusRemainingSeconds / _focusTotalSeconds)
      : 0.0;

  NaviEmote _currentEmote = NaviEmote.idle;
  int _emoteVersion = 0;
  NaviEmote get currentEmote => _currentEmote;
  int get emoteVersion => _emoteVersion;

  List<NetNaviProfile> get navis => List.unmodifiable(_navis);
  NetNaviProfile get activeNavi => _navis.firstWhere(
        (n) => n.id == _activeNaviId,
        orElse: () => _navis.first,
      );

  int get zenny => _zenny;
  int get wins => _wins;
  int get losses => _losses;
  Set<String> get unlockedChips => Set.unmodifiable(_unlockedChips);

  String get rank {
    if (_wins >= 20) return 'OMEGA';
    if (_wins >= 12) return 'S-RANK';
    if (_wins >= 7) return 'A-RANK';
    if (_wins >= 4) return 'B-RANK';
    if (_wins >= 2) return 'C-RANK';
    return 'D-RANK';
  }

  Future<void> load() async {
    if (_loaded) return;
    try {
      final navisRaw = await _prefs.getString(_kNavisKey);
      if (navisRaw != null && navisRaw.isNotEmpty) {
        final decoded = jsonDecode(navisRaw) as List;
        final parsed = decoded
            .whereType<Map<String, dynamic>>()
            .map(NetNaviProfile.fromJson)
            .toList();
        if (parsed.isNotEmpty) {
          _navis = parsed;
        }
      }

      // One-time seed so existing profiles also start with 3 default characters
      final seeded = await _prefs.getBool(_kRosterSeededKey) ?? false;
      if (!seeded) {
        if (_navis.length < 3) {
          for (final starter in NetNaviProfile.defaultRoster()) {
            if (_navis.length >= 3) break;
            if (!_navis.any((n) => n.id == starter.id)) {
              _navis.add(starter);
            }
          }
          await _saveNavis();
        }
        await _prefs.setBool(_kRosterSeededKey, true);
      }

      final activeId = await _prefs.getString(_kActiveIdKey);
      if (activeId != null && _navis.any((n) => n.id == activeId)) {
        _activeNaviId = activeId;
      } else {
        _activeNaviId = _navis.first.id;
      }

      _zenny = await _prefs.getInt(_kZennyKey) ?? _zenny;
      _wins = await _prefs.getInt(_kWinsKey) ?? _wins;
      _losses = await _prefs.getInt(_kLossesKey) ?? _losses;

      final unlockedRaw = await _prefs.getStringList(_kUnlockedChipsKey);
      if (unlockedRaw != null && unlockedRaw.isNotEmpty) {
        _unlockedChips = {
          ...BattleChipCatalog.defaultUnlockedIds,
          ...unlockedRaw,
        };
      }
    } catch (_) {
      // Fall back gracefully to clean defaults if storage is unavailable.
    }

    _loaded = true;
    notifyListeners();
  }

  Future<void> _saveNavis() async {
    await _prefs.setString(
      _kNavisKey,
      jsonEncode(_navis.map((n) => n.toJson()).toList()),
    );
    await _prefs.setString(_kActiveIdKey, _activeNaviId);
  }

  Future<void> _saveEconomy() async {
    await _prefs.setInt(_kZennyKey, _zenny);
    await _prefs.setInt(_kWinsKey, _wins);
    await _prefs.setInt(_kLossesKey, _losses);
    await _prefs.setStringList(_kUnlockedChipsKey, _unlockedChips.toList());
  }

  void triggerEmote(NaviEmote emote) {
    _currentEmote = emote;
    _emoteVersion++;
    notifyListeners();
  }

  void selectActiveNavi(String id) {
    if (_navis.any((n) => n.id == id)) {
      _activeNaviId = id;
      notifyListeners();
      unawaited(_saveNavis());
    }
  }

  void updateActiveNavi(NetNaviProfile updated) {
    final idx = _navis.indexWhere((n) => n.id == updated.id);
    if (idx >= 0) {
      _navis[idx] = updated;
    } else {
      _navis.add(updated);
      _activeNaviId = updated.id;
    }
    notifyListeners();
    unawaited(_saveNavis());
  }

  /// Captures a deep copy of the current roster & active selection so Customize can revert on Cancel.
  ({List<NetNaviProfile> navis, String activeNaviId}) captureRosterSnapshot() {
    return (
      navis: _navis.map((n) => NetNaviProfile.fromJson(n.toJson())).toList(),
      activeNaviId: _activeNaviId,
    );
  }

  /// Restores a previously captured roster snapshot (discarding unsaved Customize edits).
  void restoreRosterSnapshot(
    ({List<NetNaviProfile> navis, String activeNaviId}) snapshot,
  ) {
    if (snapshot.navis.isEmpty) return;
    _navis = snapshot.navis.map((n) => NetNaviProfile.fromJson(n.toJson())).toList();
    _activeNaviId = _navis.any((n) => n.id == snapshot.activeNaviId)
        ? snapshot.activeNaviId
        : _navis.first.id;
    notifyListeners();
    unawaited(_saveNavis());
  }

  NetNaviProfile createNewNavi({String? name}) {
    final idx = _navis.length + 1;
    final paletteOptions = [
      (0xFF00897B, 0xFF082624, 0xFF00FFAA),
      (0xFFD84315, 0xFF2E120A, 0xFFFFAB00),
      (0xFF6A1B9A, 0xFF1A092B, 0xFFE040FB),
      (0xFF0277BD, 0xFF091E36, 0xFF40C4FF),
      (0xFFF9A825, 0xFF241E0A, 0xFFFFFF00),
    ];
    final pick = paletteOptions[idx % paletteOptions.length];
    final created = NetNaviProfile(
      id: 'navi_${DateTime.now().millisecondsSinceEpoch}',
      name: name ?? 'Navi$idx.EXE',
      operatorName: activeNavi.operatorName,
      helmet: HelmetStyle.values[idx % HelmetStyle.values.length],
      chassis: ChassisStyle.values[idx % ChassisStyle.values.length],
      weapon: WeaponStyle.values[idx % WeaponStyle.values.length],
      backModule: BackModuleStyle.values[(idx % (BackModuleStyle.values.length - 1)) + 1],
      personality: NaviPersonality.values[idx % NaviPersonality.values.length],
      exAbility: ExAbility.values[idx % ExAbility.values.length],
      primaryColorValue: pick.$1,
      secondaryColorValue: pick.$2,
      glowColorValue: pick.$3,
      chipFolder: List<String>.from(NetNaviProfile.defaultStarterFolder),
      title: 'Custom NetNavi #$idx',
    );
    _navis.add(created);
    _activeNaviId = created.id;
    notifyListeners();
    unawaited(_saveNavis());
    return created;
  }

  void deleteNavi(String id) {
    if (_navis.length <= 1) return;
    _navis.removeWhere((n) => n.id == id);
    if (_activeNaviId == id) {
      _activeNaviId = _navis.first.id;
    }
    notifyListeners();
    unawaited(_saveNavis());
  }

  NetNaviProfile? importNaviFromShareCode(String code, {bool setActive = true}) {
    final parsed = NetNaviProfile.tryFromShareCode(code);
    if (parsed == null) return null;
    _navis.add(parsed);
    if (setActive) {
      _activeNaviId = parsed.id;
    }
    notifyListeners();
    unawaited(_saveNavis());
    return parsed;
  }

  bool unlockChip(BattleChip chip) {
    if (_unlockedChips.contains(chip.id)) return true;
    if (_zenny < chip.costZenny) return false;
    _zenny -= chip.costZenny;
    _unlockedChips.add(chip.id);
    notifyListeners();
    unawaited(_saveEconomy());
    return true;
  }

  void recordBattleResult({required bool won, required int rewardZenny}) {
    if (won) {
      _wins++;
      _zenny += rewardZenny;
    } else {
      _losses++;
      _zenny += (rewardZenny * 0.25).round();
    }
    notifyListeners();
    unawaited(_saveEconomy());
  }

  void startFocusTimer(int minutes) {
    _focusTimer?.cancel();
    _focusTotalSeconds = minutes * 60;
    _focusRemainingSeconds = _focusTotalSeconds;
    _currentEmote = NaviEmote.focusSync;
    _emoteVersion++;
    _focusTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_focusRemainingSeconds <= 1) {
        timer.cancel();
        _focusRemainingSeconds = 0;
        _zenny += 75;
        _currentEmote = NaviEmote.celebrate;
        _emoteVersion++;
        notifyListeners();
        unawaited(_saveEconomy());
      } else {
        _focusRemainingSeconds--;
        notifyListeners();
      }
    });
    notifyListeners();
  }

  void stopFocusTimer() {
    _focusTimer?.cancel();
    _focusRemainingSeconds = 0;
    _focusTotalSeconds = 0;
    _currentEmote = NaviEmote.idle;
    _emoteVersion++;
    notifyListeners();
  }

  @override
  void dispose() {
    _focusTimer?.cancel();
    super.dispose();
  }
}
