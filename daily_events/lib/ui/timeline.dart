import 'dart:async';

import 'package:flutter/material.dart';

import '../domain/event.dart';
import '../domain/summary.dart';
import 'detail.dart';
import 'editor.dart';
import 'format.dart';
import 'theme.dart';
import 'background.dart';
import '../data/event_store.dart';
import '../data/backup.dart';
import 'backup_page.dart';

class TimelinePage extends StatefulWidget {
  const TimelinePage({super.key, required this.store});
  final EventStore store;
  @override
  State<TimelinePage> createState() => _TimelinePageState();
}

class _TimelinePageState extends State<TimelinePage> {
  final List<Event> _events = [];
  bool _loading = true;
  bool _loadError = false;
  final _nowKey = GlobalKey();
  final _dayKeys = <DateTime, GlobalKey>{};
  final _eventKeys = <String, GlobalKey>{};
  late final Timer _clock;
  bool _undated = false;
  DateTime? _extraDay;
  static const _daysPerPage = 15;
  String? _highlight;

  @override
  void initState() {
    super.initState();
    _load();
    _clock = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted && (ModalRoute.of(context)?.isCurrent ?? true)) {
        setState(() {});
      }
    });
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = false;
    });
    try {
      final events = await widget.store.loadEvents();
      if (!mounted) return;
      setState(() {
        _events
          ..clear()
          ..addAll(events);
        _loading = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollTo(_nowKey));
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadError = true;
        });
      }
    }
  }

  @override
  void dispose() {
    _clock.cancel();
    super.dispose();
  }

  void _scrollTo(GlobalKey key) {
    final target = key.currentContext;
    if (target != null) {
      Scrollable.ensureVisible(
        target,
        alignment: .35,
        duration: const Duration(milliseconds: 300),
      );
    }
  }

  Future<void> _edit({Event? event, DateTime? date}) async {
    final result = await Navigator.of(context).push<Event>(
      DailyPageRoute(
        builder: (_) => EventEditor(
          store: widget.store,
          event: event,
          initialDate: date,
          events: _events,
        ),
      ),
    );
    if (!mounted || result == null) return;
    _store(result);
  }

  void _store(Event result, {bool locate = true}) {
    setState(() {
      final index = _events.indexWhere((item) => item.id == result.id);
      if (index < 0) {
        _events.add(result);
      } else {
        _events[index] = result;
      }
      _undated = result.date == null;
      if (result.date != null) _extraDay = dayOf(result.date!);
      _highlight = result.id;
    });
    if (locate) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final key = _eventKeys[result.id];
        if (key != null) _scrollTo(key);
      });
    }
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('已保存到本机')));
  }

  Future<void> _open(Event event, {bool notes = false}) async {
    final deletion = await Navigator.of(context).push<EventDeletion>(
      DailyPageRoute(
        builder: (_) => EventDetail(
          events: _events,
          event: event,
          store: widget.store,
          focusNotes: notes,
          onChanged: (result) => _store(result, locate: false),
        ),
      ),
    );
    if (!mounted || deletion == null) return;
    _removed(deletion);
  }

  void _removed(EventDeletion deletion) {
    setState(() {
      _events.removeWhere((event) => event.id == deletion.event.id);
      if (_highlight == deletion.event.id) _highlight = null;
    });
    _offerUndo(deletion);
  }

  void _offerUndo(EventDeletion deletion, {bool retry = false}) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: Text(retry ? '撤销失败，可重试' : '已删除：${deletion.event.title}'),
        duration: const Duration(seconds: 6),
        // This SDK keeps action snackbars persistent unless explicitly disabled.
        persist: false,
        action: SnackBarAction(
          label: retry ? '重试' : '撤销',
          onPressed: () => _undoDelete(deletion),
        ),
      ),
    );
  }

  Future<void> _undoDelete(EventDeletion deletion) async {
    try {
      final restored = await widget.store.undoDelete(deletion);
      if (!mounted) return;
      if (!restored) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('无法撤销：记录已发生变化')));
        return;
      }
      setState(() {
        _events.removeWhere((event) => event.id == deletion.event.id);
        _events.add(deletion.event);
        _highlight = deletion.event.id;
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('已撤销删除')));
    } catch (_) {
      if (mounted) _offerUndo(deletion, retry: true);
    }
  }

  void _goNow() {
    setState(() {
      _undated = false;
      _extraDay = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollTo(_nowKey));
  }

  Future<void> _jump() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _extraDay ?? DateTime.now(),
      firstDate: DateTime(1900),
      lastDate: DateTime(2100, 12, 31),
    );
    if (date == null || !mounted) return;
    _showDay(date);
  }

  void _showDay(DateTime date) {
    final target = dayOf(date);
    setState(() {
      _extraDay = target;
      _undated = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final key = _dayKeys[target];
      if (key != null) _scrollTo(key);
    });
  }

  Future<void> _search() async {
    final event = await showSearch<Event?>(
      context: context,
      delegate: _EventSearch(_events),
    );
    if (event != null && mounted) await _open(event);
  }

  void _summary() {
    final today = dayOf(DateTime.now());
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('未来三天', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              const Text(
                '仅汇总已记录的安排，空白时段不代表实际空闲。',
                style: TextStyle(color: muted, fontSize: 12),
              ),
              const SizedBox(height: 20),
              for (var i = 0; i < 3; i++)
                _summaryDay(
                  DateTime(today.year, today.month, today.day + i),
                  today,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _summaryDay(DateTime day, DateTime now) {
    final summary = summarizeDay(_events, day);
    final minutes = summary.occupied.inMinutes;
    final duration = minutes >= 60
        ? '${minutes ~/ 60} 小时${minutes % 60 == 0 ? '' : ' ${minutes % 60} 分钟'}'
        : '$minutes 分钟';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${relativeDay(day, now)}  ${dayLabel(day)}'),
          const SizedBox(height: 6),
          Text(
            minutes == 0 ? '暂无明确时长的定时安排' : '已记录占用 $duration',
            style: const TextStyle(color: accent),
          ),
          if (summary.untimed > 0)
            Text(
              '${summary.untimed} 项未定时间',
              style: const TextStyle(color: muted, fontSize: 12),
            ),
          if (summary.openEnded > 0)
            Text(
              '${summary.openEnded} 项结束时间未定',
              style: const TextStyle(color: muted, fontSize: 12),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = dayOf(now);
    final undated = _events.where((event) => event.date == null).toList();
    final dates = <DateTime>{
      today,
      DateTime(today.year, today.month, today.day + 1),
      ?_extraDay,
      for (final event in _events)
        if (event.date != null) dayOf(event.date!),
      for (final event in _events)
        if (event.end != null && dayOf(event.end!) != dayOf(event.date!))
          dayOf(event.end!),
    }.toList()..sort();
    final anchor = dates.indexOf(_extraDay ?? today);
    final lastStart = dates.length > _daysPerPage
        ? dates.length - _daysPerPage
        : 0;
    final first = (anchor - _daysPerPage ~/ 2).clamp(0, lastStart);
    final end = (first + _daysPerPage).clamp(first, dates.length);
    return MonetBackdrop(
      scene: MonetScene.pond,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: ColorPanel(
                  color: sage,
                  padding: const EdgeInsets.fromLTRB(20, 18, 8, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        dayLabel(today),
                        style: const TextStyle(color: muted, fontSize: 12),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '日常',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                          ),
                          IconButton(
                            tooltip: '搜索事件',
                            onPressed: _search,
                            icon: const Icon(Icons.search, size: 23),
                          ),
                          PopupMenuButton<String>(
                            tooltip: '更多',
                            icon: const Icon(Icons.more_horiz),
                            onSelected: (value) async {
                              if (value == 'date') {
                                _jump();
                              } else if (value == 'backup') {
                                await Navigator.of(context).push<void>(
                                  DailyPageRoute(
                                    builder: (_) => BackupPage(
                                      store: widget.store as BackupStore,
                                    ),
                                  ),
                                );
                                if (mounted) await _load();
                              } else {
                                showDialog<void>(
                                  context: context,
                                  builder: (context) => AlertDialog(
                                    title: const Text('开发预览'),
                                    content: const Text(
                                      '事件与草稿保存在本机。换机或清除数据前，可在「更多 → 备份与恢复」导出文件。',
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () => Navigator.pop(context),
                                        child: const Text('知道了'),
                                      ),
                                    ],
                                  ),
                                );
                              }
                            },
                            itemBuilder: (_) => [
                              const PopupMenuItem(
                                value: 'date',
                                child: Text('跳转日期'),
                              ),
                              if (widget.store is BackupStore)
                                const PopupMenuItem(
                                  value: 'backup',
                                  child: Text('备份与恢复'),
                                ),
                              const PopupMenuItem(
                                value: 'about',
                                child: Text('开发说明'),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _pill(
                            '未来几天',
                            _summary,
                            icon: Icons.expand_more,
                            color: water,
                          ),
                          _pill(
                            '尚未安排  ${undated.length}',
                            () => setState(() => _undated = !_undated),
                            selected: _undated,
                            color: mist,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_loading)
                          const Padding(
                            padding: EdgeInsets.all(32),
                            child: Center(child: CircularProgressIndicator()),
                          )
                        else if (_loadError)
                          ColorPanel(
                            color: mist,
                            child: Column(
                              children: [
                                const Text('记录读取失败，已有数据未被清空'),
                                TextButton(
                                  onPressed: _load,
                                  child: const Text('重试读取'),
                                ),
                              ],
                            ),
                          )
                        else if (_undated) ...[
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 16),
                            child: Text('尚未安排'),
                          ),
                          if (undated.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 32),
                              child: Text(
                                '还没有未安排日期的事项',
                                style: TextStyle(color: muted),
                              ),
                            ),
                          for (final event in undated)
                            _card(event, now, showTimeColumn: false),
                        ] else ...[
                          if (first > 0)
                            TextButton(
                              onPressed: () => _showDay(dates[first - 1]),
                              child: const Text('查看更早的安排'),
                            ),
                          for (var i = first; i < end; i++) _day(dates[i], now),
                          if (end < dates.length)
                            TextButton(
                              onPressed: () => _showDay(dates[end]),
                              child: const Text('查看后续安排'),
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 4, 24, 12),
                child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton.icon(
                            onPressed: _goNow,
                            style: TextButton.styleFrom(
                              foregroundColor: muted,
                              backgroundColor: wash,
                              minimumSize: const Size(48, 52),
                            ),
                            icon: const Icon(
                              Icons.my_location_outlined,
                              size: 20,
                            ),
                            label: const Text(
                              '回到现在',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                          const SizedBox(width: 16),
                          FloatingActionButton(
                            tooltip: '新增事件',
                            onPressed: _loading || _loadError
                                ? null
                                : () => _edit(),
                            child: const Icon(Icons.add, size: 26),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pill(
    String title,
    VoidCallback onTap, {
    IconData? icon,
    bool selected = false,
    Color color = wash,
  }) => TextButton(
    onPressed: onTap,
    style: TextButton.styleFrom(
      backgroundColor: selected ? light : color,
      foregroundColor: ink,
      minimumSize: const Size(48, 48),
      padding: const EdgeInsets.symmetric(horizontal: 13),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.normal),
        ),
        if (icon != null) ...[const SizedBox(width: 5), Icon(icon, size: 18)],
      ],
    ),
  );

  Widget _day(DateTime date, DateTime now) {
    final items =
        _events
            .where(
              (event) =>
                  event.date != null &&
                  (dayOf(event.date!) == date ||
                      (event.start != null &&
                          event.end != null &&
                          event.start!.isBefore(date) &&
                          event.end!.isAfter(date))),
            )
            .toList()
          ..sort(Event.compareForDay);
    final group = items.where((e) => dayOf(e.date!) == date).toList();
    final isToday = date == dayOf(now);
    var marker = -1;
    if (isToday) {
      marker = group.any((e) => e.sortOrder < 0)
          ? 0
          : group.indexWhere((e) => e.start?.isAfter(now) ?? false);
      if (marker < 0) marker = group.length;
    }
    final rows = <Widget>[
      for (final e in items.where((e) => dayOf(e.date!) != date))
        _card(e, now, continuation: true),
      for (var i = 0; i < group.length; i++) ...[
        if (marker == i) _now(now),
        _card(group[i], now),
      ],
      if (marker == group.length) _now(now),
    ];
    final hasTimed = items.any(
      (event) => event.start != null && !event.cancelled,
    );
    final heading = relativeDay(date, now);
    final subheading = heading == '今天' || heading == '明天' || heading == '昨天'
        ? dayLabel(date, weekday: !isToday)
        : weekdayLabel(date);
    return Column(
      key: _dayKeys.putIfAbsent(date, GlobalKey.new),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 18),
          child: Wrap(
            spacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: isToday ? water : mist,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  heading,
                  style: const TextStyle(fontSize: 14),
                ),
              ),
              Text(
                subheading,
                style: const TextStyle(color: muted, fontSize: 12),
              ),
            ],
          ),
        ),
        ...rows,
        if (items.isEmpty)
          ColorPanel(
            color: isToday ? water : mist,
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                const Icon(Icons.event_note_outlined, color: muted, size: 24),
                const SizedBox(width: 14),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('暂无定时安排', style: TextStyle(fontSize: 14)),
                      SizedBox(height: 4),
                      Text(
                        '有安排时，随手记在这里。',
                        style: TextStyle(color: muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          )
        else if (!hasTimed)
          const Padding(
            padding: EdgeInsets.only(left: 22, top: 8, bottom: 12),
            child: Text('暂无定时安排', style: TextStyle(color: muted, fontSize: 12)),
          ),
        Align(
          alignment: Alignment.center,
          child: IconButton(
            tooltip: '在此日期新增',
            onPressed: () => _edit(date: date),
            icon: const Icon(Icons.add, size: 18, color: muted),
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _now(DateTime now) => Padding(
    key: _nowKey,
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: light,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(
            '现在 ${timeLabel(now)}',
            style: const TextStyle(
              color: accent,
              fontSize: 11,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
        const SizedBox(width: 10),
        const Expanded(child: Divider(color: Color(0xff9cae9f))),
      ],
    ),
  );

  Widget _timeSlot(
    BuildContext context,
    Event event,
    bool continuation,
    bool ended,
  ) {
    const tabular = [FontFeature.tabularFigures()];
    final minWidth = MediaQuery.textScalerOf(context).scale(44);
    Widget line() => Container(
      width: 1.2,
      height: 9,
      margin: const EdgeInsets.symmetric(vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0xff9cae9f),
        borderRadius: BorderRadius.circular(1),
      ),
    );
    Widget content;
    if (continuation) {
      content = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const Text('继续', style: TextStyle(fontSize: 10, color: accent)),
          if (event.end != null) ...[
            line(),
            Text(
              timeLabel(event.end!),
              maxLines: 1,
              style: const TextStyle(
                fontSize: 10,
                color: muted,
                fontFeatures: tabular,
              ),
            ),
          ],
        ],
      );
    } else if (event.start == null) {
      content = const Text('未定', style: TextStyle(fontSize: 10, color: muted));
    } else {
      final sameDayEnd =
          event.end != null && dayOf(event.start!) == dayOf(event.end!);
      content = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            timeLabel(event.start!),
            maxLines: 1,
            style: TextStyle(
              fontSize: 12,
              height: 1.2,
              fontWeight: FontWeight.w500,
              color: (ended || event.cancelled) ? muted : ink,
              fontFeatures: tabular,
            ),
          ),
          line(),
          Text(
            event.end == null
                ? '起'
                : sameDayEnd
                ? timeLabel(event.end!)
                : '${event.end!.month}/${event.end!.day}',
            maxLines: 1,
            style: const TextStyle(
              fontSize: 10,
              height: 1.2,
              color: muted,
              fontFeatures: tabular,
            ),
          ),
        ],
      );
    }
    return ConstrainedBox(
      constraints: BoxConstraints(minWidth: minWidth),
      child: Center(child: content),
    );
  }

  Widget _card(
    Event event,
    DateTime now, {
    bool continuation = false,
    bool showTimeColumn = true,
  }) {
    final ended = event.statusAt(now) == EventStatus.ended;
    final timed = event.start != null;
    final meta = <String>[
      if (event.cancelled) '已取消',
      if (continuation) '继续中',
      if (showTimeColumn && event.start != null && event.end == null) '结束时间未定',
      if (!showTimeColumn) eventTime(event),
      if (ended && timed) '已结束',
      if (event.location.isNotEmpty) event.location,
    ];
    final card = Material(
      color: !timed
          ? mist
          : ended
          ? wash
          : water,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: _highlight == event.id
            ? const BorderSide(color: accent)
            : BorderSide.none,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _open(event),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 15, 6, 15),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        height: 1.5,
                        color: event.cancelled ? muted : ink,
                      ),
                    ),
                    if (meta.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        meta.join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: muted, fontSize: 12),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                tooltip: '查看备注',
                onPressed: () => _open(event, notes: true),
                icon: const Icon(Icons.note_outlined, color: muted, size: 20),
              ),
            ],
          ),
        ),
      ),
    );
    return Padding(
      key: continuation
          ? null
          : _eventKeys.putIfAbsent(event.id, GlobalKey.new),
      padding: const EdgeInsets.only(bottom: 14),
      child: showTimeColumn
          ? Builder(
              builder: (context) => Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  _timeSlot(context, event, continuation, ended),
                  const SizedBox(width: 8),
                  Expanded(child: card),
                ],
              ),
            )
          : card,
    );
  }
}

