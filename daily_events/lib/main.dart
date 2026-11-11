import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'ui/theme.dart';
import 'ui/timeline.dart';
import 'ui/background.dart';
import 'data/event_store.dart';
import 'data/sqlite_event_store.dart';

import 'dart:async';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const DailyApp());
}

class DailyApp extends StatefulWidget {
  const DailyApp({super.key, this.store, this.openStore});
  final EventStore? store;
  final Future<EventStore> Function()? openStore;
  @override
  State<DailyApp> createState() => _DailyAppState();
}

class _DailyAppState extends State<DailyApp> {
  late Future<EventStore> _opening;
  Future<EventStore> _open() => widget.store != null
      ? Future.value(widget.store!)
      : (widget.openStore ?? SqliteEventStore.openDefault)();
  @override
  void initState() {
    super.initState();
    _opening = _open();
  }

  @override
  void dispose() {
    if (widget.store == null) {
      unawaited(
        _opening.then<void>(
          (store) => store.close(),
          onError: (Object error, StackTrace stack) {},
        ),
      );
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: '日常',
    debugShowCheckedModeBanner: false,
    locale: const Locale('zh', 'CN'),
    supportedLocales: const [Locale('zh', 'CN')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: dailyTheme(),
    home: FutureBuilder<EventStore>(
      future: _opening,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.done &&
            snapshot.hasData) {
          return TimelinePage(store: snapshot.data!);
        }
        return MonetBackdrop(
          scene: MonetScene.pond,
          child: Scaffold(
            backgroundColor: Colors.transparent,
            body: SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!snapshot.hasError)
                        const CircularProgressIndicator()
                      else
                        const Icon(
                          Icons.storage_outlined,
                          color: accent,
                          size: 32,
                        ),
                      const SizedBox(height: 20),
                      Text(snapshot.hasError ? '本地数据暂时无法打开' : '正在读取你的记录'),
                      if (snapshot.hasError) ...[
                        const SizedBox(height: 8),
                        const Text(
                          '已有记录不会被清空，请重试。',
                          style: TextStyle(color: muted),
                        ),
                        TextButton(
                          onPressed: () => setState(() {
                            _opening = _open();
                          }),
                          child: const Text('重试'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}
