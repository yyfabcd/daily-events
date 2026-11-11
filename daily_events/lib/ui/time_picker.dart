import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'format.dart';
import 'theme.dart';

Future<DateTime?> showTimeWheelPicker(
  BuildContext context, {
  required DateTime initial,
  required String title,
  bool allowDateChange = false,
  DateTime? firstDate,
}) {
  FocusManager.instance.primaryFocus?.unfocus();
  return showModalBottomSheet<DateTime>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => TimeWheelPicker(
      initial: initial,
      title: title,
      allowDateChange: allowDateChange,
      firstDate: firstDate,
    ),
  );
}

class TimeWheelPicker extends StatefulWidget {
  const TimeWheelPicker({
    super.key,
    required this.initial,
    required this.title,
    this.allowDateChange = false,
    this.firstDate,
  });
  final DateTime initial;
  final String title;
  final bool allowDateChange;
  final DateTime? firstDate;
  @override
  State<TimeWheelPicker> createState() => _TimeWheelPickerState();
}

class _TimeWheelPickerState extends State<TimeWheelPicker> {
  late final FixedExtentScrollController _hours;
  late final FixedExtentScrollController _minutes;
  late DateTime _date;
  @override
  void initState() {
    super.initState();
    _date = widget.initial;
    _hours = FixedExtentScrollController(initialItem: widget.initial.hour);
    _minutes = FixedExtentScrollController(initialItem: widget.initial.minute);
  }

  @override
  void dispose() {
    _hours.dispose();
    _minutes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final extent = math.max(
      48.0,
      MediaQuery.textScalerOf(context).scale(24) + 16,
    );
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .85,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.title,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('取消'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(
                      context,
                      DateTime(
                        _date.year,
                        _date.month,
                        _date.day,
                        _hours.selectedItem,
                        _minutes.selectedItem,
                      ),
                    ),
                    child: const Text('确定'),
                  ),
                ],
              ),
              if (widget.allowDateChange)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () async {
                      final date = await showDatePicker(
                        context: context,
                        helpText: '结束日期',
                        initialDate: _date,
                        firstDate: widget.firstDate ?? DateTime(1900),
                        lastDate: DateTime(2100, 12, 31),
                      );
                      if (date != null && mounted) setState(() => _date = date);
                    },
                    icon: const Icon(Icons.calendar_month_outlined, size: 18),
                    label: Text('结束日期  ${dateLabel(_date)}'),
                  ),
                ),
              const SizedBox(height: 16),
              ColorPanel(
                color: water,
                padding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
                child: Column(
                  children: [
                    const Row(
                      children: [
                        Expanded(
                          child: Text(
                            '小时',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: muted, fontSize: 12),
                          ),
                        ),
                        SizedBox(width: 20),
                        Expanded(
                          child: Text(
                            '分钟',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: muted, fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(
                      height: extent * 3.5,
                      child: Row(
                        children: [
                          Expanded(child: _column('小时', _hours, 24, extent)),
                          const Text(
                            ':',
                            style: TextStyle(fontSize: 26, color: accent),
                          ),
                          Expanded(child: _column('分钟', _minutes, 60, extent)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                '上下滑动选择时间 · 24 小时制',
                style: TextStyle(color: muted, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _column(
    String label,
    FixedExtentScrollController controller,
    int count,
    double extent,
  ) => Semantics(
    label: label,
    child: CupertinoPicker(
      key: ValueKey('time-$label'),
      scrollController: controller,
      itemExtent: extent,
      diameterRatio: 1.6,
      squeeze: 1.1,
      selectionOverlay: const CupertinoPickerDefaultSelectionOverlay(
        background: Color(0x18355e60),
      ),
      onSelectedItemChanged: (_) {},
      children: List.generate(
        count,
        (index) => Center(
          child: Text(
            index.toString().padLeft(2, '0'),
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w500,
              color: ink,
              fontFamily: Theme.of(context).textTheme.bodyLarge?.fontFamily,
            ),
          ),
        ),
      ),
    ),
  );
}
