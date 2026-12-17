import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/schedule_item.dart';
import '../services/notification_service.dart';

/// 앱 전체 상태 (일정 목록 + 설정). shared_preferences에 저장한다.
class ScheduleStore extends ChangeNotifier {
  static const _kItems = 'schedule_items_v1';
  static const _kTheme = 'theme_mode_v1';
  static const _kNotify = 'notify_enabled_v1';

  final NotificationService _notifications;
  ScheduleStore(this._notifications);

  SharedPreferences? _prefs;
  List<ScheduleItem> _items = [];
  ThemeMode _themeMode = ThemeMode.system;
  bool _notifyEnabled = true;
  bool _loaded = false;

  List<ScheduleItem> get items => List.unmodifiable(_items);
  ThemeMode get themeMode => _themeMode;
  bool get notifyEnabled => _notifyEnabled;
  bool get loaded => _loaded;

  /// 특정 요일의 일정을 시작 시각 순으로.
  List<ScheduleItem> itemsFor(int weekday) {
    final list = _items.where((e) => e.occursOn(weekday)).toList()
      ..sort((a, b) {
        final c = a.startMin.compareTo(b.startMin);
        return c != 0 ? c : a.endMin.compareTo(b.endMin);
      });
    return list;
  }

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    final raw = _prefs!.getString(_kItems);
    if (raw != null) {
      try {
        final list = jsonDecode(raw) as List;
        _items = list
            .map((e) => ScheduleItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      } catch (_) {
        _items = [];
      }
    } else {
      _items = _sampleItems();
    }
    final themeIdx = _prefs!.getInt(_kTheme) ?? 0;
    _themeMode = (themeIdx >= 0 && themeIdx < ThemeMode.values.length)
        ? ThemeMode.values[themeIdx]
        : ThemeMode.system;
    _notifyEnabled = _prefs!.getBool(_kNotify) ?? true;
    _loaded = true;
    notifyListeners();
    if (raw == null) await _saveItems();
    _reschedule();
  }

  Future<void> upsert(ScheduleItem item) async {
    final i = _items.indexWhere((e) => e.id == item.id);
    if (i >= 0) {
      _items[i] = item;
    } else {
      _items.add(item);
    }
    notifyListeners();
    await _saveItems();
    _reschedule();
  }

  Future<void> remove(String id) async {
    _items.removeWhere((e) => e.id == id);
    notifyListeners();
    await _saveItems();
    _reschedule();
  }

  Future<void> clearAll() async {
    _items = [];
    notifyListeners();
    await _saveItems();
    _reschedule();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    notifyListeners();
    await _prefs?.setInt(_kTheme, mode.index);
  }

  Future<void> setNotifyEnabled(bool v) async {
    _notifyEnabled = v;
    notifyListeners();
    await _prefs?.setBool(_kNotify, v);
    _reschedule();
  }

  Future<void> rescheduleNow() => _notifications.rescheduleAll(_items, enabled: _notifyEnabled);

  void _reschedule() {
    // 화면을 막지 않도록 기다리지 않는다.
    _notifications.rescheduleAll(_items, enabled: _notifyEnabled);
  }

  Future<void> _saveItems() async {
    await _prefs?.setString(
        _kItems, jsonEncode(_items.map((e) => e.toJson()).toList()));
  }

  static String newId() => DateTime.now().microsecondsSinceEpoch.toString();

  List<ScheduleItem> _sampleItems() {
    const weekdays = [1, 2, 3, 4, 5];
    return [
      ScheduleItem(id: 's1', title: '아침 준비', startMin: 7 * 60, endMin: 7 * 60 + 40,
          weekdays: weekdays, colorValue: 0xFFFFA94D, remindBefore: -1),
      ScheduleItem(id: 's2', title: '오전 업무', startMin: 9 * 60, endMin: 12 * 60,
          weekdays: weekdays, colorValue: 0xFF4F7CFF, remindBefore: 10),
      ScheduleItem(id: 's3', title: '점심', startMin: 12 * 60, endMin: 13 * 60,
          weekdays: weekdays, colorValue: 0xFF38C793, remindBefore: 0),
      ScheduleItem(id: 's4', title: '오후 업무', startMin: 13 * 60, endMin: 17 * 60,
          weekdays: weekdays, colorValue: 0xFF8B5CF6, remindBefore: 10),
    ];
  }
}

/// ChangeNotifier를 위젯 트리에 전달 (외부 패키지 없이).
class StoreScope extends InheritedNotifier<ScheduleStore> {
  const StoreScope({super.key, required ScheduleStore store, required super.child})
      : super(notifier: store);

  static ScheduleStore of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;

  static ScheduleStore read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<StoreScope>()!.notifier!;
}
