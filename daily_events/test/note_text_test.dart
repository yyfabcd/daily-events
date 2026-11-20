import 'package:daily_events/ui/note_text.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('网址保留原文，忽略外围标点，只打开 Web 地址', (tester) async {
    const channel = MethodChannel('daily_events/links');
    final opened = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      opened.add(call.arguments as String);
      return null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
    const note =
        '链接（www.example.org），参考 (https://example.org/a(b)).\nhttp://example.org/?x=1&y=2！file:///tmp/test';
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: NoteText(note))),
    );
    final text = tester.widget<Text>(
      find.descendant(of: find.byType(NoteText), matching: find.byType(Text)),
    );
    expect(text.textSpan!.toPlainText(), note);
    for (final span
        in (text.textSpan! as TextSpan).children!.cast<TextSpan>()) {
      (span.recognizer as TapGestureRecognizer?)?.onTap?.call();
    }
    await tester.pump();
    expect(opened, [
      'https://www.example.org',
      'https://example.org/a(b)',
      'http://example.org/?x=1&y=2',
    ]);
  });
}
