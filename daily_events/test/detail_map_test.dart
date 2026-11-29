import 'package:daily_events/data/event_store.dart';
import 'package:daily_events/domain/event.dart';
import 'package:daily_events/ui/detail.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const channel = MethodChannel('daily_events/maps');

  testWidgets('空地点或纯空白地点不显示查看地图入口', (tester) async {
    final store = MemoryEventStore();
    await tester.pumpWidget(
      MaterialApp(
        home: EventDetail(
          event: Event(id: 'empty', title: '无地点', location: '   '),
          store: store,
        ),
      ),
    );
    await tester.pump();
    expect(find.text('查看地图'), findsNothing);
  });

  testWidgets('点击查看地图向原生通道发送去空白后的地点文本', (tester) async {
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      calls.add(call);
      return null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );

    const rawLocation = '  北京市海淀区中关村南大街5号 (1号楼#A&B)  ';
    final store = MemoryEventStore();
    await tester.pumpWidget(
      MaterialApp(
        home: EventDetail(
          event: Event(id: 'map1', title: '开会', location: rawLocation),
          store: store,
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('查看地图'));
    await tester.pump();

    expect(calls, hasLength(1));
    expect(calls.single.method, 'open');
    expect(calls.single.arguments, '北京市海淀区中关村南大街5号 (1号楼#A&B)');
  });

  testWidgets('无可用地图时提示并支持复制地点，提示四秒后自动关闭', (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      throw PlatformException(code: 'no_map', message: '未找到可用的地图应用');
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );

    String? copiedText;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copiedText = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    final store = MemoryEventStore();
    await tester.pumpWidget(
      MaterialApp(
        home: EventDetail(
          event: Event(id: 'map2', title: '授课', location: '主教学楼 302 室'),
          store: store,
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('查看地图'));
    await tester.pumpAndSettle();
    expect(find.text('未找到可用的地图应用'), findsOneWidget);
    expect(find.text('复制地点'), findsOneWidget);

    await tester.tap(find.text('复制地点'));
    await tester.pump();
    expect(copiedText, '主教学楼 302 室');

    await tester.tap(find.text('查看地图'));
    await tester.pumpAndSettle();
    expect(find.text('未找到可用的地图应用'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('未找到可用的地图应用'), findsNothing);
  });
}
