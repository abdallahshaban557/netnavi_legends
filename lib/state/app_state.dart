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
  static const _kActiveIdKey = 'nnl_active_navi_v1';
  static const _kZennyKey = 'nnl_zenny_v1';
  static const _kWinsKey = 'nnl_wins_v1';
  static const _kLossesKey = 'nnl_losses_v1';
  static const _kUnlockedChipsKey = 'nnl_unlocked_chips_v1';
  static const _kTasksKey = 'nnl_tasks_v1';
  static const _kNotesKey = 'nnl_notes_v1';
  static const _kChatKey = 'nnl_chat_v1';

  bool _loaded = false;
  bool get loaded => _loaded;

  List<NetNaviProfile> _navis = [NetNaviProfile.defaultStarter()];
  String _activeNaviId = NetNaviProfile.defaultStarter().id;
  int _zenny = 350;
  int _wins = 0;
  int _losses = 0;
  Set<String> _unlockedChips = BattleChipCatalog.defaultUnlockedIds.toSet();

  List<NetTask> _tasks = [
    const NetTask(
      id: 'task_welcome_1',
      title: 'Customize your NetNavi look & abilities in Navi Lab',
      highPriority: true,
      zennyReward: 60,
    ),
    const NetTask(
      id: 'task_welcome_2',
      title: 'Win your first NetBattle against ProtoEdge.EXE',
      zennyReward: 80,
    ),
    const NetTask(
      id: 'task_welcome_3',
      title: 'Try a 5-minute Focus Sync with your Navi',
      zennyReward: 50,
    ),
  ];

  List<NaviNote> _notes = [
    NaviNote(
      id: 'note_welcome',
      title: 'Elemental Counter Chart',
      body: 'Heat > Wood > Elec > Aqua > Heat (2× damage!). Cyber deals 1.35× to all elements.',
      updatedIso: DateTime.now().toIso8601String(),
    ),
  ];

  List<AssistantMessage> _messages = [];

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
  List<NetTask> get tasks => List.unmodifiable(_tasks);
  List<NaviNote> get notes => List.unmodifiable(_notes);
  List<AssistantMessage> get messages => List.unmodifiable(_messages);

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

      final tasksRaw = await _prefs.getString(_kTasksKey);
      if (tasksRaw != null && tasksRaw.isNotEmpty) {
        final decoded = jsonDecode(tasksRaw) as List;
        _tasks = decoded
            .whereType<Map<String, dynamic>>()
            .map(NetTask.fromJson)
            .toList();
      }

      final notesRaw = await _prefs.getString(_kNotesKey);
      if (notesRaw != null && notesRaw.isNotEmpty) {
        final decoded = jsonDecode(notesRaw) as List;
        _notes = decoded
            .whereType<Map<String, dynamic>>()
            .map(NaviNote.fromJson)
            .toList();
      }

      final chatRaw = await _prefs.getString(_kChatKey);
      if (chatRaw != null && chatRaw.isNotEmpty) {
        final decoded = jsonDecode(chatRaw) as List;
        _messages = decoded
            .whereType<Map<String, dynamic>>()
            .map(AssistantMessage.fromJson)
            .toList();
      }
    } catch (_) {
      // Fall back gracefully to clean defaults if storage is unavailable.
    }

    if (_messages.isEmpty) {
      final pending = _tasks.where((t) => !t.completed).length;
      _messages = [
        AssistantMessage(
          id: 'welcome_msg',
          fromUser: false,
          text: NaviAssistantBrain.greetingFor(activeNavi, pending, _zenny),
          timestampIso: DateTime.now().toIso8601String(),
          badge: 'PET ONLINE',
        ),
      ];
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

  Future<void> _saveAssistant() async {
    await _prefs.setString(
      _kTasksKey,
      jsonEncode(_tasks.map((t) => t.toJson()).toList()),
    );
    await _prefs.setString(
      _kNotesKey,
      jsonEncode(_notes.map((n) => n.toJson()).toList()),
    );
    await _prefs.setString(
      _kChatKey,
      jsonEncode(_messages.take(60).map((m) => m.toJson()).toList()),
    );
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

  NetNaviProfile createNewNavi({String? name}) {
    final idx = _navis.length + 1;
    final paletteOptions = [
      (0xFF00897B, 0xFF082624, 0xFF00FFAA, NaviElement.wood),
      (0xFFD84315, 0xFF2E120A, 0xFFFFAB00, NaviElement.heat),
      (0xFF6A1B9A, 0xFF1A092B, 0xFFE040FB, NaviElement.cyber),
      (0xFF0277BD, 0xFF091E36, 0xFF40C4FF, NaviElement.aqua),
      (0xFFF9A825, 0xFF241E0A, 0xFFFFFF00, NaviElement.elec),
    ];
    final pick = paletteOptions[idx % paletteOptions.length];
    final created = NetNaviProfile(
      id: 'navi_${DateTime.now().millisecondsSinceEpoch}',
      name: name ?? 'Navi$idx.EXE',
      operatorName: activeNavi.operatorName,
      element: pick.$4,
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

  // ---- PET Personal Assistant Operations ----

  void sendAssistantMessage(String rawText) {
    final text = rawText.trim();
    if (text.isEmpty) return;

    final now = DateTime.now().toIso8601String();
    _messages.add(
      AssistantMessage(
        id: 'u_${DateTime.now().microsecondsSinceEpoch}',
        fromUser: true,
        text: text,
        timestampIso: now,
      ),
    );

    final response = NaviAssistantBrain.respond(
      input: text,
      navi: activeNavi,
      tasks: _tasks,
      notes: _notes,
      zenny: _zenny,
      wins: _wins,
      losses: _losses,
      rank: rank,
    );

    if (response.newTaskTitle != null) {
      addTask(
        response.newTaskTitle!,
        highPriority: response.newTaskPriority,
        silent: true,
      );
    }
    if (response.newNoteTitle != null && response.newNoteBody != null) {
      addNote(response.newNoteTitle!, response.newNoteBody!, silent: true);
    }
    if (response.startFocusMinutes != null) {
      startFocusTimer(response.startFocusMinutes!, silent: true);
    }

    _messages.add(
      AssistantMessage(
        id: 'n_${DateTime.now().microsecondsSinceEpoch + 1}',
        fromUser: false,
        text: response.reply,
        timestampIso: DateTime.now().toIso8601String(),
        badge: response.badge,
      ),
    );

    _currentEmote = response.emote;
    _emoteVersion++;
    notifyListeners();
    unawaited(_saveAssistant());
  }

  void addTask(String title, {bool highPriority = false, bool silent = false}) {
    final cleaned = title.trim();
    if (cleaned.isEmpty) return;
    _tasks.insert(
      0,
      NetTask(
        id: 'task_${DateTime.now().microsecondsSinceEpoch}',
        title: cleaned,
        highPriority: highPriority,
        zennyReward: highPriority ? 60 : 40,
      ),
    );
    if (!silent) {
      notifyListeners();
      unawaited(_saveAssistant());
    }
  }

  void toggleTask(String id) {
    final idx = _tasks.indexWhere((t) => t.id == id);
    if (idx < 0) return;
    final old = _tasks[idx];
    final nextDone = !old.completed;
    _tasks[idx] = old.copyWith(completed: nextDone);
    if (nextDone) {
      _zenny += old.zennyReward;
      _currentEmote = NaviEmote.celebrate;
      _emoteVersion++;
      unawaited(_saveEconomy());
    }
    notifyListeners();
    unawaited(_saveAssistant());
  }

  void deleteTask(String id) {
    _tasks.removeWhere((t) => t.id == id);
    notifyListeners();
    unawaited(_saveAssistant());
  }

  void addNote(String title, String body, {bool silent = false}) {
    _notes.insert(
      0,
      NaviNote(
        id: 'note_${DateTime.now().microsecondsSinceEpoch}',
        title: title.trim().isEmpty ? 'Data Log' : title.trim(),
        body: body.trim(),
        updatedIso: DateTime.now().toIso8601String(),
      ),
    );
    if (!silent) {
      notifyListeners();
      unawaited(_saveAssistant());
    }
  }

  void deleteNote(String id) {
    _notes.removeWhere((n) => n.id == id);
    notifyListeners();
    unawaited(_saveAssistant());
  }

  void startFocusTimer(int minutes, {bool silent = false}) {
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
        _messages.add(
          AssistantMessage(
            id: 'focus_done_${DateTime.now().microsecondsSinceEpoch}',
            fromUser: false,
            text:
                'NetLink Focus Sync complete! Awesome work, ${activeNavi.operatorName}! +75 Zenny awarded to your PET!',
            timestampIso: DateTime.now().toIso8601String(),
            badge: '+75 ZENNY',
          ),
        );
        notifyListeners();
        unawaited(_saveEconomy());
        unawaited(_saveAssistant());
      } else {
        _focusRemainingSeconds--;
        notifyListeners();
      }
    });
    if (!silent) notifyListeners();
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
