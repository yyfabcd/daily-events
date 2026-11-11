import 'dart:async';

import 'package:flutter/material.dart';

import '../domain/event.dart';
import 'format.dart';
import 'theme.dart';
import 'editor.dart';
import 'background.dart';
import '../data/event_store.dart';

class EventDetail extends StatefulWidget {
  const EventDetail({
    super.key,
    required this.event,
    required this.store,
    this.focusNotes = false,
    this.onChanged,
  });
  final Event event;
  final EventStore store;
  final bool focusNotes;
  final ValueChanged<Event>? onChanged;
  @override
  State<EventDetail> createState() => _EventDetailState();
}

class _EventDetailState extends State<EventDetail> {
  final _notesKey = GlobalKey();
  late final Timer _clock;
  late Event _event;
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
    final result = await Navigator.of(context).push<Event>(
      DailyPageRoute(
        builder: (_) =>
            EventEditor(store: widget.store, event: _event, focusNotes: notes),
      ),
    );
    if (result == null || !mounted) return;
    setState(() => _event = result);
    widget.onChanged?.call(result);
  }

  @override
  Widget build(BuildContext context) {
    final event = _event;
    return MonetBackdrop(
      scene: MonetScene.mist,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          actions: [
            TextButton(onPressed: _edit, child: const Text('编辑')),
            const SizedBox(width: 12),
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
            if (event.location.isNotEmpty) ...[
              const SizedBox(height: 16),
              ColorPanel(
                color: reed,
                child: Row(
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
                  SelectableText(
                    event.notes.isEmpty ? '暂无备注' : event.notes,
                    style: const TextStyle(fontSize: 14, height: 1.85),
                  ),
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
    );
  }
}
