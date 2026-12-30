import 'package:flutter/material.dart';
import '../services/settings_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _isLoading = true;
  bool _countHolidaysAsWorkingDays = false;
  int _holidaysPerMonth = 4;
  String _daysInMonthMode = 'default';
  int _customDaysInMonth = 30;

  late TextEditingController _holidaysController;
  late TextEditingController _customDaysController;

  @override
  void initState() {
    super.initState();
    _holidaysController = TextEditingController();
    _customDaysController = TextEditingController();
    _loadSettings();
  }

  @override
  void dispose() {
    _holidaysController.dispose();
    _customDaysController.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    final countHolidays = await SettingsService.getCountHolidaysAsWorkingDays();
    final holidaysPerMonth = await SettingsService.getHolidaysPerMonth();
    final mode = await SettingsService.getDaysInMonthMode();
    final customDays = await SettingsService.getCustomDaysInMonth();

    setState(() {
      _countHolidaysAsWorkingDays = countHolidays;
      _holidaysPerMonth = holidaysPerMonth;
      _daysInMonthMode = mode;
      _customDaysInMonth = customDays;
      _holidaysController.text = holidaysPerMonth.toString();
      _customDaysController.text = customDays.toString();
      _isLoading = false;
    });
  }

  Future<void> _saveAll() async {
    final holidays = int.tryParse(_holidaysController.text.trim());
    final customDays = int.tryParse(_customDaysController.text.trim());

    if (holidays == null || holidays < 0 || holidays > 31) {
      _showError('Enter a valid number of holidays (0-31)');
      return;
    }
    if (_daysInMonthMode == 'custom' && (customDays == null || customDays < 1 || customDays > 62)) {
      _showError('Enter a valid custom number of days (1-62)');
      return;
    }

    await SettingsService.setCountHolidaysAsWorkingDays(_countHolidaysAsWorkingDays);
    await SettingsService.setHolidaysPerMonth(holidays);
    await SettingsService.setDaysInMonthMode(_daysInMonthMode);
    if (customDays != null) {
      await SettingsService.setCustomDaysInMonth(customDays);
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Settings saved')),
      );
      Navigator.pop(context);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Salary Settings', style: TextStyle(fontSize: 20)),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // --- Count Holidays toggle ---
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Count Holidays as Working Days',
                                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                                ),
                              ),
                              Switch(
                                value: _countHolidaysAsWorkingDays,
                                onChanged: (value) =>
                                    setState(() => _countHolidaysAsWorkingDays = value),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _countHolidaysAsWorkingDays
                                ? 'ON: Salary is simply divided by the total days in the '
                                  'month. Holidays are tracked but have no effect on pay.'
                                : 'OFF: Holidays are excluded from the pay divisor (see '
                                  'the holiday quota below), and any unused holiday days '
                                  'are automatically paid as a bonus at month end.',
                            style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // --- Holidays per month (always visible) ---
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Holidays Per Month',
                            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'The maximum number of holiday days an employee can mark '
                            'in a month. This limit always applies, regardless of the '
                            'toggle above.',
                            style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _holidaysController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Holidays per month',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // --- Days in month mode ---
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Days in Month for Salary Calculation',
                            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'This only affects the pay-rate calculation. The attendance '
                            'calendar always uses the real number of days in each month.',
                            style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
                          ),
                          const SizedBox(height: 12),
                          RadioListTile<String>(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Default (actual days in month)'),
                            subtitle: const Text('28-31 depending on the month, as usual'),
                            value: 'default',
                            groupValue: _daysInMonthMode,
                            onChanged: (value) => setState(() => _daysInMonthMode = value!),
                          ),
                          RadioListTile<String>(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Custom (fixed number every month)'),
                            subtitle: const Text('e.g. always treat every month as 30 days'),
                            value: 'custom',
                            groupValue: _daysInMonthMode,
                            onChanged: (value) => setState(() => _daysInMonthMode = value!),
                          ),
                          if (_daysInMonthMode == 'custom') ...[
                            const SizedBox(height: 8),
                            TextField(
                              controller: _customDaysController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Days to use every month',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),
                  SizedBox(
                    height: 52,
                    child: ElevatedButton(
                      onPressed: _saveAll,
                      child: const Text('Save Settings', style: TextStyle(fontSize: 17)),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}