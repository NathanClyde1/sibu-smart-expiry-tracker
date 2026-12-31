import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Schedules local (on-device) expiry reminders for pantry items.
///
/// Two reminder points are supported per item, keyed off the item id:
///   * 3 days before expiry at 09:00 local time
///   * 1 day before expiry at 09:00 local time
///
/// Users control each reminder point from the Alerts tab; the choices persist
/// in SharedPreferences. All plugin calls are failure-tolerant so scheduling
/// never blocks saving pantry items (e.g. in widget tests or if the plugin is
/// unavailable on the platform).
class ExpiryNotificationService {
  ExpiryNotificationService._();

  static final ExpiryNotificationService instance =
      ExpiryNotificationService._();

  static const _threeDaysPref = 'alert_3_days_before';
  static const _oneDayPref = 'alert_1_day_before';
  static const _reminderHour = 9;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  Future<bool> get threeDaysEnabled async =>
      (await SharedPreferences.getInstance()).getBool(_threeDaysPref) ?? true;

  Future<bool> get oneDayEnabled async =>
      (await SharedPreferences.getInstance()).getBool(_oneDayPref) ?? true;

  Future<void> setThreeDaysEnabled(bool value) async {
    await (await SharedPreferences.getInstance())
        .setBool(_threeDaysPref, value);
  }

  Future<void> setOneDayEnabled(bool value) async {
    await (await SharedPreferences.getInstance())
        .setBool(_oneDayPref, value);
  }

  /// Idempotent init; safe to call again.
  Future<void> initialize() async {
    if (_initialized) return;
    try {
      tz_data.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation('Asia/Kuala_Lumpur'));

      const androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');
      const initSettings = InitializationSettings(
        android: androidSettings,
      );

      await _plugin.initialize(initSettings);
      await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();

      _initialized = true;
    } catch (e) {
      // Plugin unavailable (tests / unsupported platform): stay uninitialized
      // and keep every later call a no-op.
      lastError = 'Init failed: $e';
    }
  }

  int _idFor(String itemId, int offsetDays) =>
      (itemId.hashCode + offsetDays * 31) & 0x7fffffff;

  tz.TZDateTime _reminderTime(DateTime expiryDate, int daysBefore) {
    final day = DateTime(
      expiryDate.year,
      expiryDate.month,
      expiryDate.day,
    ).subtract(Duration(days: daysBefore));
    return tz.TZDateTime(
      tz.local,
      day.year,
      day.month,
      day.day,
      _reminderHour,
    );
  }

  Future<void> _schedulePoint(
    String itemId,
    String itemName,
    DateTime expiryDate,
    int daysBefore, {
    required String body,
  }) async {
    final when = _reminderTime(expiryDate, daysBefore);
    if (!when.isAfter(tz.TZDateTime.now(tz.local))) return;

    await _plugin.zonedSchedule(
      _idFor(itemId, daysBefore),
      'Expiring soon: $itemName',
      body,
      when,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'expiry_reminders',
          'Expiry reminders',
          channelDescription:
              'Reminders before pantry items expire so food gets used, not binned.',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  /// (Re)schedules the enabled reminder points for [itemId]. Cancels any
  /// existing reminders for the item first so edits never double-book.
  Future<void> scheduleForItem({
    required String itemId,
    required String itemName,
    required DateTime expiryDate,
  }) async {
    if (!_initialized) return;
    try {
      await cancelForItem(itemId);
      if (await threeDaysEnabled) {
        await _schedulePoint(
          itemId,
          itemName,
          expiryDate,
          3,
          body: '$itemName expires in 3 days — plan a meal around it.',
        );
      }
      if (await oneDayEnabled) {
        await _schedulePoint(
          itemId,
          itemName,
          expiryDate,
          1,
          body: '$itemName expires tomorrow — use it or compost it.',
        );
      }
    } catch (_) {
      // Never block pantry saves on a scheduling failure.
    }
  }

  Future<void> cancelForItem(String itemId) async {
    if (!_initialized) return;
    try {
      await _plugin.cancel(_idFor(itemId, 3));
      await _plugin.cancel(_idFor(itemId, 1));
    } catch (_) {}
  }

  /// Live Android notification permission state for the Alerts status card.
  Future<bool> areNotificationsAllowed() async {
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      return await android?.areNotificationsEnabled() ?? true;
    } catch (_) {
      return true;
    }
  }

  /// Requests notification permission (Android 13+) and returns the resulting
  /// enabled state, including when the user was sent to system settings.
  Future<bool> requestNotificationsPermission() async {
    try {
      await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
    } catch (_) {}
    return areNotificationsAllowed();
  }

  /// Cancels everything (used when a reminder toggle is turned off).
  Future<void> cancelAll() async {
    if (!_initialized) return;
    try {
      await _plugin.cancelAll();
    } catch (_) {}
  }

  /// Errors from initialize()/scheduling, surfaced to the UI for debugging.
  String? lastError;

  /// Demo helper: shows a sample reminder immediately so the team can demo
  /// the notification pipeline live without waiting on alarm batching.
  /// Returns null on success, or the error message if it failed.
  Future<String?> showTestNotification() async {
    if (!_initialized) {
      return lastError ?? 'Notification engine is not initialized.';
    }
    try {
      await _plugin.show(
        0x5EED,
        'Expiring soon: Sample milk',
        'Sample milk expires tomorrow — use it or compost it.',
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'expiry_reminders',
            'Expiry reminders',
            channelDescription:
                'Reminders before pantry items expire so food gets used, not binned.',
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
      );
      return null;
    } catch (e) {
      lastError = e.toString();
      return lastError;
    }
  }
}
