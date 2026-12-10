import 'dart:math' as math;
import 'package:netnavi_legends/models/battle_chips.dart';
import 'package:netnavi_legends/models/navi_models.dart';

enum NaviEmote {
  idle,
  wave,
  celebrate,
  scan,
  charge,
  focusSync,
}

class AssistantMessage {
  const AssistantMessage({
    required this.id,
    required this.fromUser,
    required this.text,
    required this.timestampIso,
    this.badge,
  });

  final String id;
  final bool fromUser;
  final String text;
  final String timestampIso;
  final String? badge;

  Map<String, dynamic> toJson() => {
        'id': id,
        'u': fromUser,
        't': text,
        'ts': timestampIso,
        'b': badge,
      };

  factory AssistantMessage.fromJson(Map<String, dynamic> json) =>
      AssistantMessage(
        id: (json['id'] as String?) ?? '${DateTime.now().microsecondsSinceEpoch}',
        fromUser: (json['u'] as bool?) ?? false,
        text: (json['t'] as String?) ?? '',
        timestampIso: (json['ts'] as String?) ?? DateTime.now().toIso8601String(),
        badge: json['b'] as String?,
      );
}

class NetTask {
  const NetTask({
    required this.id,
    required this.title,
    this.completed = false,
    this.highPriority = false,
    this.zennyReward = 40,
  });

  final String id;
  final String title;
  final bool completed;
  final bool highPriority;
  final int zennyReward;

  NetTask copyWith({
    String? title,
    bool? completed,
    bool? highPriority,
  }) =>
      NetTask(
        id: id,
        title: title ?? this.title,
        completed: completed ?? this.completed,
        highPriority: highPriority ?? this.highPriority,
        zennyReward: zennyReward,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        't': title,
        'c': completed,
        'p': highPriority,
        'z': zennyReward,
      };

  factory NetTask.fromJson(Map<String, dynamic> json) => NetTask(
        id: (json['id'] as String?) ?? '${DateTime.now().microsecondsSinceEpoch}',
        title: (json['t'] as String?) ?? 'NetOp Mission',
        completed: (json['c'] as bool?) ?? false,
        highPriority: (json['p'] as bool?) ?? false,
        zennyReward: (json['z'] as num?)?.toInt() ?? 40,
      );
}

class NaviNote {
  const NaviNote({
    required this.id,
    required this.title,
    required this.body,
    required this.updatedIso,
  });

  final String id;
  final String title;
  final String body;
  final String updatedIso;

  Map<String, dynamic> toJson() => {
        'id': id,
        't': title,
        'b': body,
        'u': updatedIso,
      };

  factory NaviNote.fromJson(Map<String, dynamic> json) => NaviNote(
        id: (json['id'] as String?) ?? '${DateTime.now().microsecondsSinceEpoch}',
        title: (json['t'] as String?) ?? 'Data Log',
        body: (json['b'] as String?) ?? '',
        updatedIso: (json['u'] as String?) ?? DateTime.now().toIso8601String(),
      );
}

class AssistantResponse {
  const AssistantResponse({
    required this.reply,
    required this.emote,
    this.badge,
    this.newTaskTitle,
    this.newTaskPriority = false,
    this.newNoteTitle,
    this.newNoteBody,
    this.startFocusMinutes,
  });

  final String reply;
  final NaviEmote emote;
  final String? badge;
  final String? newTaskTitle;
  final bool newTaskPriority;
  final String? newNoteTitle;
  final String? newNoteBody;
  final int? startFocusMinutes;
}

/// Personality-aware PET Assistant engine driven by the user's custom NetNavi.
class NaviAssistantBrain {
  static String greetingFor(NetNaviProfile navi, int pendingTasks, int zenny) {
    final op = navi.operatorName;
    return switch (navi.personality) {
      NaviPersonality.tactical =>
        'PET Link synchronized, $op. ${navi.name} online (${navi.element.label} build, ${navi.stats.maxHp} HP). '
            'You have $pendingTasks active mission(s) and $zenny Zenny available. Issue a command or type "help".',
      NaviPersonality.cheerful =>
        'Jack in! Hey $op, ${navi.name} here and ready to roll! '
            'We\'ve got $pendingTasks task(s) on our PET radar and $zenny Zenny in the bank. Want to knock out a task or hit the NetBattle Arena?',
      NaviPersonality.stoic =>
        '${navi.name} standing by, $op. Systems optimal at ${navi.stats.maxHp} HP. '
            '$pendingTasks objective(s) remain. State your directive.',
      NaviPersonality.rebel =>
        'Yo $op! ${navi.name} just jacked into the grid — ${navi.element.label} circuits humming hot! '
            '$pendingTasks mission(s) queued and $zenny Z ready to spend. Let\'s break some viruses or crush your to-do list!',
    };
  }

