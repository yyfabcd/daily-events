import 'package:daily_events/data/event_store.dart';
import 'package:daily_events/domain/event.dart';
import 'package:daily_events/domain/draft.dart';

import 'dart:async';

import 'package:daily_events/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class FailingSaveStore extends MemoryEventStore {
  bool fail = true;
  @override
  Future<void> saveEvent(Event event, {required String draftKey}) async {
    if (fail) throw StateError('injected write failure');
    await super.saveEvent(event, draftKey: draftKey);
  }
}

class SlowDraftStore extends MemoryEventStore {
  final gate = Completer<void>();
  bool first = true;
  @override
  Future<void> saveDraft(EventDraft draft) async {
    if (first) {
      first = false;
      await gate.future;
    }
    await super.saveDraft(draft);
  }
}

void main() {
  testWidgets('排队草稿写入不会在正式保存后重新出现', (tester) async {
    final store = SlowDraftStore();
    await tester.pumpWidget(DailyApp(store: store));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('新增事件'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('event-title')), '第一版');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.enterText(find.byKey(const ValueKey('event-title')), '最新内容');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.tap(find.text('保存'));
    await tester.pump();
    expect(find.text('保存中…'), findsOneWidget);
    store.gate.complete();
    await tester.pumpAndSettle();
    expect((await store.loadEvents()).single.title, '最新内容');
    expect(await store.loadDraft('new'), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('应用进入后台时立即保存最近输入，不提交正式事件', (tester) async {
    final store = MemoryEventStore();
    await tester.pumpWidget(DailyApp(store: store));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('新增事件'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('event-title')), '后台草稿');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect((await store.loadDraft('new'))!.title, '后台草稿');
    expect(await store.loadEvents(), isEmpty);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('放弃草稿只清除未提交内容并恢复原始表单', (tester) async {
    final store = MemoryEventStore();
    await store.saveDraft(const EventDraft(title: '要放弃的草稿'));
    await tester.pumpWidget(DailyApp(store: store));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('新增事件'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('草稿操作'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('放弃草稿'));
    await tester.pumpAndSettle();
    expect(await store.loadDraft('new'), isNull);
    expect(
      tester
          .widget<TextFormField>(find.byKey(const ValueKey('event-title')))
          .controller!
          .text,
      '',
    );
    expect(await store.loadEvents(), isEmpty);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('返回只存草稿，再次新增恢复，保存才正式提交', (tester) async {
    final store = MemoryEventStore();
    await tester.pumpWidget(DailyApp(store: store));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('新增事件'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('event-title')), '独立草稿');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(await store.loadEvents(), isEmpty);
    expect((await store.loadDraft('new'))!.title, '独立草稿');
    await tester.tap(find.byTooltip('新增事件'));
    await tester.pumpAndSettle();
    expect(find.text('已恢复未提交的草稿'), findsOneWidget);
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect((await store.loadEvents()).single.title, '独立草稿');
    expect(await store.loadDraft('new'), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('写入失败保留页面和草稿，不显示保存成功，可重试', (tester) async {
    final store = FailingSaveStore();
    await tester.pumpWidget(DailyApp(store: store));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('新增事件'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('event-title')), '不能丢失');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.text('保存失败，内容仍保留在编辑页，请重试'), findsOneWidget);
    expect(await store.loadEvents(), isEmpty);
    expect((await store.loadDraft('new'))!.title, '不能丢失');
    store.fail = false;
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect((await store.loadEvents()).single.title, '不能丢失');
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('数据库打开失败不回退为空白仓库，可重试读取', (tester) async {
    var fail = true;
    final store = MemoryEventStore([
      Event(id: 'kept', title: '已有记录', date: DateTime.now()),
    ]);
    await tester.pumpWidget(
      DailyApp(
        openStore: () async {
          if (fail) throw StateError('open failed');
          return store;
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('本地数据暂时无法打开'), findsOneWidget);
    expect(find.byTooltip('新增事件'), findsNothing);
    fail = false;
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.text('已有记录'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
