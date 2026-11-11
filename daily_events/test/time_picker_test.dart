import 'package:daily_events/ui/theme.dart';
import 'package:daily_events/ui/time_picker.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('滚动选择精确小时分钟，跨天日期确认后返回，取消不提交', (tester) async {
    DateTime? selected;
    await tester.pumpWidget(
      MaterialApp(
        theme: dailyTheme(),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                selected = await showTimeWheelPicker(
                  context,
                  title: '结束时间',
                  initial: DateTime(2026, 11, 11, 23, 59),
                  allowDateChange: true,
                  firstDate: DateTime(2026, 11, 11),
                );
              },
              child: const Text('选时间'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('选时间'));
    await tester.pumpAndSettle();
    final hours = tester
        .widget<CupertinoPicker>(find.byKey(const ValueKey('time-小时')))
        .scrollController!;
    final minutes = tester
        .widget<CupertinoPicker>(find.byKey(const ValueKey('time-分钟')))
        .scrollController!;
    expect(hours.selectedItem, 23);
    expect(minutes.selectedItem, 59);
    hours.jumpToItem(0);
    minutes.jumpToItem(5);
    await tester.pumpAndSettle();
    await tester.tap(find.text('结束日期  2026/11/11'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('12'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    expect(selected, DateTime(2026, 11, 12, 0, 5));
    await tester.tap(find.text('选时间'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(selected, isNull);
  });
  testWidgets('小屏大字体下时间选择器可用', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: dailyTheme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: Scaffold(
          body: TimeWheelPicker(initial: DateTime(2026, 11, 11), title: '开始时间'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('time-小时')), findsOneWidget);
  });
}
