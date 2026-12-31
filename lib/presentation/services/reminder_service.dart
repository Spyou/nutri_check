import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:timezone/timezone.dart' as tz;

import '../controllers/nutrition_controller.dart';

/// One reminder in settings. [key] and the notification ids are the ones used
/// by earlier versions, so saved choices carry over.
enum Reminder {
  breakfast(1, 'Breakfast', [TimeOfDay(hour: 8, minute: 0)]),
  lunch(2, 'Lunch', [TimeOfDay(hour: 13, minute: 0)]),
  dinner(3, 'Dinner', [TimeOfDay(hour: 19, minute: 30)]),
  hydration(50, 'Time for a glass of water', [
    TimeOfDay(hour: 8, minute: 0),
    TimeOfDay(hour: 10, minute: 0),
    TimeOfDay(hour: 12, minute: 0),
    TimeOfDay(hour: 14, minute: 0),
    TimeOfDay(hour: 16, minute: 0),
    TimeOfDay(hour: 18, minute: 0),
    TimeOfDay(hour: 20, minute: 0),
    TimeOfDay(hour: 22, minute: 0),
  ]),
  protein(60, 'How is your protein today?', [
    TimeOfDay(hour: 15, minute: 0),
    TimeOfDay(hour: 20, minute: 30),
  ]),
  evening(70, 'How did today go?', [TimeOfDay(hour: 21, minute: 0)]),
  weekly(80, 'Your week in NutriCore', [TimeOfDay(hour: 18, minute: 0)]);

  const Reminder(this.id, this.title, this.times);
  final int id;
  final String title;
  final List<TimeOfDay> times;

  bool get isMeal => index <= dinner.index;
  String get body => switch (this) {
    breakfast || lunch || dinner => 'Log it with a photo.',
    hydration => 'Tap to add it.',
    protein => 'See how much is left.',
    evening => 'See your calories and protein.',
    weekly => 'See your calories, protein and weight.',
  };
}

class ReminderService extends GetxService {
  static ReminderService get to => Get.find();

  final _plugin = FlutterLocalNotificationsPlugin();
  final _box = GetStorage();
  late final Future<void> _ready = _init();

  Future<void> _init() async {
    tz.setLocalLocation(_deviceZone());
    await _plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/launcher_icon'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (_) {
        if (Get.isRegistered<NutritionController>()) {
          Get.find<NutritionController>().showDate(DateTime.now());
        }
      },
    );
  }

  /// The phone's own time zone, as a fixed offset.
  // Ignores summer-time changes until a reminder is next saved
  static tz.Location _deviceZone() {
    final offset = DateTime.now().timeZoneOffset;
    final minutes = offset.inMinutes.abs();
    String two(int n) => n.toString().padLeft(2, '0');
    final name =
        'GMT${offset.isNegative ? '-' : '+'}'
        '${two(minutes ~/ 60)}:${two(minutes % 60)}';
    return tz.Location(name, const [], const [], [
      tz.TimeZone(offset.inMilliseconds, isDst: false, abbreviation: name),
    ]);
  }

  String _onKey(Reminder r) => 'working_${r.name}_enabled';
  String _timeKey(Reminder r) => 'working_${r.name}_time';

  /// Earlier versions scheduled every reminder the first time one was changed,
  /// and none before that.
  bool isOn(Reminder r) =>
      _box.read(_onKey(r)) ??
      Reminder.values.any((other) => _box.hasData(_onKey(other)));

  TimeOfDay timeOf(Reminder r) {
    final parts = _box.read(_timeKey(r))?.toString().split(':') ?? const [];
    final h = parts.length > 1 ? int.tryParse(parts[0]) : null;
    final m = parts.length > 1 ? int.tryParse(parts[1]) : null;
    return h == null || m == null
        ? r.times.first
        : TimeOfDay(hour: h, minute: m);
  }

  /// Returns false when the phone doesn't allow notifications.
  Future<bool> setOn(Reminder r, bool on) async {
    if (on && !(await Permission.notification.request()).isGranted) {
      return false;
    }
    // Save what the others show now, since saving one changes their default.
    final shown = {for (final o in Reminder.values) o: isOn(o)}..[r] = on;
    for (final e in shown.entries) {
      await _box.write(_onKey(e.key), e.value);
    }
    await _schedule(r);
    return true;
  }

  Future<void> setTime(Reminder r, TimeOfDay time) async {
    await _box.write(_timeKey(r), '${time.hour}:${time.minute}');
    await _schedule(r);
  }

  Future<void> cancelAll() async {
    await _ready;
    await _plugin.cancelAll();
  }

  Future<void> _schedule(Reminder r) async {
    await _ready;
    for (var i = 0; i < r.times.length; i++) {
      await _plugin.cancel(r.id + i);
    }
    if (!isOn(r)) return;
    final times = r.isMeal ? [timeOf(r)] : r.times;
    for (var i = 0; i < times.length; i++) {
      final now = tz.TZDateTime.now(tz.local);
      var at = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day,
        times[i].hour,
        times[i].minute,
      );
      while (!at.isAfter(now) ||
          (r == Reminder.weekly && at.weekday != DateTime.sunday)) {
        at = at.add(const Duration(days: 1));
      }
      await _plugin.zonedSchedule(
        r.id + i,
        r.title,
        r.body,
        at,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'reminders',
            'Reminders',
            channelDescription: 'Meals, water and summaries',
            icon: '@mipmap/launcher_icon',
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: r == Reminder.weekly
            ? DateTimeComponents.dayOfWeekAndTime
            : DateTimeComponents.time,
      );
      if (kDebugMode) print('Reminder ${r.name} at $at');
    }
  }
}