  static AssistantResponse respond({
    required String input,
    required NetNaviProfile navi,
    required List<NetTask> tasks,
    required List<NaviNote> notes,
    required int zenny,
    required int wins,
    required int losses,
    required String rank,
  }) {
    final trimmed = input.trim();
    final lower = trimmed.toLowerCase();
    final op = navi.operatorName;

    // 1. Add task command
    final taskMatch = RegExp(
      r'^(?:add\s+task|task|todo|remind\s+me(?:\s+to)?)\s+(.+)$',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (taskMatch != null) {
      final rawTitle = taskMatch.group(1)!.trim();
      final urgent = rawTitle.toLowerCase().contains('urgent') ||
          rawTitle.contains('!');
      return AssistantResponse(
        reply: _voice(
          navi,
          tactical: 'Mission logged: "$rawTitle". Complete it to claim +40 Zenny.',
          cheerful: 'Got it, $op! Added "$rawTitle" to your PET mission queue (+40 Zenny reward)!',
          stoic: 'Directive recorded: "$rawTitle". Focus until completion.',
          rebel: 'Locked in "$rawTitle" on the board! Clear it and we pocket +40 Z.',
        ),
        emote: NaviEmote.wave,
        badge: 'TASK LOGGED',
        newTaskTitle: rawTitle,
        newTaskPriority: urgent,
      );
    }

    // 2. Save note command
    final noteMatch = RegExp(
      r'^(?:note|save\s+note|remember)\s+(.+)$',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (noteMatch != null) {
      final content = noteMatch.group(1)!.trim();
      final title = content.length > 26 ? '${content.substring(0, 26)}…' : content;
      return AssistantResponse(
        reply: _voice(
          navi,
          tactical: 'Stored in PET Memory Vault under "$title".',
          cheerful: 'Saved safely in my memory banks, $op! You can read it anytime in Notes.',
          stoic: 'Data archived cleanly: "$title".',
          rebel: 'Stashed that intel in the encrypted vault: "$title".',
        ),
        emote: NaviEmote.scan,
        badge: 'MEMORY SAVED',
        newNoteTitle: title,
        newNoteBody: content,
      );
    }

    // 3. Focus timer command
    final focusMatch = RegExp(
      r'^(?:focus|pomodoro|timer|sync)(?:\s+(\d+))?',
      caseSensitive: false,
    ).firstMatch(lower);
    if (focusMatch != null) {
      final mins = (int.tryParse(focusMatch.group(1) ?? '') ?? 25).clamp(1, 90);
      return AssistantResponse(
        reply: _voice(
          navi,
          tactical: 'Initiating $mins-minute NetLink Focus Sync. Blocking distractions.',
          cheerful: 'Full Synchro mode engaged for $mins minutes! Let\'s crush this together, $op!',
          stoic: '$mins-minute focus protocol active. Maintain discipline.',
          rebel: 'Turbo focus sync for $mins min — tuning out the noise, let\'s fly!',
        ),
        emote: NaviEmote.focusSync,
        badge: 'SYNC ${mins}M',
        startFocusMinutes: mins,
      );
    }

    // 4. Quick calculator (`calc 24 * 7` or `what is 128 + 64`)
    final mathMatch = RegExp(
      r'(?:calc|calculate|compute|what\s+is)?\s*(-?\d+(?:\.\d+)?)\s*([+\-*/x^])\s*(-?\d+(?:\.\d+)?)',
      caseSensitive: false,
    ).firstMatch(lower);
    if (mathMatch != null) {
      final a = double.tryParse(mathMatch.group(1)!) ?? 0;
      final opChar = mathMatch.group(2)!;
      final b = double.tryParse(mathMatch.group(3)!) ?? 0;
      double? res;
      if (opChar == '+') res = a + b;
      if (opChar == '-') res = a - b;
      if (opChar == '*' || opChar == 'x') res = a * b;
      if (opChar == '/' && b != 0) res = a / b;
      if (opChar == '^') res = math.pow(a, b).toDouble();
      if (res != null) {
        final formatted =
            res == res.roundToDouble() ? res.toInt().toString() : res.toStringAsFixed(4);
        return AssistantResponse(
          reply: _voice(
            navi,
            tactical: 'Computation complete: $a $opChar $b = $formatted.',
            cheerful: 'Easy math for a NetNavi! That comes out to $formatted!',
            stoic: 'Result: $formatted.',
            rebel: 'Instant CPU flex: $formatted.',
          ),
          emote: NaviEmote.scan,
          badge: 'CALC',
        );
      }
    }

    // 5. Analyze Navi / Deck / Build
    if (lower.contains('analyze') ||
        lower.contains('deck') ||
        lower.contains('folder') ||
        lower.contains('build')) {
      final chips = navi.chipFolder.map(BattleChipCatalog.byId).toList();
      final avgDmg = chips.fold<int>(0, (sum, c) => sum + c.damage) ~/
          math.max(1, chips.length);
      final codeCounts = <String, int>{};
      for (final c in chips) {
        codeCounts[c.code] = (codeCounts[c.code] ?? 0) + 1;
      }
      final topCode = codeCounts.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      final synergy = topCode.isNotEmpty
          ? 'Code "${topCode.first.key}" (${topCode.first.value} chips)'
          : 'Mixed';
      return AssistantResponse(
        reply: '${navi.name} Diagnostics:\n'
            '• Frame: ${navi.chassis.label} / ${navi.weapon.label} / ${navi.backModule.label}\n'
            '• Element: ${navi.element.label} (${navi.element.weaknessSummary})\n'
            '• Combat: ${navi.stats.maxHp} HP | Buster ${navi.stats.busterDamage} / Charge ${navi.stats.chargeShotDamage}\n'
            '• Folder: ${chips.length} chips, avg power $avgDmg, best combo synergy $synergy.\n'
            '• EX Skill: ${navi.exAbility.label}',
        emote: NaviEmote.charge,
        badge: 'DIAGNOSTICS',
      );
    }

    // 6. Virus scan / daily briefing / status
    if (lower.contains('scan') ||
        lower.contains('virus') ||
        lower.contains('status') ||
        lower.contains('brief')) {
      final openTasks = tasks.where((t) => !t.completed).length;
      final doneTasks = tasks.where((t) => t.completed).length;
      return AssistantResponse(
        reply: 'PET System Scan Complete — 0 Viruses Detected!\n'
            '• Operator: $op | Rank: $rank ($wins W / $losses L)\n'
            '• Wallet: $zenny Zenny | Vault Notes: ${notes.length}\n'
            '• Active Missions: $openTasks pending, $doneTasks completed\n'
            '• Tip: Completing PET missions awards Zenny to buy Giga Chips in the Arena Shop!',
        emote: NaviEmote.scan,
        badge: 'SYSTEM CLEAN',
      );
    }

    // 7. Battle tips / weakness chart
    if (lower.contains('tip') ||
        lower.contains('weak') ||
        lower.contains('battle') ||
        lower.contains('fight') ||
        lower.contains('strategy')) {
      return AssistantResponse(
        reply: 'NetBattle Tactical Brief:\n'
            '• Element Loop (2× DMG): Heat > Wood > Elec > Aqua > Heat.\n'
            '• Hold Buster to charge an elemental mega-shot while dodging!\n'
            '• In Chip Select, pair matching letter codes (or `*` wildcards) to queue up to 5 chips per turn!\n'
            '• Use AreaGrab early to push rivals back and land WideSword / CyberBlade combos.',
        emote: NaviEmote.charge,
        badge: 'TACTICS',
      );
    }

    // 8. Help command
    if (lower.contains('help') || lower == '?') {
      return AssistantResponse(
        reply: 'Available PET Commands for ${navi.name}:\n'
            '• "add task <mission>" — log a task (+40 Zenny when checked off)\n'
            '• "note <info>" — store a quick memory note\n'
            '• "focus 25" — start a 3D Sync Focus timer\n'
            '• "calc 128 * 4" — instant Navi calculator\n'
            '• "analyze build" — inspect your 3D Navi stats & chip synergy\n'
            '• "virus scan" — full PET briefing\n'
            '• "battle tips" — elemental loop & combo advice',
        emote: NaviEmote.wave,
        badge: 'COMMANDS',
      );
    }

    // 9. Greetings / cheer
    if (lower.contains('hello') ||
        lower.contains('hi') ||
        lower.contains('hey') ||
        lower.contains('yo')) {
      return AssistantResponse(
        reply: _voice(
          navi,
          tactical: 'Greetings, $op. All cyber-links green. What is our next objective?',
          cheerful: 'Hey $op! Always pumped to be in your PET! Ready to customize, focus, or NetBattle?',
          stoic: 'Ready when you are, $op.',
          rebel: 'Sup $op! Keep the voltage high — want to test our upgrades in the Arena?',
        ),
        emote: NaviEmote.wave,
      );
    }

    // Default conversational reply
    return AssistantResponse(
      reply: _voice(
        navi,
        tactical:
            'Understood, $op. I can log tasks ("add task ..."), archive notes ("note ..."), run a focus sync ("focus 25"), or analyze your chip folder ("analyze build").',
        cheerful:
            'Heard you loud and clear, $op! Try "add task ...", "focus 25", "analyze build", or "battle tips" and I\'ll jump right on it!',
        stoic:
            'Acknowledged. Issue "add task", "note", "focus", "virus scan", or "analyze build" for direct execution.',
        rebel:
            'Copy that, $op! Toss me a command like "add task", "focus 20", "calc 42*8", or "battle tips" and watch me work.',
      ),
      emote: NaviEmote.celebrate,
    );
  }

  static String _voice(
    NetNaviProfile navi, {
    required String tactical,
    required String cheerful,
    required String stoic,
    required String rebel,
  }) =>
      switch (navi.personality) {
        NaviPersonality.tactical => tactical,
        NaviPersonality.cheerful => cheerful,
        NaviPersonality.stoic => stoic,
        NaviPersonality.rebel => rebel,
      };
}
