import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/schedule_item.dart';
import '../state/schedule_store.dart';

const scheduleColors = <int>[
  0xFF4F7CFF, // blue
  0xFF8B5CF6, // violet
  0xFFEC4899, // pink
  0xFFF97316, // orange
  0xFFFFA94D, // amber
  0xFF38C793, // green
  0xFF14B8A6, // teal
  0xFF64748B, // slate
];

const remindOptions = <int>[-1, 0, 5, 10, 15, 30, 60];

class EditScreen extends StatefulWidget {
  const EditScreen({super.key, this.item, required this.initialWeekday});
  final ScheduleItem? item;
  final int initialWeekday;

  @override
  State<EditScreen> createState() => _EditScreenState();
}

class _EditScreenState extends State<EditScreen> {
  late final TextEditingController _title;
  late final TextEditingController _memo;
  late int _start;
  late int _end;
  late Set<int> _days;
  late int _color;
  late int _remind;

  bool get _isNew => widget.item == null;

  @override
  void initState() {
    super.initState();
    final it = widget.item;
    _title = TextEditingController(text: it?.title ?? '');
    _memo = TextEditingController(text: it?.memo ?? '');
    if (it != null) {
      _start = it.startMin;
      _end = it.endMin;
      _days = it.weekdays.toSet();
      _color = it.colorValue;
      _remind = it.remindBefore;
    } else {
      final now = TimeOfDay.now();
      _start = ((now.hour + 1) % 24) * 60;
      _end = math.min(_start + 60, 24 * 60 - 1);
      _days = {widget.initialWeekday};
      _color = scheduleColors.first;
      _remind = 5;
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _memo.dispose();
    super.dispose();
  }

  Future<void> _pickTime(bool isStart) async {
    final cur = isStart ? _start : _end;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: cur ~/ 60, minute: cur % 60),
    );
    if (picked == null) return;
    final m = picked.hour * 60 + picked.minute;
    setState(() {
      if (isStart) {
        final dur = _end - _start;
        _start = m;
        if (_end <= _start) _end = math.min(_start + (dur > 0 ? dur : 60), 24 * 60 - 1);
      } else {
        _end = m;
      }
    });
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      _snack('일정 이름을 입력해 주세요.');
      return;
    }
    if (_end <= _start) {
      _snack('종료 시각은 시작 시각보다 늦어야 해요.');
      return;
    }
    if (_days.isEmpty) {
      _snack('요일을 하나 이상 선택해 주세요.');
      return;
    }

    final store = StoreScope.read(context);
    final item = ScheduleItem(
      id: widget.item?.id ?? ScheduleStore.newId(),
      title: title,
      memo: _memo.text.trim(),
      startMin: _start,
      endMin: _end,
      weekdays: (_days.toList()..sort()),
      colorValue: _color,
      remindBefore: _remind,
    );
    await store.upsert(item);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('일정 삭제'),
        content: Text('"${widget.item!.title}" 일정을 삭제할까요?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('취소')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('삭제')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await StoreScope.read(context).remove(widget.item!.id);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final sectionStyle = Theme.of(context)
        .textTheme
        .labelLarge
        ?.copyWith(color: scheme.onSurfaceVariant, fontWeight: FontWeight.w600);

    return Scaffold(
      appBar: AppBar(
        title: Text(_isNew ? '새 일정' : '일정 편집'),
        actions: [
          if (!_isNew)
            IconButton(
              tooltip: '삭제',
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: _delete,
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: _save,
            child: const Text('저장', style: TextStyle(fontSize: 16)),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          TextField(
            controller: _title,
            autofocus: _isNew,
            textInputAction: TextInputAction.done,
            decoration: const InputDecoration(hintText: '일정 이름'),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 22),
          Text('시간', style: sectionStyle),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _TimeBox(label: '시작', value: formatMin(_start), onTap: () => _pickTime(true))),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Icon(Icons.arrow_forward_rounded, color: scheme.onSurfaceVariant),
              ),
              Expanded(child: _TimeBox(label: '종료', value: formatMin(_end), onTap: () => _pickTime(false))),
            ],
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              Text('반복 요일', style: sectionStyle),
              const Spacer(),
              _QuickChip(label: '매일', onTap: () => setState(() => _days = {1, 2, 3, 4, 5, 6, 7})),
              _QuickChip(label: '평일', onTap: () => setState(() => _days = {1, 2, 3, 4, 5})),
              _QuickChip(label: '주말', onTap: () => setState(() => _days = {6, 7})),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: List.generate(7, (i) {
              final d = i + 1;
              final sel = _days.contains(d);
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: GestureDetector(
                    onTap: () => setState(() => sel ? _days.remove(d) : _days.add(d)),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      height: 42,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: sel ? scheme.primary : scheme.surfaceContainerHighest.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(weekdayLabel(d),
                          style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: sel ? scheme.onPrimary : scheme.onSurface)),
                    ),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 22),
          Text('알림', style: sectionStyle),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: remindOptions
                .map((r) => ChoiceChip(
                      label: Text(remindLabel(r)),
                      selected: _remind == r,
                      onSelected: (_) => setState(() => _remind = r),
                    ))
                .toList(),
          ),
          const SizedBox(height: 22),
          Text('색상', style: sectionStyle),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: scheduleColors.map((c) {
              final sel = c == _color;
              return GestureDetector(
                onTap: () => setState(() => _color = c),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: Color(c),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: sel ? scheme.onSurface : Colors.transparent,
                      width: 2.5,
                    ),
                  ),
                  child: sel ? const Icon(Icons.check_rounded, color: Colors.white, size: 20) : null,
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 22),
          Text('메모', style: sectionStyle),
          const SizedBox(height: 8),
          TextField(
            controller: _memo,
            minLines: 2,
            maxLines: 5,
            decoration: const InputDecoration(hintText: '장소, 준비물 등 (선택)'),
          ),
        ],
      ),
    );
  }
}

class _TimeBox extends StatelessWidget {
  const _TimeBox({required this.label, required this.value, required this.onTap});
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
              const SizedBox(height: 2),
              Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickChip extends StatelessWidget {
  const _QuickChip({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: ActionChip(
        label: Text(label, style: const TextStyle(fontSize: 12)),
        visualDensity: VisualDensity.compact,
        onPressed: onTap,
      ),
    );
  }
}
