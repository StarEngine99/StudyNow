import 'dart:typed_data';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;
    tz.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Ho_Chi_Minh'));

    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    await _plugin.initialize(const InitializationSettings(android: android));

    await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(
          AndroidNotificationChannel(
            'studynow_reminders',
            'Nhắc lịch StudyNow',
            description: 'Nhắc môn học, lịch thi, thói quen và Pomodoro',
            importance: Importance.max,
            playSound: true,
            enableVibration: true,
            vibrationPattern: Int64List.fromList([0, 1000, 500, 1500]),
          ),
        );
    _initialized = true;
  }

  Future<bool> requestPermission() async {
    await initialize();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final granted = await android?.requestNotificationsPermission();
    await android?.requestExactAlarmsPermission();
    return granted ?? false;
  }

  Future<void> showTestNotification() async {
    await initialize();
    await _plugin.show(
      999,
      'StudyNow • Thông báo hoạt động',
      'Chuông thông báo và lịch nhắc đã sẵn sàng (Rung/chuông 3s).',
      NotificationDetails(
        android: AndroidNotificationDetails(
          'studynow_reminders',
          'Nhắc lịch StudyNow',
          importance: Importance.max,
          priority: Priority.max,
          playSound: true,
          enableVibration: true,
          vibrationPattern: Int64List.fromList([0, 1000, 500, 1500]),
        ),
      ),
    );
  }

  Future<void> showPomodoroFinished() async {
    await initialize();
    await _plugin.show(
      888,
      'Pomodoro Hoàn thành! 🍅',
      'Đã hết giờ tập trung. Hãy nghỉ ngơi thư giãn nhé!',
      NotificationDetails(
        android: AndroidNotificationDetails(
          'studynow_reminders',
          'Nhắc lịch StudyNow',
          importance: Importance.max,
          priority: Priority.max,
          playSound: true,
          enableVibration: true,
          vibrationPattern: Int64List.fromList([0, 1000, 500, 1500]),
        ),
      ),
    );
  }

  Future<void> scheduleExam({
    required int id,
    required String subject,
    required String room,
    required DateTime time,
    int reminderMinutesBefore = 30,
  }) async {
    await initialize();
    final trigger = time.subtract(Duration(minutes: reminderMinutesBefore));
    if (!trigger.isAfter(DateTime.now())) return;
    await _plugin.zonedSchedule(
      id,
      'Nhắc lịch thi: $subject',
      'Thi tại phòng $room lúc ${_formatDateTime(time)}.',
      tz.TZDateTime.from(trigger, tz.local),
      NotificationDetails(
        android: AndroidNotificationDetails(
          'studynow_reminders',
          'Nhắc lịch StudyNow',
          importance: Importance.max,
          priority: Priority.max,
          playSound: true,
          enableVibration: true,
          vibrationPattern: Int64List.fromList([0, 1000, 500, 1500]),
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      matchDateTimeComponents: null,
    );
  }

  Future<void> scheduleHabit({
    required int id,
    required String title,
    int hour = 20,
    int minute = 0,
  }) async {
    await initialize();
    final now = tz.TZDateTime.now(tz.local);
    final trigger =
        tz.TZDateTime(
          tz.local,
          now.year,
          now.month,
          now.day,
          hour,
          minute,
        ).isAfter(now)
        ? tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute)
        : tz.TZDateTime(tz.local, now.year, now.month, now.day + 1, hour, minute);
    await _plugin.zonedSchedule(
      id,
      'Giờ thực hiện thói quen',
      'Hãy hoàn thành: $title',
      trigger,
      NotificationDetails(
        android: AndroidNotificationDetails(
          'studynow_reminders',
          'Nhắc lịch StudyNow',
          importance: Importance.max,
          priority: Priority.max,
          playSound: true,
          enableVibration: true,
          vibrationPattern: Int64List.fromList([0, 1000, 500, 1500]),
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  Future<void> scheduleCourse({
    required int id,
    required String subject,
    required String room,
    required int day,
    required int startHour,
    required int startMinute,
    int reminderMinutesBefore = 10,
  }) async {
    await initialize();
    final now = tz.TZDateTime.now(tz.local);
    var trigger = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      startHour,
      startMinute,
    ).subtract(Duration(minutes: reminderMinutesBefore));
    while (trigger.weekday != day || !trigger.isAfter(now)) {
      trigger = trigger.add(const Duration(days: 1));
    }
    await _plugin.zonedSchedule(
      id,
      'Sắp vào lớp: $subject',
      'Bắt đầu lúc ${_formatTime(startHour, startMinute)} tại phòng $room.',
      trigger,
      NotificationDetails(
        android: AndroidNotificationDetails(
          'studynow_reminders',
          'Nhắc lịch StudyNow',
          importance: Importance.max,
          priority: Priority.max,
          playSound: true,
          enableVibration: true,
          vibrationPattern: Int64List.fromList([0, 1000, 500, 1500]),
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
    );
  }

  Future<void> cancel(int id) => _plugin.cancel(id);

  Future<void> cancelAll() => _plugin.cancelAll();

  String _formatTime(int hour, int minute) =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  String _formatDateTime(DateTime time) =>
      '${time.day.toString().padLeft(2, '0')}/${time.month.toString().padLeft(2, '0')} '
      '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
}
