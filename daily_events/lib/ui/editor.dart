import 'package:flutter/material.dart';

import '../domain/event.dart';
import 'format.dart';
import 'theme.dart';
import 'time_picker.dart';
import 'background.dart';

class EventEditor extends StatefulWidget {
  const EventEditor({
    super.key,
    this.event,
    this.initialDate,
    this.focusNotes = false,
  });
  final Event? event;
  final DateTime? initialDate;
  final bool focusNotes;
  @override
  State<EventEditor> createState() => _EventEditorState();
}

class _EventEditorState extends State<EventEditor> {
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
    if (status != AnimationStatus.completed || !mounted) return;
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
    _end = widget.event?.end;
  }

  @override
  void dispose() {
    _entryAnimation?.removeStatusListener(_focusAfterEntry);
    _titleFocus.dispose();
    _notesFocus.dispose();
    _title.dispose();
    _location.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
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
  }

  Future<void> _pickTime(bool ending) async {
    if (_date == null || (ending && _start == null)) return;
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
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    Navigator.pop(
      context,
      Event(
        id:
            widget.event?.id ??
            DateTime.now().microsecondsSinceEpoch.toString(),
        title: _title.text.trim(),
        date: _date,
        start: _start,
        end: _end,
        location: _location.text.trim(),
        notes: _notes.text,
        cancelled: widget.event?.cancelled ?? false,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => MonetBackdrop(
    scene: MonetScene.willow,
    child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(widget.event == null ? '新增事件' : '编辑事件'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 20, top: 4, bottom: 4),
            child: FilledButton(onPressed: _save, child: const Text('保存')),
          ),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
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
                      contentPadding: EdgeInsets.only(top: 12, bottom: 4),
                    ),
                    validator: (value) => value == null || value.trim().isEmpty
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
                          icon: const Icon(Icons.close, size: 17, color: muted),
                          onPressed: () => setState(() {
                            _date = null;
                            _start = null;
                            _end = null;
                            _showTimes = false;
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
                        : () => setState(() => _showTimes = !_showTimes),
                    expand: true,
                  ),
                  if (_showTimes)
                    Padding(
                      padding: const EdgeInsets.only(left: 34),
                      child: Column(
                        children: [
                          _timeRow(
                            '开始',
                            _start == null ? '选择时间' : timeLabel(_start!),
                            () => _pickTime(false),
                            _start == null
                                ? null
                                : () => setState(() {
                                    _start = null;
                                    _end = null;
                                  }),
                          ),
                          _timeRow(
                            '结束',
                            _end == null
                                ? '未定时间'
                                : '${dateLabel(_end!)} ${timeLabel(_end!)}',
                            _start == null ? null : () => _pickTime(true),
                            _end == null
                                ? null
                                : () => setState(() => _end = null),
                          ),
                        ],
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
