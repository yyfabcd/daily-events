import 'package:daily_events/data/backup.dart';
import 'package:daily_events/ui/backup_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _Store implements BackupStore {
  int imports = 0;
  @override
  Future<String> exportBackup() async => EventBackup.encode([], []);
  @override
  Future<(int, int)> restoreBackup(EventBackup backup) async {
    imports++;
    return (0, 0);
  }
}

void main() {
  testWidgets('文件选择、预览确认、取消和错误反馈', (tester) async {
    final store = _Store();
    String? file;
    const channel = MethodChannel('daily_events/backup');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'save') {
        file = call.arguments as String;
        return true;
      }
      return file;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(MaterialApp(home: BackupPage(store: store)));
    Future<void> tap(String label) async {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    await tap('导入备份');
    expect(store.imports, 0);
    await tap('导出备份');
    expect(find.text('备份已导出'), findsOneWidget);
    await tap('导入备份');
    expect(find.textContaining('0 个事件、0 份草稿'), findsOneWidget);
    await tap('取消');
    expect(store.imports, 0);
    await tap('导入备份');
    await tap('确认导入');
    expect(store.imports, 1);
    file = 'corrupt';
    await tap('导入备份');
    expect(find.textContaining('导入失败'), findsOneWidget);
    expect(store.imports, 1);
  });
}
