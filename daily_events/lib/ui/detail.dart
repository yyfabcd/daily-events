import 'dart:async';

import 'package:flutter/material.dart';

import '../domain/event.dart';
import 'format.dart';
import 'theme.dart';

class EventDetail extends StatefulWidget {
  const EventDetail({super.key, required this.event, this.focusNotes = false});
  final Event event;
  final bool focusNotes;
  @override
  State<EventDetail> createState() => _EventDetailState();
}

class _EventDetailState extends State<EventDetail> {
  final _notesKey = GlobalKey();
  late final Timer _clock;
  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
    if (widget.focusNotes) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_notesKey.currentContext != null) {
          Scrollable.ensureVisible(
            _notesKey.currentContext!,
            duration: const Duration(milliseconds: 250),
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

  @override
  Widget build(BuildContext context) {
    final event = widget.event;
    return Scaffold(
      appBar: AppBar(
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('编辑'),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(26, 28, 26, 40),
        children: [
          Text(
            event.statusAt(DateTime.now()).label,
            style: const TextStyle(color: accent, fontSize: 14),
          ),
          const SizedBox(height: 12),
          Text(event.title, style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 32),
          Row(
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
                    Text(event.date == null ? '尚未安排' : dayLabel(event.date!)),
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
          if (event.location.isNotEmpty) ...[
            const SizedBox(height: 24),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.location_on_outlined, size: 20, color: muted),
                const SizedBox(width: 14),
                Expanded(child: SelectableText(event.location)),
              ],
            ),
          ],
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Divider(),
          ),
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
              onPressed: () => Navigator.pop(context, true),
              icon: const Icon(Icons.edit_note_outlined, size: 22),
              label: const Text('编辑备注'),
            ),
          ),
        ],
      ),
    );
  }
}
