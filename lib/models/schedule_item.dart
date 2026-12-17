/// 하루 일정표의 일정 한 개.
///
/// 시간은 자정부터의 분(0~1439)으로 저장한다.
/// [weekdays]는 DateTime.weekday 기준(1=월 ~ 7=일).
class ScheduleItem {
  final String id;
  final String title;
  final String memo;
  final int startMin;
  final int endMin;
  final List<int> weekdays;
  final int colorValue;

  /// 시작 몇 분 전에 알림할지. -1이면 알림 없음, 0이면 정시.
  final int remindBefore;

  const ScheduleItem({
    required this.id,
    required this.title,
    this.memo = '',
    required this.startMin,
    required this.endMin,
    required this.weekdays,
    required this.colorValue,
    this.remindBefore = 5,
  });

  bool get hasReminder => remindBefore >= 0;

  bool occursOn(int weekday) => weekdays.contains(weekday);

  ScheduleItem copyWith({
    String? title,
    String? memo,
    int? startMin,
    int? endMin,
    List<int>? weekdays,
    int? colorValue,
    int? remindBefore,
  }) {
    return ScheduleItem(
      id: id,
      title: title ?? this.title,
      memo: memo ?? this.memo,
      startMin: startMin ?? this.startMin,
      endMin: endMin ?? this.endMin,
      weekdays: weekdays ?? this.weekdays,
      colorValue: colorValue ?? this.colorValue,
      remindBefore: remindBefore ?? this.remindBefore,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'memo': memo,
        'startMin': startMin,
        'endMin': endMin,
        'weekdays': weekdays,
        'colorValue': colorValue,
        'remindBefore': remindBefore,
      };

  factory ScheduleItem.fromJson(Map<String, dynamic> j) {
    return ScheduleItem(
      id: j['id'] as String,
      title: (j['title'] as String?) ?? '',
      memo: (j['memo'] as String?) ?? '',
      startMin: (j['startMin'] as num).toInt(),
      endMin: (j['endMin'] as num).toInt(),
      weekdays: ((j['weekdays'] as List?) ?? const [1, 2, 3, 4, 5, 6, 7])
          .map((e) => (e as num).toInt())
          .toList(),
      colorValue: (j['colorValue'] as num?)?.toInt() ?? 0xFF4F7CFF,
      remindBefore: (j['remindBefore'] as num?)?.toInt() ?? 5,
    );
  }
}

String formatMin(int m) {
  final h = (m ~/ 60).toString().padLeft(2, '0');
  final mm = (m % 60).toString().padLeft(2, '0');
  return '$h:$mm';
}

const weekdayLabels = ['월', '화', '수', '목', '금', '토', '일'];

String weekdayLabel(int weekday) => weekdayLabels[weekday - 1];

String weekdaysSummary(List<int> days) {
  final s = [...days]..sort();
  if (s.length == 7) return '매일';
  if (s.length == 5 && s.every((d) => d <= 5)) return '평일';
  if (s.length == 2 && s.contains(6) && s.contains(7)) return '주말';
  return s.map(weekdayLabel).join(' ');
}

String remindLabel(int before) {
  if (before < 0) return '알림 없음';
  if (before == 0) return '정시 알림';
  if (before >= 60 && before % 60 == 0) return '${before ~/ 60}시간 전';
  return '$before분 전';
}
