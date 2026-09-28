import '../supabase_client.dart';
import 'settings_service.dart';
import 'service_exception.dart';

class CurrencyService {
  static Future<String> baseCurrency() async => 'USD';

  static Future<double> exchangeRate() async {
    try {
      final settings = await SettingsService.fetchAllForAdmin();
      final rate =
          double.tryParse(settings['exchange_rate_usd_to_khr'] ?? '4000') ??
          4000;
      return rate > 0 ? rate : 4000;
    } catch (e) {
      throw ServiceException('Failed to load exchange rate.', cause: e);
    }
  }

  static Future<String?> getUserPreferredCurrency() async {
    try {
      final userId = supabase.auth.currentUser?.id;
      if (userId == null) return null;
      final data = await supabase
          .from('profiles')
          .select('preferred_currency')
          .eq('id', userId)
          .single();
      return data['preferred_currency'];
    } catch (e) {
      throw ServiceException('Failed to load currency preference.', cause: e);
    }
  }

  static Future<void> setUserPreferredCurrency(String currency) async {
    try {
      final userId = supabase.auth.currentUser?.id;
      if (userId == null) {
        throw const ServiceException('Not logged in.');
      }
      await supabase
          .from('profiles')
          .update({'preferred_currency': currency})
          .eq('id', userId);
    } catch (e) {
      throw ServiceException('Failed to save currency preference.', cause: e);
    }
  }

  /// Converts [amount] from [from] currency to [to] currency using [rate]
  /// (1 USD = [rate] KHR). Pure function — no I/O — so it's directly unit
  /// testable.
  static double convert(
    double amount, {
    required String from,
    required String to,
    required double rate,
  }) {
    if (from == to) return amount;
    if (rate <= 0) {
      return amount; // bad rate — don't blow up, just skip conversion
    }
    if (from == 'USD' && to == 'KHR') return amount * rate;
    if (from == 'KHR' && to == 'USD') return amount / rate;
    return amount;
  }

  /// Formats [amount] (already in [currencyCode]) as a display string, e.g.
  /// "$5.00", "-$5.00", or "20,000 ៛". Pure function — no I/O.
  static String formatAmount(double amount, String currencyCode) {
    final sign = amount < 0 ? '-' : '';
    final absAmount = amount.abs();
    if (currencyCode == 'KHR') {
      return '$sign${absAmount.toStringAsFixed(0)} ៛';
    }
    return '$sign\$${absAmount.toStringAsFixed(2)}';
  }

  /// Converts a price (stored in base currency) to the user's preferred
  /// currency and formats it as a display string, e.g. "$5.00" or "20,000 ៛"
  static Future<String> formatPrice(double price) async {
    try {
      final base = await baseCurrency();
      final preferred = await getUserPreferredCurrency() ?? base;
      final rate = await exchangeRate();

      final displayValue = convert(
        price,
        from: base,
        to: preferred,
        rate: rate,
      );
      return formatAmount(displayValue, preferred);
    } catch (e) {
      // Fallback: show raw USD so the UI never breaks
      return formatAmount(price, 'USD');
    }
  }
}
