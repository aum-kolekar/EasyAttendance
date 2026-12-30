import '../models/employee.dart';
import '../db/database_helper.dart';
import 'settings_service.dart';

class SalaryResult {
  final Employee employee;
  final int totalDaysInMonth; // real calendar days
  final int divisorDays; // days actually used for the rate divisor (real or custom)
  final int holidayQuota; // configured monthly quota, for a fully employed month
  final int holidayQuotaProrated;
  final int holidayDays;
  final int workingDaysBasis;
  final int employedDays;
  final int preJoiningDays;
  final int absentDays;
  final int extraDaysWorked;
  final double perDayRate;
  final double basePay;
  final double deduction;
  final double advanceDeducted;
  final double manualBonusAdded;
  final double extraDayBonus;
  final double payableSalary;
  final bool isInProgress;
  final int presentDaysSoFar;
  final bool countHolidaysAsWorkingDays; // which mode this result was computed under

  SalaryResult({
    required this.employee,
    required this.totalDaysInMonth,
    required this.divisorDays,
    required this.holidayQuota,
    required this.holidayQuotaProrated,
    required this.holidayDays,
    required this.workingDaysBasis,
    required this.employedDays,
    required this.preJoiningDays,
    required this.absentDays,
    required this.extraDaysWorked,
    required this.perDayRate,
    required this.basePay,
    required this.deduction,
    required this.advanceDeducted,
    required this.manualBonusAdded,
    required this.extraDayBonus,
    required this.payableSalary,
    required this.isInProgress,
    this.presentDaysSoFar = 0,
    required this.countHolidaysAsWorkingDays,
  });
}

class SalaryCalculator {
  static int _calculatePreJoiningDays({
    required String? joiningDate,
    required int year,
    required int month,
    required int totalDays,
  }) {
    if (joiningDate == null) return 0;
    final joined = DateTime.parse(joiningDate);
    final monthStart = DateTime(year, month, 1);
    final monthEnd = DateTime(year, month, totalDays);
    if (!joined.isAfter(monthStart)) return 0;
    if (joined.isAfter(monthEnd)) return totalDays;
    return joined.day - 1;
  }

