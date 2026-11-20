import 'dart:async';

import 'package:flutter/material.dart';

import '../domain/event.dart';
import 'format.dart';
import 'theme.dart';
import 'time_picker.dart';
import 'background.dart';
import '../domain/draft.dart';
import '../data/event_store.dart';

class EventEditor extends StatefulWidget {
  const EventEditor({
    super.key,
    required this.store,
    this.event,
    this.initialDate,
    this.focusNotes = false,
    this.events = const [],
  });
  final Event? event;
  final EventStore store;
  final DateTime? initialDate;
  final bool focusNotes;
  final List<Event> events;
  @override
  State<EventEditor> createState() => _EventEditorState();
}

class _EventEditorState extends State<EventEditor> with WidgetsBindingObserver {
  final _form = GlobalKey<FormState>();
  final _titleFocus = FocusNode();
  final _notesFocus = FocusNode();
  Animation<double>? _entryAnimation;
  bool _focusPrepared = false;
  late final TextEditingController _title;
  late final TextEditingController _location;
  late final TextEditingController _notes;
  DateTime? _date;
  DateTime? _start;
  DateTime? _end;
  bool _showTimes = false;
  bool _cancelled = false;
  bool _loadingDraft = true;
  bool _draftLoadFailed = false;
  bool _restored = false;
  bool _applying = false;
  bool _dirty = false;
  bool _draftError = false;
  bool _saving = false;
  bool _finished = false;
  bool _canPop = false;
  bool _leaving = false;
  bool _routeReady = false;
  Timer? _draftTimer;
  Future<void> _draftWrites = Future.value();
  late final EventDraft _baseline;
  late String _lastObserved;
  late final String _eventId;

  EventDraft _snapshot() => EventDraft(
    eventId: widget.event?.id,
    title: _title.text,
    date: _date,
    start: _start,
    end: _end,
    location: _location.text,
    notes: _notes.text,
    cancelled: _cancelled,
    sortOrder: widget.event?.sortOrder ?? 0,
  );

  Future<void> _restoreDraft() async {
    setState(() {
      _loadingDraft = true;
      _draftLoadFailed = false;
    });
    try {
      final draft = await widget.store.loadDraft(_baseline.key);
      if (!mounted || _finished) return;
      _applying = true;
      if (draft != null) {
        _title.text = draft.title;
        _location.text = draft.location;
        _notes.text = draft.notes;
        _date = draft.date;
        _start = draft.start;
        _cancelled = draft.cancelled;
        _end = draft.end;
        _showTimes = draft.start != null;
      }
      _lastObserved = _snapshot().signature;
      _applying = false;
      setState(() {
        _loadingDraft = false;
        _restored = draft != null;
        _draftError = false;
      });
      if (_routeReady) _focusAfterEntry(AnimationStatus.completed);
    } catch (_) {
      if (mounted) {
        setState(() {
          _loadingDraft = false;
          _draftLoadFailed = true;
        });
      }
    }
  }

  void _changed() {
    if (_applying || _loadingDraft || _saving || _finished) return;
    final signature = _snapshot().signature;
    if (signature == _lastObserved) return;
    _lastObserved = signature;
    _dirty = true;
    _draftTimer?.cancel();
    _draftTimer = Timer(
      const Duration(milliseconds: 300),
      () => unawaited(_flushDraft()),
    );
  }