class _EventSearch extends SearchDelegate<Event?> {
  _EventSearch(this.events) : super(searchFieldLabel: '搜索标题、地点或备注');
  final List<Event> events;
  @override
  List<Widget> buildActions(BuildContext context) => [
    IconButton(
      tooltip: '清空搜索',
      onPressed: () => query = '',
      icon: const Icon(Icons.close),
    ),
  ];
  @override
  Widget buildLeading(BuildContext context) => IconButton(
    tooltip: '返回',
    onPressed: () => close(context, null),
    icon: const BackButtonIcon(),
  );
  @override
  Widget buildResults(BuildContext context) => _results(context);
  @override
  Widget buildSuggestions(BuildContext context) => _results(context);
  Widget _results(BuildContext context) {
    if (query.trim().isEmpty) {
      return const Center(
        child: Text('搜索过去与未来的记录', style: TextStyle(color: muted)),
      );
    }
    final needle = query.trim().toLowerCase();
    final matches = events
        .where(
          (e) => [
            e.title,
            e.location,
            e.notes,
          ].any((value) => value.toLowerCase().contains(needle)),
        )
        .toList();
    if (matches.isEmpty) {
      return const Center(
        child: Text('没有找到相关事件', style: TextStyle(color: muted)),
      );
    }
    return ListView(
      children: [
        for (final event in matches)
          ListTile(
            title: Text(event.title),
            subtitle: Text(
              event.date == null
                  ? '尚未安排'
                  : '${dayLabel(event.date!)}  ${eventTime(event)}',
            ),
            onTap: () => close(context, event),
          ),
      ],
    );
  }
}