  static Future<SalaryResult> calculateForEmployee({
    required Employee employee,
    required int year,
    required int month,
  }) async {
    final totalDays = DateTime(year, month + 1, 0).day; // real calendar days
    final today = DateTime.now();
    final isCurrentMonth = year == today.year && month == today.month;
    final isFutureMonth =
        DateTime(year, month, 1).isAfter(DateTime(today.year, today.month, 1));

    final startDate = '$year-${month.toString().padLeft(2, '0')}-01';
    final endDate =
        '$year-${month.toString().padLeft(2, '0')}-${totalDays.toString().padLeft(2, '0')}';

    // Read the current settings.
    final countHolidaysAsWorkingDays = await SettingsService.getCountHolidaysAsWorkingDays();
    final holidaysPerMonth = await SettingsService.getHolidaysPerMonth();
    final divisorDays = await SettingsService.resolveDivisorDays(totalDays);

    final records = await DatabaseHelper.instance.getAttendanceForEmployeeInRange(
      employee.id!,
      startDate,
      endDate,
    );

    // The rate divisor: full days-in-month (real or custom) if holidays
    // are counted as working days, otherwise that minus the configured
    // holiday quota.
    final workingDaysBasis =
        countHolidaysAsWorkingDays ? divisorDays : (divisorDays - holidaysPerMonth);
    final perDayRate = workingDaysBasis > 0 ? employee.monthlySalary / workingDaysBasis : 0.0;

    final preJoiningDays = _calculatePreJoiningDays(
      joiningDate: employee.joiningDate,
      year: year,
      month: month,
      totalDays: totalDays,
    );

    final advances = await DatabaseHelper.instance.getAdvancesForEmployeeInRange(
      employee.id!,
      startDate,
      endDate,
    );
    final advanceTotal = advances.fold<double>(0.0, (sum, a) => sum + a.amount);

    final bonuses = await DatabaseHelper.instance.getBonusesForEmployeeInRange(
      employee.id!,
      startDate,
      endDate,
    );
    final bonusTotal = bonuses.fold<double>(0.0, (sum, b) => sum + b.amount);

    if (isFutureMonth) {
      return SalaryResult(
        employee: employee,
        totalDaysInMonth: totalDays,
        divisorDays: divisorDays,
        holidayQuota: holidaysPerMonth,
        holidayQuotaProrated: 0,
        holidayDays: 0,
        workingDaysBasis: workingDaysBasis,
        employedDays: 0,
        preJoiningDays: preJoiningDays,
        absentDays: 0,
        extraDaysWorked: 0,
        perDayRate: perDayRate,
        basePay: 0,
        deduction: 0,
        advanceDeducted: 0,
        manualBonusAdded: 0,
        extraDayBonus: 0,
        payableSalary: 0,
        isInProgress: true,
        countHolidaysAsWorkingDays: countHolidaysAsWorkingDays,
      );
    }

    if (isCurrentMonth) {
      // ACCRUAL MODEL: only count days that have actually happened and
      // were actually marked. A Holiday day is a paid day off in both
      // settings modes, so it's counted the same way here either way -
      // the toggle only changes how the COMPLETED month's quota/bonus
      // math works, not this running total.
      int presentDaysSoFar = 0;
      int holidayDaysSoFar = 0;
      int absentDaysSoFar = 0;

      for (final record in records) {
        final day = DateTime.parse(record.date).day;
        if (day > today.day) continue;
        if (record.isPresent) presentDaysSoFar++;
        if (record.isHoliday) holidayDaysSoFar++;
        if (record.isAbsent) absentDaysSoFar++;
      }

      final basePay = perDayRate * (presentDaysSoFar + holidayDaysSoFar);
      final payable = basePay - advanceTotal + bonusTotal;

      return SalaryResult(
        employee: employee,
        totalDaysInMonth: totalDays,
        divisorDays: divisorDays,
        holidayQuota: holidaysPerMonth,
        holidayQuotaProrated: 0,
        holidayDays: holidayDaysSoFar,
        workingDaysBasis: workingDaysBasis,
        employedDays: today.day - preJoiningDays.clamp(0, today.day),
        preJoiningDays: preJoiningDays,
        absentDays: absentDaysSoFar,
        extraDaysWorked: 0,
        perDayRate: perDayRate,
        basePay: basePay,
        deduction: 0,
        advanceDeducted: advanceTotal,
        manualBonusAdded: bonusTotal,
        extraDayBonus: 0,
        payableSalary: payable < 0 ? 0 : payable,
        isInProgress: true,
        presentDaysSoFar: presentDaysSoFar,
        countHolidaysAsWorkingDays: countHolidaysAsWorkingDays,
      );
    }

    // COMPLETED PAST MONTH.
    int absentDays = 0;
    int holidayDays = 0;
    for (final record in records) {
      if (record.isAbsent) absentDays++;
      if (record.isHoliday) holidayDays++;
    }

    final employedDays = totalDays - preJoiningDays;

    // When holidays count as working days, there's no quota concept at
    // all - no exclusion, no unused-holiday bonus. Holiday days are
    // simply paid like Present days (already reflected in basePay
    // since the divisor already spans the full month).
    final holidayQuotaProrated = countHolidaysAsWorkingDays
        ? 0
        : (holidaysPerMonth * employedDays) ~/ totalDays;

    final basePay = perDayRate * (employedDays - holidayQuotaProrated);
    final deduction = perDayRate * absentDays;

    final extraDaysWorked = countHolidaysAsWorkingDays
        ? 0
        : (holidayQuotaProrated - holidayDays).clamp(0, holidayQuotaProrated);
    final extraDayBonus = perDayRate * extraDaysWorked;

    final payable = basePay - deduction - advanceTotal + bonusTotal + extraDayBonus;

    return SalaryResult(
      employee: employee,
      totalDaysInMonth: totalDays,
      divisorDays: divisorDays,
      holidayQuota: holidaysPerMonth,
      holidayQuotaProrated: holidayQuotaProrated,
      holidayDays: holidayDays,
      workingDaysBasis: workingDaysBasis,
      employedDays: employedDays,
      preJoiningDays: preJoiningDays,
      absentDays: absentDays,
      extraDaysWorked: extraDaysWorked,
      perDayRate: perDayRate,
      basePay: basePay,
      deduction: deduction,
      advanceDeducted: advanceTotal,
      manualBonusAdded: bonusTotal,
      extraDayBonus: extraDayBonus,
      payableSalary: payable < 0 ? 0 : payable,
      isInProgress: false,
      countHolidaysAsWorkingDays: countHolidaysAsWorkingDays,
    );
  }

  static Future<List<SalaryResult>> calculateForAllEmployees({
    required int year,
    required int month,
  }) async {
    final employees = await DatabaseHelper.instance.getAllEmployees();
    final results = <SalaryResult>[];
    for (final employee in employees) {
      final result = await calculateForEmployee(employee: employee, year: year, month: month);
      results.add(result);
    }
    return results;
  }
}