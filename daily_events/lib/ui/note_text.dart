import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'theme.dart';

// Leave sentence punctuation and unmatched closing parentheses in the note.
final _url = RegExp(
  r'''(?:https?://|www\.)[^\s<>"'，。；：！？、（）【】《》“”‘’]+''',
  caseSensitive: false,
);
final _trailing = RegExp(r'[.,;:!?]+$');

class NoteText extends StatefulWidget {
  const NoteText(this.text, {super.key});
  final String text;
  @override
  State<NoteText> createState() => _NoteTextState();
}

class _NoteTextState extends State<NoteText> {
  static const channel = MethodChannel('daily_events/links');
  final recognizers = <TapGestureRecognizer>[];
  final spans = <TextSpan>[];

  @override
  void initState() {
    super.initState();
    parse();
  }

  @override
  void didUpdateWidget(NoteText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) parse();
  }

  void clear() {
    for (final recognizer in recognizers) {
      recognizer.dispose();
    }
    recognizers.clear();
    spans.clear();
  }

  void parse() {
    clear();
    final text = widget.text;
    var offset = 0;
    for (final match in _url.allMatches(text)) {
      var label = match[0]!.replaceFirst(_trailing, '');
      while (label.endsWith(')') &&
          ')'.allMatches(label).length > '('.allMatches(label).length) {
        label = label.substring(0, label.length - 1);
      }
      final target = label.toLowerCase().startsWith('www.')
          ? 'https://$label'
          : label;
      final uri = Uri.tryParse(target);
      if (uri == null || uri.host.isEmpty || uri.host == 'www.') continue;
      spans.add(TextSpan(text: text.substring(offset, match.start)));
      final recognizer = TapGestureRecognizer()
        ..onTap = () async {
          try {
            await channel.invokeMethod<void>('open', uri.toString());
          } on PlatformException {
            if (mounted) {
              ScaffoldMessenger.of(context)
                  .showSnackBar(const SnackBar(content: Text('无法打开此网址')));
            }
          }
        };
      recognizers.add(recognizer);
      spans.add(
        TextSpan(
          text: label,
          style: const TextStyle(
            color: accent,
            decoration: TextDecoration.underline,
          ),
          recognizer: recognizer,
        ),
      );
      offset = match.start + label.length;
    }
    spans.add(TextSpan(text: text.substring(offset)));
  }

  @override
  void dispose() {
    clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(fontSize: 14, height: 1.85);
    if (recognizers.isEmpty) return SelectableText(widget.text, style: style);
    return SelectionArea(
      child: Text.rich(TextSpan(children: spans), style: style),
    );
  }
}
