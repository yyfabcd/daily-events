import 'package:daily_events/data/backup.dart';
import 'package:daily_events/data/sqlite_event_store.dart';
import 'package:daily_events/domain/event.dart';
import 'package:daily_events/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:sqflite/sqflite.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('拖动后保存，重开数据库和恢复备份保持顺序', (tester) async {
    final root = await getDatabasesPath();
    expect(root, contains('dev.local.daily_events.storage_test'));
    final path = '$root/order-${DateTime.now().microsecondsSinceEpoch}.db';
    final restoredPath = '$path-restored';
    var store = await SqliteEventStore.open(path: path);
    final restored = await SqliteEventStore.open(path: restoredPath);
    try {
      final day = dayOf(DateTime.now());
      for (final id in ['A', 'B', 'C']) {
        await store.saveEvent(
          Event(id: id, title: id, date: day),
          draftKey: 'new',
        );
      }
      await store.saveEvent(
        Event(
          id: 'fixed',
          title: '定时',
          date: day,
          start: day.add(const Duration(hours: 12)),
        ),
        draftKey: 'new',
      );
      await tester.pumpWidget(DailyApp(store: store));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byTooltip('调整当天顺序'));
      await tester.tap(find.byTooltip('调整当天顺序'));
      await tester.pumpAndSettle();
      final handle = find.byIcon(Icons.drag_handle).last;
      final gesture = await tester.startGesture(tester.getCenter(handle));
      await tester.pump();
      final destination = tester.getTopLeft(find.byKey(const ValueKey('A'))).dy;
      final origin = tester.getCenter(handle);
      for (var step = 1; step <= 12; step++) {
        await gesture.moveTo(
          Offset(origin.dx, origin.dy + (destination - origin.dy) * step / 12),
        );
        await tester.pump(const Duration(milliseconds: 40));
      }
      await tester.pump(const Duration(milliseconds: 400));
      await gesture.up();
      await tester.pumpAndSettle();
      await tester.tap(find.text('保存顺序'));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await store.close();
      store = await SqliteEventStore.open(path: path);
      final events = await store.loadEvents();
      expect(events.map((e) => e.id), ['C', 'A', 'B', 'fixed']);
      await restored.restoreBackup(
        EventBackup.parse(await store.exportBackup()),
      );
      expect(
        (await restored.loadEvents()).map((e) => e.id),
        events.map((e) => e.id),
      );
    } finally {
      await store.close();
      await restored.close();
      await deleteDatabase(path);
      await deleteDatabase(restoredPath);
    }
  });
}
