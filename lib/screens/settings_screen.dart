import 'package:flutter/material.dart';

import '../services/notification_service.dart';
import '../state/schedule_store.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> with WidgetsBindingObserver {
  final _noti = NotificationService.instance;
  bool? _notiAllowed;
  bool? _exactAllowed;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // 시스템 설정에서 돌아오면 권한 상태를 다시 확인하고 알림을 재예약
    if (state == AppLifecycleState.resumed) {
      _refresh();
      StoreScope.read(context).rescheduleNow();
    }
  }

  Future<void> _refresh() async {
    final a = await _noti.areNotificationsEnabled();
    final e = await _noti.canScheduleExact();
    if (mounted) setState(() {
      _notiAllowed = a;
      _exactAllowed = e;
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final scheme = Theme.of(context).colorScheme;

    Widget section(String t) => Padding(
          padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
          child: Text(t,
              style: TextStyle(
                  color: scheme.onSurfaceVariant, fontWeight: FontWeight.w600, fontSize: 13)),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('설정')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
        children: [
          section('화면'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: SegmentedButton<ThemeMode>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: ThemeMode.system, label: Text('시스템'), icon: Icon(Icons.brightness_auto_outlined)),
                  ButtonSegment(value: ThemeMode.light, label: Text('라이트'), icon: Icon(Icons.light_mode_outlined)),
                  ButtonSegment(value: ThemeMode.dark, label: Text('다크'), icon: Icon(Icons.dark_mode_outlined)),
                ],
                selected: {store.themeMode},
                onSelectionChanged: (s) => store.setThemeMode(s.first),
              ),
            ),
          ),
          section('알림'),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('일정 알림 사용'),
                  subtitle: const Text('일정마다 정한 시간에 알려 줍니다'),
                  value: store.notifyEnabled,
                  onChanged: (v) async {
                    if (v) await _noti.requestPermission();
                    await store.setNotifyEnabled(v);
                    _refresh();
                  },
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                ListTile(
                  title: const Text('알림 권한'),
                  subtitle: Text(_notiAllowed == null
                      ? '확인 중…'
                      : _notiAllowed!
                          ? '허용됨'
                          : '꺼져 있음 — 눌러서 허용'),
                  trailing: _statusIcon(_notiAllowed),
                  onTap: () async {
                    await _noti.requestPermission();
                    await store.rescheduleNow();
                    _refresh();
                  },
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                ListTile(
                  title: const Text('정확한 시각에 알림'),
                  subtitle: Text(_exactAllowed == null
                      ? '확인 중…'
                      : _exactAllowed!
                          ? '허용됨 — 정시에 울립니다'
                          : '미허용 — 몇 분 늦게 올 수 있어요. 눌러서 허용'),
                  trailing: _statusIcon(_exactAllowed),
                  onTap: () async {
                    await _noti.requestExactPermission();
                    _refresh();
                  },
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                ListTile(
                  title: const Text('알림 테스트'),
                  trailing: const Icon(Icons.send_rounded),
                  onTap: () => _noti.showTest(),
                ),
              ],
            ),
          ),
          section('데이터'),
          Card(
            child: ListTile(
              title: Text('모든 일정 삭제', style: TextStyle(color: scheme.error)),
              trailing: Icon(Icons.delete_sweep_outlined, color: scheme.error),
              onTap: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('모든 일정 삭제'),
                    content: const Text('저장된 일정이 모두 지워지고 되돌릴 수 없어요.'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('취소')),
                      FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('삭제')),
                    ],
                  ),
                );
                if (ok == true) await store.clearAll();
              },
            ),
          ),
          const SizedBox(height: 28),
          Center(
            child: Text('my schedule 1.0.0',
                style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Widget _statusIcon(bool? ok) {
    if (ok == null) return const SizedBox(width: 24);
    return Icon(ok ? Icons.check_circle_rounded : Icons.error_outline_rounded,
        color: ok ? Colors.green : Theme.of(context).colorScheme.error);
  }
}
