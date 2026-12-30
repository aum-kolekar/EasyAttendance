import '../db/database_helper.dart';

// Central place for all configurable salary-calculation settings.
// Defaults here match the app's existing behavior exactly, so anyone
// upgrading sees ZERO change until they actually open Settings and
// change something.
class SettingsService {
  static const _keyCountHolidaysAsWorkingDays = 'countHolidaysAsWorkingDays';
  static const _keyHolidaysPerMonth = 'holidaysPerMonth';
  static const _keyDaysInMonthMode = 'daysInMonthMode'; // 'default' or 'custom'
  static const _keyCustomDaysInMonth = 'customDaysInMonth';

  // Default: false = holidays are EXCLUDED from the pay divisor (today's
  // existing behavior - per-day rate based on totalDays - holidaysPerMonth).
  static Future<bool> getCountHolidaysAsWorkingDays() async {
    final raw = await DatabaseHelper.instance.getSetting(_keyCountHolidaysAsWorkingDays);
    return raw == 'true';
  }

  static Future<void> setCountHolidaysAsWorkingDays(bool value) async {
    await DatabaseHelper.instance.setSetting(_keyCountHolidaysAsWorkingDays, value.toString());
  }

  // Default: 4 - matches the existing hardcoded monthly quota. This
  // number is ALWAYS used as the monthly marking cap (Mark Attendance
  // disables the Holiday button past this many), regardless of the
  // toggle above. It only additionally affects pay math when the
  // toggle is OFF.
  static Future<int> getHolidaysPerMonth() async {
    final raw = await DatabaseHelper.instance.getSetting(_keyHolidaysPerMonth);
    return int.tryParse(raw ?? '') ?? 4;
  }

  static Future<void> setHolidaysPerMonth(int value) async {
    await DatabaseHelper.instance.setSetting(_keyHolidaysPerMonth, value.toString());
  }

  // Default: 'default' (use the real calendar length of each month).
  static Future<String> getDaysInMonthMode() async {
    final raw = await DatabaseHelper.instance.getSetting(_keyDaysInMonthMode);
    return raw ?? 'default';
  }

  static Future<void> setDaysInMonthMode(String mode) async {
    await DatabaseHelper.instance.setSetting(_keyDaysInMonthMode, mode);
  }

  // Only meaningful when mode is 'custom'. Default suggestion is 30
  // if never set.
  static Future<int> getCustomDaysInMonth() async {
    final raw = await DatabaseHelper.instance.getSetting(_keyCustomDaysInMonth);
    return int.tryParse(raw ?? '') ?? 30;
  }

  static Future<void> setCustomDaysInMonth(int value) async {
    await DatabaseHelper.instance.setSetting(_keyCustomDaysInMonth, value.toString());
  }

  // Convenience: resolves the actual divisor-days to use for a given
  // real month, respecting the Default/Custom setting. Does NOT
  // subtract holidays - that's handled separately by the calculator.
  static Future<int> resolveDivisorDays(int realDaysInMonth) async {
    final mode = await getDaysInMonthMode();
    if (mode == 'custom') {
      return await getCustomDaysInMonth();
    }
    return realDaysInMonth;
  }
}