import 'package:flutter/material.dart';

import '../domain/event.dart';
import '../data/event_store.dart';
import 'format.dart';

class OrderPage extends StatefulWidget {
  const OrderPage({
    super.key,
    required this.events,
    required this.store,
    required this.day,
  });
  final List<Event> events;
  final DateTime day;
  final EventStore store;
  @override
  State<OrderPage> createState() => _OrderPageState();
}

class _OrderPageState extends State<OrderPage> {
  late final items = widget.events.toList();
  bool saving = false;

  Future<void> save() async {
    if (saving) return;
    setState(() => saving = true);
    try {
      await widget.store.reorderDay(
        widget.day,
        items.map((e) => e.id).toList(),
      );
      if (mounted) {
        Navigator.pop(context, [
          for (var i = 0; i < items.length; i++) items[i].withOrder(i),
        ]);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => saving = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('顺序保存失败，请重新打开排序页再试')));
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving,
    child: Scaffold(
      appBar: AppBar(
        title: Text(dayLabel(widget.day)),
        actions: [
          TextButton(
            onPressed: saving ? null : save,
            child: const Text('保存顺序'),
          ),
        ],
      ),
      body: AbsorbPointer(
        absorbing: saving,
        child: ReorderableListView.builder(
          buildDefaultDragHandles: false,
          itemCount: items.length,
          onReorderItem: (from, to) =>
              setState(() => items.insert(to, items.removeAt(from))),
          itemBuilder: (context, i) => ListTile(
            key: ValueKey(items[i].id),
            title: Text(items[i].title),
            trailing: ReorderableDragStartListener(
              index: i,
              child: const Padding(
                padding: EdgeInsets.all(12),
                child: Icon(Icons.drag_handle),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
