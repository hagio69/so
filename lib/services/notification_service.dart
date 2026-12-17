import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../models/schedule_item.dart';

/// 일정 시작 전 알림을 요일·시각 반복으로 예약한다.
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  static const _channelId = 'schedule_reminder';
  static const _channelName = '일정 알림';
  static const _channelDesc = '일정 시작 전에 알려 줍니다.';

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  Future<void> init() async {
    if (_initialized) return;
    tzdata.initializeTimeZones();
    try {
      final name = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(name));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('Asia/Seoul'));
    }

    const settings = InitializationSettings(
      android: AndroidInitializationSettings('ic_stat_notify'),
    );
    await _plugin.initialize(settings);
    _initialized = true;
  }

  /// 알림 권한(Android 13+)을 요청한다. 허용 여부를 돌려준다.
  Future<bool> requestPermission() async {
    final granted = await _android?.requestNotificationsPermission();
    return granted ?? true;
  }

  Future<bool> areNotificationsEnabled() async {
    return await _android?.areNotificationsEnabled() ?? false;
  }

  /// 정확한 시각 알림 권한(Android 12+). 사용자가 설정 화면에서 허용해야 한다.
  Future<bool> canScheduleExact() async {
    return await _android?.canScheduleExactNotifications() ?? false;
  }

  Future<void> requestExactPermission() async {
    await _android?.requestExactAlarmsPermission();
  }

  NotificationDetails get _details => const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: _channelDesc,
          importance: Importance.high,
          priority: Priority.high,
          icon: 'ic_stat_notify',
          color: Color(0xFF4F7CFF),
        ),
      );

  Future<void> showTest() async {
    await _plugin.show(
      999999,
      'my schedule',
      '알림이 정상적으로 동작합니다.',
      _details,
    );
  }

  Future<void> cancelAll() => _plugin.cancelAll();

  /// 전체 일정의 알림을 다시 예약한다.
  Future<void> rescheduleAll(List<ScheduleItem> items, {required bool enabled}) async {
    await init();
    await _plugin.cancelAll();
    if (!enabled) return;

    final exact = await canScheduleExact();
    final mode = exact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;

    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      if (!item.hasReminder) continue;
      for (final weekday in item.weekdays) {
        var fireMin = item.startMin - item.remindBefore;
        var fireDay = weekday;
        while (fireMin < 0) {
          fireMin += 24 * 60;
          fireDay = fireDay == 1 ? 7 : fireDay - 1;
        }
        final when = _nextInstance(fireDay, fireMin);
        final body = item.remindBefore == 0
            ? '지금 시작합니다 (${formatMin(item.startMin)}~${formatMin(item.endMin)})'
            : '${remindLabel(item.remindBefore)} · ${formatMin(item.startMin)}~${formatMin(item.endMin)}';
        try {
          await _plugin.zonedSchedule(
            i * 10 + weekday, // 일정 순번 + 요일로 고유 ID
            item.title,
            body,
            when,
            _details,
            androidScheduleMode: mode,
            matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
          );
        } catch (e) {
          debugPrint('알림 예약 실패: $e');
        }
      }
    }
  }

  tz.TZDateTime _nextInstance(int weekday, int minuteOfDay) {
    final now = tz.TZDateTime.now(tz.local);
    var t = tz.TZDateTime(tz.local, now.year, now.month, now.day,
        minuteOfDay ~/ 60, minuteOfDay % 60);
    while (t.weekday != weekday || !t.isAfter(now)) {
      t = t.add(const Duration(days: 1));
    }
    return t;
  }
}
