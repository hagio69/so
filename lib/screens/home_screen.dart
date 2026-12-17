import 'dart:async';

import 'package:flutter/material.dart';

import '../models/schedule_item.dart';
import '../services/notification_service.dart';
import '../state/schedule_store.dart';
import 'edit_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  late DateTime _now;
  late int _selectedDay;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _now = DateTime.now();
    _selectedDay = _now.weekday;
    WidgetsBinding.instance.addObserver(this);
    _startClock();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final store = StoreScope.read(context);
      if (store.notifyEnabled) {
        await NotificationService.instance.requestPermission();
        await store.rescheduleNow();
      }
    });
  }

  void _startClock() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final n = DateTime.now();
      if (n.day != _now.day && _selectedDay == _now.weekday) {
        _selectedDay = n.weekday; // 자정이 지나면 오늘 탭으로 따라감
      }
      setState(() => _now = n);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      setState(() => _now = DateTime.now());
      _startClock();
    } else if (state == AppLifecycleState.paused) {
      _timer?.cancel();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  int get _nowMin => _now.hour * 60 + _now.minute;
  bool get _viewingToday => _selectedDay == _now.weekday;

  Future<void> _openEditor([ScheduleItem? item]) async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => EditScreen(item: item, initialWeekday: _selectedDay),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final scheme = Theme.of(context).colorScheme;
    final todayItems = store.itemsFor(_now.weekday);
    final current = todayItems
        .where((e) => e.startMin <= _nowMin && _nowMin < e.endMin)
        .toList();
    final next = todayItems.where((e) => e.startMin > _nowMin).toList();
    final dayItems = store.itemsFor(_selectedDay);

    return Scaffold(
      appBar: AppBar(
        title: const Text('my schedule'),
        actions: [
          IconButton(
            tooltip: '설정',
            icon: const Icon(Icons.tune_rounded),
            onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SettingsScreen())),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('일정 추가'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 100),
          children: [
            _ClockHeader(now: _now),
            const SizedBox(height: 16),
            _NowCard(
              nowMin: _nowMin,
              seconds: _now.second,
              current: current.isEmpty ? null : current.first,
              next: next.isEmpty ? null : next.first,
            ),
            const SizedBox(height: 24),
            _WeekdayBar(
              selected: _selectedDay,
              today: _now.weekday,
              onSelect: (d) => setState(() => _selectedDay = d),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Text(
                  _viewingToday ? '오늘 일정' : '${weekdayLabel(_selectedDay)}요일 일정',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(width: 8),
                Text('${dayItems.length}개',
                    style: TextStyle(color: scheme.onSurfaceVariant)),
              ],
            ),
            const SizedBox(height: 12),
            if (dayItems.isEmpty)
              _EmptyState(onAdd: () => _openEditor())
            else
              ...dayItems.map((item) {
                final state = !_viewingToday
                    ? _ItemState.upcoming
                    : item.endMin <= _nowMin
                        ? _ItemState.past
                        : item.startMin <= _nowMin
                            ? _ItemState.now
                            : _ItemState.upcoming;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _ScheduleTile(
                    item: item,
                    state: state,
                    nowMin: _nowMin,
                    onTap: () => _openEditor(item),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}

class _ClockHeader extends StatelessWidget {
  const _ClockHeader({required this.now});
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    final ss = now.second.toString().padLeft(2, '0');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${now.year}년 ${now.month}월 ${now.day}일 ${weekdayLabel(now.weekday)}요일',
          style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 15),
        ),
        const SizedBox(height: 4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text('$hh:$mm',
                style: TextStyle(
                  fontSize: 64,
                  height: 1.05,
                  fontWeight: FontWeight.w300,
                  letterSpacing: -2,
                  color: scheme.onSurface,
                  fontFeatures: const [FontFeature.tabularFigures()],
                )),
            const SizedBox(width: 6),
            Text(ss,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w400,
                  color: scheme.primary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                )),
          ],
        ),
      ],
    );
  }
}

class _NowCard extends StatelessWidget {
  const _NowCard({
    required this.nowMin,
    required this.seconds,
    required this.current,
    required this.next,
  });
  final int nowMin;
  final int seconds;
  final ScheduleItem? current;
  final ScheduleItem? next;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cur = current;
    final nxt = next;

