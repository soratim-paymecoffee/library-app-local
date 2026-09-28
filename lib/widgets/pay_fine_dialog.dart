import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../services/currency_service.dart';

/// Reusable modal showing a QR code + amount due for paying an overdue fine.
/// Used from both the "My Loans" overdue banner and the Profile "Pay Fine" tile.
class PayFineDialog extends StatelessWidget {
  final double amount;

  const PayFineDialog({super.key, required this.amount});

  static Future<void> show(BuildContext context, double amount) {
    return showDialog<void>(
      context: context,
      builder: (_) => PayFineDialog(amount: amount),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 32),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Pay Fine',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: AppColors.textSecondary),
                  onPressed: () => Navigator.pop(context),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.asset(
                'assets/images/qr.jpg',
                width: 200,
                height: 300,
                fit: BoxFit.fill,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Amount due',
              style: TextStyle(fontSize: 12, color: Colors.grey[600]),
            ),
            const SizedBox(height: 4),
            FutureBuilder<String>(
              future: CurrencyService.formatPrice(amount),
              builder: (context, snapshot) {
                return Text(
                  snapshot.data ?? '...',
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: AppColors.red,
                  ),
                );
              },
            ),
            const SizedBox(height: 14),
            Text(
              'Scan the QR code to pay, then show your receipt to the librarian.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                color: Colors.grey[600],
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}