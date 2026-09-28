import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_theme.dart';

/// ---------------------------------------------------------------------------
/// APP SNACKBAR — centralized feedback dialogs.
///
/// One dialog shell (_showDialog) serves every entry point:
///   • cancelLabel == null → single "OK" button (success / error / notice)
///   • cancelLabel set     → [Cancel] [Confirm] row (logout, destructive acts)
///
/// All colors/fonts come from App* tokens — no inline hex lives here.
/// ---------------------------------------------------------------------------
class AppSnackbar {
  AppSnackbar._();

  // --------------------------------------------------------------------
  // PUBLIC API — identical signatures to before, zero call-site changes.
  // --------------------------------------------------------------------

  static Future<void> showSuccess(BuildContext context, String message) {
    HapticFeedback.mediumImpact();
    return _showDialog(
      context,
      title: 'Success',
      message: message,
      color: AppColors.green,
      bgColor: AppColors.greenLight,
      icon: Icons.check_circle_outline,
    );
  }

  /// Accepts raw exceptions (Supabase AuthException, PostgrestException,
  /// SocketException...) or a pre-built friendly String — see
  /// [_friendlyMessage].
  static Future<void> showError(BuildContext context, Object error) {
    HapticFeedback.heavyImpact();
    return _showDialog(
      context,
      title: 'Something went wrong',
      message: _friendlyMessage(error),
      color: AppColors.red,
      bgColor: AppColors.redLight,
      icon: Icons.error_outline,
    );
  }

  static Future<void> showInfo(BuildContext context, String message) {
    return _showDialog(
      context,
      title: 'Notice',
      message: message,
      color: AppColors.navy,
      bgColor: AppColors.infoLight,
      icon: Icons.info_outline,
    );
  }

  static Future<void> showAutoDismiss(
    BuildContext context,
    String message, {
    String title = 'Notice',
    Color color = AppColors.navy,
    Color bgColor = AppColors.infoLight,
    IconData icon = Icons.info_outline,
    Duration duration = const Duration(seconds: 3),
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) {
        Future.delayed(duration, () {
          if (Navigator.of(ctx).canPop()) Navigator.of(ctx).pop();
        });
        return Dialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 32),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  height: 64,
                  width: 64,
                  decoration: BoxDecoration(
                    color: bgColor,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: color, size: 32),
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.manrope(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.manrope(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  static Future<bool> confirmLogout(BuildContext context) async {
    final result = await _showDialog(
      context,
      title: 'Log Out?',
      message: "You'll need to log in again to access your account.",
      color: AppColors.red,
      bgColor: AppColors.redLight,
      icon: Icons.logout_rounded,
      cancelLabel: 'Cancel',
      confirmLabel: 'Log Out',
    );
    return result ?? false;
  }

  // --------------------------------------------------------------------
  // ERROR TRANSLATION — raw exceptions → short, human sentences.
  //
  // Strings pass through untouched, so call sites that deliberately build
  // their own friendly message (e.g. signup_screen.dart) aren't affected.
  // --------------------------------------------------------------------
  static String _friendlyMessage(Object error) {
    if (error is String) return error;

    final raw = error.toString().toLowerCase();

    // -- Auth --
    if (raw.contains('invalid login credentials') ||
        raw.contains('invalid_credentials')) {
      return 'Invalid email or password. Try again.';
    }
    if (raw.contains('email not confirmed')) {
      return 'Please verify your email before logging in.';
    }
    if (raw.contains('user_already_exists') ||
        raw.contains('already registered')) {
      return 'This email is already registered.';
    }
    if (raw.contains('user not found') || raw.contains('user_not_found')) {
      return 'No account found with that email.';
    }
    if (raw.contains('password should be at least')) {
      return 'That password is too weak. Use at least 6 characters.';
    }
    if (raw.contains('invalid email') ||
        raw.contains('unable to validate email')) {
      return "That email address doesn't look right.";
    }

    // -- Database constraints --
    if (raw.contains('23505') || raw.contains('duplicate key')) {
      return 'That record already exists.'; // e.g. book already reserved
    }
    if (raw.contains('42501') ||
        raw.contains('row-level security') ||
        raw.contains('permission')) {
      return "You don't have permission to do that.";
    }

    // -- Connectivity --
    if (raw.contains('too many requests') || raw.contains('rate limit')) {
      return 'Too many attempts. Please wait a moment and try again.';
    }
    if (raw.contains('socketexception') ||
        raw.contains('failed host lookup') ||
        raw.contains('network')) {
      return 'No internet connection. Please check your network and try again.';
    }
    if (raw.contains('timeout')) {
      return 'The request timed out. Please try again.';
    }

    return 'Something went wrong. Please try again.';
  }

  // ====================================================================
  // PRIVATE — the single dialog shell behind everything above.
  // ====================================================================
  static Future<bool?> _showDialog(
    BuildContext context, {
    required String title,
    required String message,
    required Color color,
    required Color bgColor,
    required IconData icon,
    String confirmLabel = 'OK',
    String? cancelLabel, // null → single OK button; set → Cancel/Confirm row
  }) {
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );

    return showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        // Shape + white background come from dialogTheme in app_theme.dart.
        insetPadding: const EdgeInsets.symmetric(horizontal: 32),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                height: 64,
                width: 64,
                decoration: BoxDecoration(
                  color: bgColor,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color, size: 32),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                textAlign: TextAlign.center,
                style: GoogleFonts.manrope(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              // Overflow armor: a very long error can't blow up the layout.
              Flexible(
                child: SingleChildScrollView(
                  child: Text(
                    message,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.manrope(
                      fontSize: 14,
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              if (cancelLabel == null)
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(ctx),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: color,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: buttonShape,
                    ),
                    child: Text(
                      confirmLabel,
                      style: GoogleFonts.manrope(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: buttonShape,
                        ),
                        child: Text(cancelLabel),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: color,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: buttonShape,
                        ),
                        child: Text(
                          confirmLabel,
                          style: GoogleFonts.manrope(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