    Widget body;
    if (cur != null) {
      final total = (cur.endMin - cur.startMin) * 60;
      final done = (nowMin - cur.startMin) * 60 + seconds;
      final remain = cur.endMin - nowMin;
      final color = Color(cur.colorValue);
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Label(text: '지금', color: color),
          const SizedBox(height: 8),
          Text(cur.title,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text('${formatMin(cur.startMin)} – ${formatMin(cur.endMin)} · $remain분 남음',
              style: TextStyle(color: scheme.onSurfaceVariant)),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: total == 0 ? 0.0 : (done / total).clamp(0.0, 1.0).toDouble(),
              minHeight: 8,
              color: color,
              backgroundColor: color.withValues(alpha: 0.15),
            ),
          ),
          if (nxt != null) ...[
            const SizedBox(height: 14),
            Text('다음  ${formatMin(nxt.startMin)} ${nxt.title}',
                style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13)),
          ],
        ],
      );
    } else if (nxt != null) {
      final until = nxt.startMin - nowMin;
      final untilText = until >= 60 ? '${until ~/ 60}시간 ${until % 60}분 후' : '$until분 후';
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Label(text: '다음 일정', color: Color(nxt.colorValue)),
          const SizedBox(height: 8),
          Text(nxt.title,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text('${formatMin(nxt.startMin)} 시작 · $untilText',
              style: TextStyle(color: scheme.onSurfaceVariant)),
        ],
      );
    } else {
      body = Row(
        children: [
          Icon(Icons.wb_cloudy_outlined, color: scheme.primary, size: 30),
          const SizedBox(width: 14),
          Expanded(
            child: Text('오늘 남은 일정이 없어요.',
                style: TextStyle(fontSize: 16, color: scheme.onSurfaceVariant)),
          ),
        ],
      );
    }

    return Card(
      child: Padding(padding: const EdgeInsets.all(20), child: body),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label({required this.text, required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(text,
          style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12)),
    );
  }
}

class _WeekdayBar extends StatelessWidget {
  const _WeekdayBar({required this.selected, required this.today, required this.onSelect});
  final int selected;
  final int today;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: List.generate(7, (i) {
        final d = i + 1;
        final isSel = d == selected;
        final isToday = d == today;
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: Material(
              color: isSel ? scheme.primary : scheme.surfaceContainerHighest.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => onSelect(d),
                child: SizedBox(
                  height: 46,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(weekdayLabel(d),
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: isSel
                                ? scheme.onPrimary
                                : (d >= 6 ? scheme.error : scheme.onSurface),
                          )),
                      const SizedBox(height: 3),
                      Container(
                        width: 4,
                        height: 4,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isToday
                              ? (isSel ? scheme.onPrimary : scheme.primary)
                              : Colors.transparent,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}

enum _ItemState { past, now, upcoming }

class _ScheduleTile extends StatelessWidget {
  const _ScheduleTile({
    required this.item,
    required this.state,
    required this.nowMin,
    required this.onTap,
  });
  final ScheduleItem item;
  final _ItemState state;
  final int nowMin;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = Color(item.colorValue);
    final isNow = state == _ItemState.now;
    final isPast = state == _ItemState.past;

    return Opacity(
      opacity: isPast ? 0.45 : 1,
      child: Card(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: isNow ? BorderSide(color: color, width: 1.6) : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(width: 5, color: color),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 4, 14),
                  child: SizedBox(
                    width: 52,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(formatMin(item.startMin),
                            style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontFeatures: [FontFeature.tabularFigures()])),
                        const SizedBox(height: 2),
                        Text(formatMin(item.endMin),
                            style: TextStyle(
                                color: scheme.onSurfaceVariant,
                                fontSize: 13,
                                fontFeatures: const [FontFeature.tabularFigures()])),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 14, 14, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(item.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    decoration: isPast ? TextDecoration.lineThrough : null,
                                  )),
                            ),
                            if (isNow) _Label(text: 'NOW', color: color),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(
                                item.hasReminder
                                    ? Icons.notifications_none_rounded
                                    : Icons.notifications_off_outlined,
                                size: 14,
                                color: scheme.onSurfaceVariant),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                '${remindLabel(item.remindBefore)} · ${weekdaysSummary(item.weekdays)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
                              ),
                            ),
                          ],
                        ),
                        if (item.memo.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(item.memo,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13)),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onAdd});
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
        child: Column(
          children: [
            Icon(Icons.event_note_outlined, size: 40, color: scheme.primary),
            const SizedBox(height: 10),
            Text('등록된 일정이 없어요', style: TextStyle(color: scheme.onSurfaceVariant)),
            const SizedBox(height: 12),
            FilledButton.tonal(onPressed: onAdd, child: const Text('일정 추가하기')),
          ],
        ),
      ),
    );
  }
}
