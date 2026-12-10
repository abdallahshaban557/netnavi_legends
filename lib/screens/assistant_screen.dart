import 'package:material_ui/material_ui.dart';
import 'package:netnavi_legends/models/assistant_models.dart';
import 'package:netnavi_legends/models/navi_models.dart';
import 'package:netnavi_legends/state/app_state.dart';
import 'package:netnavi_legends/widgets/navi_stage_view.dart';

class AssistantScreen extends StatefulWidget {
  const AssistantScreen({
    super.key,
    required this.appState,
    required this.onJumpToArena,
    required this.onJumpToLab,
  });

  final AppState appState;
  final VoidCallback onJumpToArena;
  final VoidCallback onJumpToLab;

  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<AssistantScreen> {
  int _panelTab = 0; // 0 = Comms Chat, 1 = NetOp Missions, 2 = Memory Vault
  final TextEditingController _chatCtrl = TextEditingController();
  final TextEditingController _taskCtrl = TextEditingController();
  final TextEditingController _noteTitleCtrl = TextEditingController();
  final TextEditingController _noteBodyCtrl = TextEditingController();
  final ScrollController _chatScroll = ScrollController();

  @override
  void dispose() {
    _chatCtrl.dispose();
    _taskCtrl.dispose();
    _noteTitleCtrl.dispose();
    _noteBodyCtrl.dispose();
    _chatScroll.dispose();
    super.dispose();
  }

  void _sendChat([String? preset]) {
    final text = preset ?? _chatCtrl.text;
    if (text.trim().isEmpty) return;
    widget.appState.sendAssistantMessage(text);
    if (preset == null) _chatCtrl.clear();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_chatScroll.hasClients) {
        _chatScroll.animateTo(
          _chatScroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  String _formatTimer(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final navi = widget.appState.activeNavi;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 860;
        final naviPanel = _buildNaviTerminalPanel(navi);
        final deskPanel = _buildAssistantDeck(navi);

        if (isWide) {
          return Row(
            children: [
              Expanded(flex: 5, child: naviPanel),
              const VerticalDivider(width: 1, color: Color(0x3300E5FF)),
              Expanded(flex: 6, child: deskPanel),
            ],
          );
        }
        return Column(
          children: [
            SizedBox(height: 290, child: naviPanel),
            const Divider(height: 1, color: Color(0x3300E5FF)),
            Expanded(child: deskPanel),
          ],
        );
      },
    );
  }

  Widget _buildNaviTerminalPanel(NetNaviProfile navi) {
    final state = widget.appState;
    final activeEmote =
        state.isFocusActive ? NaviEmote.focusSync : state.currentEmote;

    return Container(
      color: const Color(0xFF050A15),
      child: Stack(
        fit: StackFit.expand,
        children: [
          NaviStageView(
            profile: navi,
            emote: activeEmote,
            emoteVersion: state.emoteVersion,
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
                border: Border.all(color: navi.glowColor.withValues(alpha: 0.65)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(navi.element.icon, size: 15, color: navi.glowColor),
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
                    '${navi.personality.label} AI • ${navi.element.label} • ${navi.stats.maxHp} HP',
                    style: const TextStyle(color: Colors.white70, fontSize: 10),
                  ),
                ],
              ),
            ),
          ),
          // Bottom Focus Sync & Quick Launch Card
          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xDD071326),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: state.isFocusActive
                      ? const Color(0xFF00FFAA)
                      : const Color(0x4400E5FF),
                ),
              ),
              child: state.isFocusActive
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.sync, color: Color(0xFF00FFAA), size: 18),
                            const SizedBox(width: 8),
                            const Text(
                              'NETLINK FOCUS SYNC ACTIVE',
                              style: TextStyle(
                                color: Color(0xFF00FFAA),
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.0,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              _formatTimer(state.focusRemainingSeconds),
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton(
                              tooltip: 'Cancel Focus Sync',
                              onPressed: state.stopFocusTimer,
                              icon: const Icon(Icons.stop_circle, color: Colors.redAccent),
                              visualDensity: VisualDensity.compact,
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        LinearProgressIndicator(
                          value: state.focusProgress,
                          color: const Color(0xFF00FFAA),
                          backgroundColor: const Color(0xFF12233E),
                        ),
                      ],
                    )
                  : Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.timer_outlined, size: 16, color: Color(0xFF00E5FF)),
                            const SizedBox(width: 6),
                            const Text(
                              'FOCUS SYNC:',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Colors.white70,
                              ),
                            ),
                            const SizedBox(width: 6),
                            _focusPill(5),
                            const SizedBox(width: 4),
                            _focusPill(15),
                            const SizedBox(width: 4),
                            _focusPill(25),
                          ],
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            OutlinedButton.icon(
                              onPressed: widget.onJumpToLab,
                              icon: const Icon(Icons.build_outlined, size: 14),
                              label: const Text('Customize', style: TextStyle(fontSize: 11)),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                minimumSize: Size.zero,
                              ),
                            ),
                            const SizedBox(width: 6),
                            FilledButton.icon(
                              onPressed: widget.onJumpToArena,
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

  Widget _focusPill(int minutes) {
    return InkWell(
      onTap: () => widget.appState.startFocusTimer(minutes),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFF102544),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0x5500E5FF)),
        ),
        child: Text(
          '${minutes}m',
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: Color(0xFF80F0FF),
          ),
        ),
      ),
    );
  }

  Widget _buildAssistantDeck(NetNaviProfile navi) {
    final openTasks = widget.appState.tasks.where((t) => !t.completed).length;

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          color: const Color(0xFF091428),
          child: Row(
            children: [
              _deckTab(0, Icons.chat_bubble_outline, 'PET COMMS'),
              const SizedBox(width: 8),
              _deckTab(1, Icons.check_circle_outline, 'MISSIONS ($openTasks)'),
              const SizedBox(width: 8),
              _deckTab(2, Icons.note_alt_outlined, 'VAULT (${widget.appState.notes.length})'),
            ],
          ),
        ),
        Expanded(
          child: switch (_panelTab) {
            0 => _buildChatTab(navi),
            1 => _buildTasksTab(),
            _ => _buildNotesTab(),
          },
        ),
      ],
    );
  }

  Widget _deckTab(int idx, IconData icon, String label) {
    final selected = _panelTab == idx;
    return InkWell(
      onTap: () => setState(() => _panelTab = idx),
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

  Widget _buildChatTab(NetNaviProfile navi) {
    final msgs = widget.appState.messages;
    return Column(
      children: [
        // Quick action chips
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          color: const Color(0xFF071122),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _quickPrompt('Virus Scan', 'virus scan'),
                _quickPrompt('Analyze Build', 'analyze build'),
                _quickPrompt('Battle Tips', 'battle tips'),
                _quickPrompt('Focus 15m', 'focus 15'),
                _quickPrompt('Commands', 'help'),
              ],
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
            controller: _chatScroll,
            padding: const EdgeInsets.all(14),
            itemCount: msgs.length,
            itemBuilder: (context, index) {
              final m = msgs[index];
              return Align(
                alignment: m.fromUser ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 480),
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: m.fromUser
                        ? const Color(0xFF123663)
                        : const Color(0xFF0D1B33),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: m.fromUser
                          ? const Color(0x8800E5FF)
                          : navi.glowColor.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            m.fromUser ? navi.operatorName : navi.name,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.7,
                              color: m.fromUser ? const Color(0xFF80D8FF) : navi.glowColor,
                            ),
                          ),
                          if (m.badge != null) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                              decoration: BoxDecoration(
                                color: const Color(0x2800FFAA),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                m.badge!,
                                style: const TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF00FFAA),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        m.text,
                        style: const TextStyle(fontSize: 13, height: 1.38),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        Container(
          padding: const EdgeInsets.all(12),
          color: const Color(0xFF081224),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _chatCtrl,
                  onSubmitted: (_) => _sendChat(),
                  decoration: InputDecoration(
                    hintText: 'Ask ${navi.name} (e.g. "add task study", "calc 42*8", "virus scan")',
                    isDense: true,
                    border: const OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: _sendChat,
                icon: const Icon(Icons.send, size: 16),
                label: const Text('Send'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _quickPrompt(String label, String command) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ActionChip(
        label: Text(label, style: const TextStyle(fontSize: 11)),
        onPressed: () => _sendChat(command),
      ),
    );
  }

  Widget _buildTasksTab() {
    final tasks = widget.appState.tasks;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _taskCtrl,
                  onSubmitted: (_) {
                    if (_taskCtrl.text.trim().isNotEmpty) {
                      widget.appState.addTask(_taskCtrl.text);
                      _taskCtrl.clear();
                    }
                  },
                  decoration: const InputDecoration(
                    hintText: 'Add a real-life NetOp Mission (+40 Zenny when done!)',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: () {
                  if (_taskCtrl.text.trim().isNotEmpty) {
                    widget.appState.addTask(_taskCtrl.text);
                    _taskCtrl.clear();
                  }
                },
                child: const Text('+ Add'),
              ),
            ],
          ),
        ),
        Expanded(
          child: tasks.isEmpty
              ? const Center(
                  child: Text('No missions queued. Add one above!', style: TextStyle(color: Colors.white54)),
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: tasks.length,
                  itemBuilder: (context, index) {
                    final t = tasks[index];
                    return Card(
                      color: const Color(0xFF0D1B33),
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: Checkbox(
                          value: t.completed,
                          onChanged: (_) => widget.appState.toggleTask(t.id),
                        ),
                        title: Text(
                          t.title,
                          style: TextStyle(
                            fontSize: 13,
                            decoration: t.completed ? TextDecoration.lineThrough : null,
                            color: t.completed ? Colors.white38 : Colors.white,
                          ),
                        ),
                        subtitle: Text(
                          t.completed
                              ? 'Completed • Reward Claimed'
                              : '+${t.zennyReward} Zenny reward${t.highPriority ? ' • PRIORITY' : ''}',
                          style: TextStyle(
                            fontSize: 11,
                            color: t.completed
                                ? const Color(0xFF00FFAA)
                                : const Color(0xFFFFD166),
                          ),
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline, size: 18, color: Colors.white38),
                          onPressed: () => widget.appState.deleteTask(t.id),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildNotesTab() {
    final notes = widget.appState.notes;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _noteTitleCtrl,
                      decoration: const InputDecoration(
                        hintText: 'Note title...',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () {
                      if (_noteBodyCtrl.text.trim().isNotEmpty ||
                          _noteTitleCtrl.text.trim().isNotEmpty) {
                        widget.appState.addNote(_noteTitleCtrl.text, _noteBodyCtrl.text);
                        _noteTitleCtrl.clear();
                        _noteBodyCtrl.clear();
                      }
                    },
                    child: const Text('Save'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _noteBodyCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  hintText: 'Store battle notes, reminders, or ideas in your PET Memory Vault...',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: notes.length,
            itemBuilder: (context, index) {
              final n = notes[index];
              return Card(
                color: const Color(0xFF0D1B33),
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(n.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(n.body, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline, size: 18, color: Colors.white38),
                    onPressed: () => widget.appState.deleteNote(n.id),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
