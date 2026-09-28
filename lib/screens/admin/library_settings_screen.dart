import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_snackbar.dart';
import '../../services/settings_service.dart';

class LibrarySettingsScreen extends StatefulWidget {
  const LibrarySettingsScreen({super.key});

  @override
  State<LibrarySettingsScreen> createState() => _LibrarySettingsScreenState();
}

class _LibrarySettingsScreenState extends State<LibrarySettingsScreen> {
  bool _isLoading = true;
  bool _isSaving = false;

  final _loanDaysController = TextEditingController();
  final _renewalDaysController = TextEditingController();
  final _finePerDayController = TextEditingController();
  final _maxBooksController = TextEditingController();
  final _baseCurrencyController = TextEditingController();
  final _exchangeRateController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    setState(() => _isLoading = true);
    try {
      final settings = await SettingsService.fetchAllForAdmin();
      _loanDaysController.text = settings['loan_duration_days'] ?? '7';
      _renewalDaysController.text = settings['renewal_extension_days'] ?? '7';
      _finePerDayController.text = settings['fine_per_day'] ?? '0.5';
      _maxBooksController.text = settings['max_books_per_user'] ?? '3';
      _baseCurrencyController.text = settings['base_currency'] ?? 'USD';
      _exchangeRateController.text =
          settings['exchange_rate_usd_to_khr'] ?? '4000';
    } catch (e) {
      if (mounted) AppSnackbar.showError(context, e);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _saveSettings() async {
    setState(() => _isSaving = true);
    try {
      await SettingsService.updateSetting(
        'loan_duration_days',
        _loanDaysController.text.trim(),
      );
      await SettingsService.updateSetting(
        'renewal_extension_days',
        _renewalDaysController.text.trim(),
      );
      await SettingsService.updateSetting(
        'fine_per_day',
        _finePerDayController.text.trim(),
      );
      await SettingsService.updateSetting(
        'max_books_per_user',
        _maxBooksController.text.trim(),
      );
      await SettingsService.updateSetting(
        'base_currency',
        _baseCurrencyController.text.trim().toUpperCase(),
      );
      await SettingsService.updateSetting(
        'exchange_rate_usd_to_khr',
        _exchangeRateController.text.trim(),
      );

      if (mounted) {
        await AppSnackbar.showSuccess(context, 'Settings updated!');
      }
    } catch (e) {
      if (mounted) AppSnackbar.showError(context, e);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Widget _settingField(
    String label,
    String hint,
    TextEditingController controller,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(hintText: hint),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Library Settings')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Changes apply to new loans going forward.',
                    style: TextStyle(fontSize: 13, color: Colors.grey[600]),
                  ),
                  const SizedBox(height: 20),
                  _settingField(
                    'Loan duration (days)',
                    'e.g. 7',
                    _loanDaysController,
                  ),
                  _settingField(
                    'Renewal extension (days)',
                    'e.g. 7',
                    _renewalDaysController,
                  ),
                  _settingField(
                    'Fine per day (\$)',
                    'e.g. 0.5',
                    _finePerDayController,
                  ),
                  _settingField(
                    'Max books per member',
                    'e.g. 3',
                    _maxBooksController,
                  ),
                  _settingField(
                    '1 USD = ? KHR',
                    'e.g. 4000',
                    _exchangeRateController,
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: _isSaving
                        ? const Center(child: CircularProgressIndicator())
                        : ElevatedButton(
                            onPressed: _saveSettings,
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                            ),
                            child: const Text(
                              'Save Settings',
                              style: TextStyle(fontSize: 16),
                            ),
                          ),
                  ),
                ],
              ),
            ),
    );
  }
}