  Future<void> _flushDraft() {
    _draftTimer?.cancel();
    if (!_dirty || _finished) return _draftWrites;
    final draft = _snapshot();
    _dirty = false;
    _draftWrites = _draftWrites.then((_) async {
      try {
        if (draft.signature == _baseline.signature) {
          await widget.store.removeDraft(draft.key);
        } else {
          await widget.store.saveDraft(draft);
        }
        if (mounted && _draftError) setState(() => _draftError = false);
      } catch (_) {
        _dirty = true;
        if (mounted) setState(() => _draftError = true);
      }
    });
    return _draftWrites;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) unawaited(_flushDraft());
  }

  Future<void> _leave() async {
    if (_saving || _leaving) return;
    setState(() {
      _leaving = true;
      _saving = true;
    });
    await _flushDraft();
    if (!mounted) return;
    if (_draftError) {
      final leave = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('草稿尚未保存'),
          content: const Text('本次内容暂时无法写入本机。仍然返回可能丢失最近修改。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('继续编辑'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('仍然返回'),
            ),
          ],
        ),
      );
      if (leave != true || !mounted) {
        if (mounted) {
          setState(() {
            _leaving = false;
            _saving = false;
          });
        }
        return;
      }
    }
    _exit();
  }

  void _exit([Event? result]) {
    _finished = true;
    setState(() => _canPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.pop(context, result);
    });
  }

  Future<void> _discardDraft() async {
    if (_saving || _loadingDraft) return;
    _draftTimer?.cancel();
    setState(() => _saving = true);
    await _draftWrites;
    try {
      await widget.store.removeDraft(_baseline.key);
      if (!mounted) return;
      _applying = true;
      _title.text = _baseline.title;
      _location.text = _baseline.location;
      _notes.text = _baseline.notes;
      _date = _baseline.date;
      _start = _baseline.start;
      _cancelled = _baseline.cancelled;
      _end = _baseline.end;
      _lastObserved = _baseline.signature;
      _dirty = false;
      _applying = false;
      setState(() {
        _saving = false;
        _restored = false;
        _draftError = false;
        _draftLoadFailed = false;
        _showTimes = _baseline.start != null;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('草稿暂时无法清除，请重试')));
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_focusPrepared || (!widget.focusNotes && widget.event != null)) return;
    _focusPrepared = true;
    _entryAnimation = ModalRoute.of(context)?.animation;
    if (_entryAnimation == null ||
        _entryAnimation!.status == AnimationStatus.completed) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _focusAfterEntry(AnimationStatus.completed),
      );
    } else {
      _entryAnimation!.addStatusListener(_focusAfterEntry);
    }
  }

  void _focusAfterEntry(AnimationStatus status) {
    if (status != AnimationStatus.completed ||
        !mounted ||
        _finished ||
        _saving) {
      return;
    }
    _routeReady = true;
    if (_loadingDraft || _draftLoadFailed) return;
    _entryAnimation?.removeStatusListener(_focusAfterEntry);
    (widget.focusNotes ? _notesFocus : _titleFocus).requestFocus();
  }

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: widget.event?.title);
    _location = TextEditingController(text: widget.event?.location);
    _notes = TextEditingController(text: widget.event?.notes);
    _date = widget.event == null
        ? dayOf(widget.initialDate ?? DateTime.now())
        : widget.event!.date;
    _start = widget.event?.start;
    _cancelled = widget.event?.cancelled ?? false;
    _end = widget.event?.end;
    _eventId =
        widget.event?.id ?? DateTime.now().microsecondsSinceEpoch.toString();
    WidgetsBinding.instance.addObserver(this);
    _baseline = _snapshot();
    _lastObserved = _baseline.signature;
    _title.addListener(_changed);
    _location.addListener(_changed);
    _notes.addListener(_changed);
    _restoreDraft();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _draftTimer?.cancel();
    if (!_finished && _dirty) unawaited(_flushDraft());
    _entryAnimation?.removeStatusListener(_focusAfterEntry);
    _titleFocus.dispose();
    _notesFocus.dispose();
    _title.dispose();
    _location.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    if (_saving) return;
    final date = await showDatePicker(
      context: context,
      initialDate: _date ?? DateTime.now(),
      firstDate: DateTime(1900),
      lastDate: DateTime(2100, 12, 31),
    );
    if (date == null || !mounted) return;
    setState(() {
      // Move the whole local-time interval without silently erasing times.
      if (_start != null) {
        final oldDate = dayOf(_date!);
        final start = _start!;
        final end = _end;
        _start = DateTime(
          date.year,
          date.month,
          date.day,
          start.hour,
          start.minute,
        );
        if (end != null) {
          final offset = DateTime.utc(end.year, end.month, end.day)
              .difference(
                DateTime.utc(oldDate.year, oldDate.month, oldDate.day),
              )
              .inDays;
          _end = DateTime(
            date.year,
            date.month,
            date.day + offset,
            end.hour,
            end.minute,
          );
        }
      }
      _date = date;
    });
    _changed();
  }

  Future<void> _pickTime(bool ending) async {
    if (_saving || _date == null || (ending && _start == null)) return;
    final base = ending
        ? (_end ?? _start!.add(const Duration(hours: 1)))
        : (_start ??
              DateTime(
                _date!.year,
                _date!.month,
                _date!.day,
                DateTime.now().hour,
              ));
    final value = await showTimeWheelPicker(
      context,
      initial: base,
      title: ending ? '结束时间' : '开始时间',
      allowDateChange: ending,
      firstDate: _date,
    );
    if (value == null || !mounted) return;
    if (ending && !value.isAfter(_start!)) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('结束时间需要晚于开始时间')));
      return;
    }
    setState(() {
      if (ending) {
        _end = value;
      } else {
        _start = value;
        if (_end != null && !_end!.isAfter(value)) _end = null;
      }
    });
    _changed();
  }

  Future<void> _save() async {
    if (_saving ||
        _loadingDraft ||
        _draftLoadFailed ||
        !_form.currentState!.validate()) {
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _saving = true);
    await _flushDraft();
    try {
      final event = _snapshot().toEvent(_eventId);
      await widget.store.saveEvent(event, draftKey: _baseline.key);
      if (mounted) _exit(event);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      _dirty = true;
      unawaited(_flushDraft());
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('保存失败，内容仍保留在编辑页，请重试')));
    }
  }

  @override
  Widget build(BuildContext context) => MonetBackdrop(
    scene: MonetScene.willow,
    child: PopScope<Event>(
      canPop: _canPop,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) unawaited(_leave());
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text(widget.event == null ? '新增事件' : '编辑事件'),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 20, top: 4, bottom: 4),
              child: FilledButton(
                onPressed: _saving || _loadingDraft || _draftLoadFailed
                    ? null
                    : _save,
                child: Text(_saving ? '保存中…' : '保存'),
              ),
            ),
            PopupMenuButton<String>(
              tooltip: '草稿操作',
              onSelected: (_) => _discardDraft(),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'discard', child: Text('放弃草稿')),
              ],
            ),
          ],
        ),
        body: _loadingDraft
            ? const Center(child: CircularProgressIndicator())
            : _draftLoadFailed
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('草稿读取失败，原数据未被更改'),
                    TextButton(
                      onPressed: _restoreDraft,
                      child: const Text('重试'),
                    ),
                  ],
                ),
              )
            : Form(
                key: _form,
                child: ListView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                  children: [
                    if (_restored || _draftError)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Text(
                          _draftError ? '草稿暂未保存，返回前会再次尝试' : '已恢复未提交的草稿',
                          style: const TextStyle(color: accent, fontSize: 12),
                        ),
                      ),
                    ColorPanel(
                      color: sage,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '事件名称',
                            style: TextStyle(color: muted, fontSize: 12),
                          ),
                          TextFormField(
                            key: const ValueKey('event-title'),
                            enabled: !_saving,
                            controller: _title,
                            focusNode: _titleFocus,
                            maxLines: 3,
                            minLines: 1,
                            style: const TextStyle(
                              fontSize: 26,
                              height: 1.5,
                              fontWeight: FontWeight.w500,
                            ),
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              hintText: '想记下什么？',
                              contentPadding: EdgeInsets.only(
                                top: 12,
                                bottom: 4,
                              ),
                            ),
                            validator: (value) =>
                                value == null || value.trim().isEmpty
                                ? '请输入事件名称'
                                : null,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    ColorPanel(
                      color: water,
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: _setting(
                                  Icons.calendar_month_outlined,
                                  '日期',
                                  _date == null ? '尚未安排' : dateLabel(_date!),
                                  _pickDate,
                                ),
                              ),
                              if (_date != null)
                                IconButton(
                                  tooltip: '清除日期',
                                  icon: const Icon(
                                    Icons.close,
                                    size: 17,
                                    color: muted,
                                  ),
                                  onPressed: () => setState(() {
                                    if (_saving) return;
                                    _date = null;
                                    _start = null;
                                    _end = null;
                                    _showTimes = false;
                                    _changed();
                                  }),
                                ),
                            ],
                          ),
                          _setting(
                            Icons.schedule_outlined,
                            '时间',
                            _start == null ? '未定时间' : timeLabel(_start!),
                            _date == null
                                ? null
                                : () =>
                                      setState(() => _showTimes = !_showTimes),
                            expand: true,
                          ),
                          if (_showTimes)
                            Padding(
                              padding: const EdgeInsets.only(left: 34),
                              child: Column(
                                children: [
                                  _timeRow(
                                    '开始',
                                    _start == null
                                        ? '选择时间'
                                        : timeLabel(_start!),
                                    () => _pickTime(false),
                                    _start == null
                                        ? null
                                        : () => setState(() {
                                            if (_saving) return;
                                            _start = null;
                                            _end = null;
                                            _changed();
                                          }),
                                  ),
                                  _timeRow(
                                    '结束',
                                    _end == null
                                        ? '未定时间'
                                        : '${dateLabel(_end!)} ${timeLabel(_end!)}',
                                    _start == null
                                        ? null
                                        : () => _pickTime(true),
                                    _end == null
                                        ? null
                                        : () => setState(() {
                                            if (!_saving) {
                                              _end = null;
                                              _changed();
                                            }
                                          }),
                                  ),
                                ],
                              ),
                            ),
                          if (!_cancelled && _start != null)
                            for (final other
                                in widget.events
                                    .where(
                                      (event) =>
                                          event.id != _eventId &&
                                          event.overlaps(_start!, _end),
                                    )
                                    .take(1))
                              Text(
                                '与「${other.title}」时间重叠，仍可保存',
                                style: const TextStyle(color: accent),
                              ),
                          if (widget.event != null)
                            Material(
                              type: MaterialType.transparency,
                              child: SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                title: const Text('取消此安排'),
                                value: _cancelled,
                                onChanged: _saving
                                    ? null
                                    : (value) => setState(() {
                                        _cancelled = value;
                                        _changed();
                                      }),
                              ),
                            ),
                          if (_date == null)
                            const Padding(
                              padding: EdgeInsets.only(left: 34, bottom: 12),
                              child: Text(
                                '先选择日期，即可设置时间',
                                style: TextStyle(color: muted, fontSize: 12),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    ColorPanel(
                      color: reed,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '地点  选填',
                            style: TextStyle(color: muted, fontSize: 12),
                          ),
                          TextFormField(
                            key: const ValueKey('event-location'),
                            enabled: !_saving,
                            controller: _location,
                            decoration: const InputDecoration(hintText: '添加地点'),
                            style: const TextStyle(fontSize: 16),
                            maxLines: null,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    ColorPanel(
                      color: mist,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '备注  选填',
                            style: TextStyle(color: muted, fontSize: 12),
                          ),
                          TextFormField(
                            key: const ValueKey('event-notes'),
                            enabled: !_saving,
                            controller: _notes,
                            focusNode: _notesFocus,
                            decoration: const InputDecoration(
                              hintText: '细节、链接，或想留给自己的话……',
                              hintMaxLines: 3,
                              hintFadeDuration: Duration.zero,
                            ),
                            style: const TextStyle(fontSize: 16, height: 1.7),
                            minLines: 5,
                            maxLines: null,
                            keyboardType: TextInputType.multiline,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
      ),
    ),
  );

  Widget _setting(
    IconData icon,
    String label,
    String value,
    VoidCallback? onTap, {
    bool expand = false,
  }) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(8),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Row(
        children: [
          Icon(icon, size: 20, color: onTap == null ? muted : ink),
          const SizedBox(width: 14),
          Text(label),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(color: onTap == null ? muted : ink),
            ),
          ),
          if (expand)
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Icon(
                _showTimes ? Icons.expand_less : Icons.expand_more,
                size: 18,
              ),
            ),
        ],
      ),
    ),
  );
  Widget _timeRow(
    String label,
    String value,
    VoidCallback? onTap,
    VoidCallback? clear,
  ) => Row(
    children: [
      Expanded(
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Row(
              children: [
                Text(label, style: const TextStyle(color: muted)),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    value,
                    textAlign: TextAlign.end,
                    style: TextStyle(color: onTap == null ? muted : ink),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      if (clear != null)
        IconButton(
          onPressed: clear,
          tooltip: '清除$label时间',
          icon: const Icon(Icons.close, size: 17),
        ),
    ],
  );
}
