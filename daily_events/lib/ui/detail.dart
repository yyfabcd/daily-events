import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/event.dart';
import 'format.dart';
import 'theme.dart';
import 'editor.dart';
import 'background.dart';
import 'note_text.dart';
import '../data/event_store.dart';

class EventDetail extends StatefulWidget {
  const EventDetail({
    super.key,
    required this.event,
    required this.store,
    this.focusNotes = false,
    this.events = const [],
    this.onChanged,
  });
  final Event event;
  final EventStore store;
  final bool focusNotes;
  final List<Event> events;
  final ValueChanged<Event>? onChanged;
  @override
  State<EventDetail> createState() => _EventDetailState();
}

class _EventDetailState extends State<EventDetail> {
  static const _mapChannel = MethodChannel('daily_events/maps');
  final _notesKey = GlobalKey();
  late final Timer _clock;
  late Event _event;
  bool _deleting = false;
  @override
  void initState() {
    super.initState();
    _event = widget.event;
    _clock = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted && (ModalRoute.of(context)?.isCurrent ?? true)) {
        setState(() {});
      }
    });
    if (widget.focusNotes) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_notesKey.currentContext != null) {
          Scrollable.ensureVisible(
            _notesKey.currentContext!,
            duration: Duration.zero,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _clock.cancel();
    super.dispose();
  }

  Future<void> _edit({bool notes = false}) async {
    if (_deleting) return;
    final result = await Navigator.of(context).push<Event>(
      DailyPageRoute(
        builder: (_) => EventEditor(
          store: widget.store,
          event: _event,
          focusNotes: notes,
          events: widget.events,
        ),
      ),
    );
    if (result == null || !mounted) return;
    setState(() => _event = result);
    widget.onChanged?.call(result);
  }

  Future<void> _delete() async {
    if (_deleting) return;
    setState(() => _deleting = true);
    try {
      final deletion = await widget.store.deleteEvent(_event.id);
      if (!mounted) return;
      setState(() => _deleting = false);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.pop(context, deletion);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _deleting = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('删除失败，记录未被移除，请重试')));
    }
  }

  Future<void> _openMap(String location) async {
    final query = location.trim();
    if (query.isEmpty) return;
    try {
      await _mapChannel.invokeMethod<void>('open', query);
    } on PlatformException catch (e) {
      _offerCopyLocation(query, e.message);
    } on MissingPluginException {
      _offerCopyLocation(query, null);
    }
  }

  void _offerCopyLocation(String location, String? message) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 4),
        persist: false,
        content: Text(
          message != null && message.isNotEmpty ? message : '未找到可用的地图应用',
        ),
        action: SnackBarAction(
          label: '复制地点',
          onPressed: () {
            Clipboard.setData(ClipboardData(text: location));
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final event = _event;
    return MonetBackdrop(
      scene: MonetScene.mist,
      child: PopScope<EventDeletion>(
        canPop: !_deleting,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            actions: [
              TextButton(
                onPressed: _deleting ? null : _edit,
                child: const Text('编辑'),
              ),
              PopupMenuButton<String>(
                tooltip: '事件操作',
                enabled: !_deleting,
                icon: const Icon(Icons.more_horiz),
                onSelected: (_) => _delete(),
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'delete',
                    child: Text(
                      '删除事件',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              ColorPanel(
                color: sage,
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event.statusAt(DateTime.now()).label,
                      style: const TextStyle(color: accent, fontSize: 14),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      event.title,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              ColorPanel(
                color: water,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 2),
                      child: Icon(
                        Icons.calendar_month_outlined,
                        size: 20,
                        color: muted,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            event.date == null ? '尚未安排' : dayLabel(event.date!),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            eventTime(event),
                            style: const TextStyle(color: muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (event.location.trim().isNotEmpty) ...[
                const SizedBox(height: 16),
                ColorPanel(
                  color: reed,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            size: 20,
                            color: muted,
                          ),
                          const SizedBox(width: 14),
                          Expanded(child: SelectableText(event.location)),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(48, 48),
                          ),
                          onPressed: () => _openMap(event.location),
                          icon: const Icon(Icons.map_outlined, size: 22),
                          label: const Text('查看地图'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              ColorPanel(
                color: mist,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '备注',
                      key: _notesKey,
                      style: const TextStyle(color: muted, fontSize: 12),
                    ),
                    const SizedBox(height: 16),
                    NoteText(event.notes.isEmpty ? '暂无备注' : event.notes),
                    const SizedBox(height: 20),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(48, 48),
                        ),
                        onPressed: () => _edit(notes: true),
                        icon: const Icon(Icons.edit_note_outlined, size: 22),
                        label: const Text('编辑备注'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
