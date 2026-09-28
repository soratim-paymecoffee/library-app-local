import 'package:flutter/material.dart';
import '../../supabase_client.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_snackbar.dart';
import 'onboarding_screen.dart';
import '../../utils/carrier_detector.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _nameController = TextEditingController();
  final _studentIdController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  CarrierInfo? _detectedCarrier;

  static final _emailRegex = RegExp(r'^[\w\-.]+@[\w\-.]+\.[a-zA-Z]{2,}$');

  @override
  void dispose() {
    _nameController.dispose();
    _studentIdController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _signUp() async {
    if (_nameController.text.trim().isEmpty ||
        _studentIdController.text.trim().isEmpty ||
        _phoneController.text.trim().isEmpty ||
        _emailController.text.trim().isEmpty ||
        _passwordController.text.trim().isEmpty ||
        _confirmPasswordController.text.trim().isEmpty) {
      AppSnackbar.showInfo(context, 'Please fill in all required fields');
      return;
    }

    if (!_emailRegex.hasMatch(_emailController.text.trim())) {
      AppSnackbar.showInfo(context, 'Please enter a valid email address');
      return;
    }

    if (_passwordController.text.trim().length < 6) {
      AppSnackbar.showInfo(context, 'Password must be at least 6 characters');
      return;
    }

    if (_passwordController.text.trim() !=
        _confirmPasswordController.text.trim()) {
      AppSnackbar.showInfo(context, 'Passwords do not match');
      return;
    }

    setState(() => _isLoading = true);
    try {
      // Pre-check for duplicate Student ID / Phone before attempting signup,
      // since a failed signup due to a duplicate rolls back the whole
      // transaction and Supabase doesn't expose which field caused it.
      final duplicateCheck = await supabase
          .from('profiles')
          .select('student_id, phone')
          .or(
            'phone.eq.${_phoneController.text.trim()},'
            'student_id.eq.${_studentIdController.text.trim()}',
          )
          .maybeSingle();

      if (duplicateCheck != null) {
        final dupStudentId = duplicateCheck['student_id'];
        final dupPhone = duplicateCheck['phone'];

        if (dupStudentId == _studentIdController.text.trim()) {
          if (mounted) {
            await AppSnackbar.showError(
              context,
              'This Student ID is already registered.',
            );
          }
          setState(() => _isLoading = false);
          return;
        }
        if (dupPhone == _phoneController.text.trim()) {
          if (mounted) {
            await AppSnackbar.showError(
              context,
              'This phone number is already registered.',
            );
          }
          setState(() => _isLoading = false);
          return;
        }
      }

      final response = await supabase.auth.signUp(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
        data: {
          'full_name': _nameController.text.trim(),
          'student_id': _studentIdController.text.trim(),
          'phone': _phoneController.text.trim(),
        },
      );

      if (response.user != null && mounted) {
        await supabase.auth.signOut();

        if (mounted) {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const OnboardingScreen()),
          );
        }

        if (mounted) {
          await AppSnackbar.showSuccess(
            context,
            'Account created! Please log in.',
          );
          if (mounted) Navigator.pop(context);
        }
      }
    } catch (e) {
      debugPrint('SIGNUP ERROR: $e');
      if (mounted) {
        final message = e.toString();
        String friendlyMessage;

        if (message.contains('already registered') ||
            message.contains('user_already_exists')) {
          friendlyMessage = 'This email is already registered.';
        } else {
          friendlyMessage = 'Something went wrong. Please try again.';
        }

        await AppSnackbar.showError(context, friendlyMessage);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.arrow_back),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white,
                  shape: const CircleBorder(),
                ),
              ),
              const SizedBox(height: 16),

              Text(
                'Create Account ✨',
                style: AppText.titleLg.copyWith(fontSize: 26, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Text(
                'Sign up to start borrowing books',
                style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 24),

              Text.rich(
                TextSpan(
                  text: 'Full Name',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: AppColors.textPrimary,
                  ),
                  children: [
                    TextSpan(
                      text: ' *',
                      style: TextStyle(color: AppColors.red),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                maxLength: 100,
                decoration: const InputDecoration(
                  hintText: 'Enter your full name',
                  prefixIcon: Icon(
                    Icons.person_outline,
                    color: AppColors.green,
                  ),
                ),
              ),
              const SizedBox(height: 16),

              Text.rich(
                TextSpan(
                  text: 'Student ID',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: AppColors.textPrimary,
                  ),
                  children: [
                    TextSpan(
                      text: ' *',
                      style: TextStyle(color: AppColors.red),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _studentIdController,
                maxLength: 20,
                decoration: const InputDecoration(
                  hintText: 'Enter your student ID',
                  prefixIcon: Icon(
                    Icons.badge_outlined,
                    color: AppColors.green,
                  ),
                ),
              ),
              const SizedBox(height: 16),

              Text.rich(
                TextSpan(
                  text: 'Phone',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: AppColors.textPrimary,
                  ),
                  children: [
                    TextSpan(
                      text: ' *',
                      style: TextStyle(color: AppColors.red),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                maxLength: 15,
                onChanged: (value) {
                  setState(
                    () => _detectedCarrier = CarrierDetector.detect(value),
                  );
                },
                decoration: InputDecoration(
                  hintText: 'Enter your phone number',
                  prefixIcon: const Icon(
                    Icons.phone_outlined,
                    color: AppColors.green,
                  ),
                  suffixIcon: _detectedCarrier != null
                      ? Padding(
                          padding: const EdgeInsets.all(10),
                          child: SizedBox(
                            width: 38,
                            height: 30,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: Image.asset(
                                _detectedCarrier!.iconAsset,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) =>
                                    const SizedBox.shrink(),
                              ),
                            ),
                          ),
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 16),

              Text.rich(
                TextSpan(
                  text: 'Email',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: AppColors.textPrimary,
                  ),
                  children: [
                    TextSpan(
                      text: ' *',
                      style: TextStyle(color: AppColors.red),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  hintText: 'Enter your email',
                  prefixIcon: Icon(Icons.mail_outline, color: AppColors.green),
                ),
              ),
              const SizedBox(height: 16),

              Text.rich(
                TextSpan(
                  text: 'Password',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: AppColors.textPrimary,
                  ),
                  children: [
                    TextSpan(
                      text: ' *',
                      style: TextStyle(color: AppColors.red),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                decoration: InputDecoration(
                  hintText: 'Create a password',
                  prefixIcon: const Icon(
                    Icons.lock_outline,
                    color: AppColors.green,
                  ),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      color: Colors.grey,
                    ),
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              Row(
                children: [
                  const Icon(
                    Icons.info_outline,
                    size: 16,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Password must be at least 6 characters.',
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              Text.rich(
                TextSpan(
                  text: 'Confirm Password',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: AppColors.textPrimary,
                  ),
                  children: [
                    TextSpan(
                      text: ' *',
                      style: TextStyle(color: AppColors.red),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _confirmPasswordController,
                obscureText: _obscureConfirmPassword,
                decoration: InputDecoration(
                  hintText: 'Re-enter your password',
                  prefixIcon: const Icon(
                    Icons.lock_outline,
                    color: AppColors.green,
                  ),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscureConfirmPassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      color: Colors.grey,
                    ),
                    onPressed: () => setState(
                      () => _obscureConfirmPassword = !_obscureConfirmPassword,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              Row(
                children: [
                  const Icon(
                    Icons.info_outline,
                    size: 16,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Your info is used to identify you when borrowing books.',
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 28),

              SizedBox(
                width: double.infinity,
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : ElevatedButton(
                        onPressed: _signUp,
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                        ),
                        child: const Text(
                          'Create Account',
                          style: TextStyle(fontSize: 16),
                        ),
                      ),
              ),
              const SizedBox(height: 24),

              Row(
                children: [
                  Expanded(child: Divider(color: AppColors.cardBorder)),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      'OR',
                      style: TextStyle(color: AppColors.textTertiary, fontSize: 12),
                    ),
                  ),
                  Expanded(child: Divider(color: AppColors.cardBorder)),
                ],
              ),
              const SizedBox(height: 24),

              Center(
                child: InkWell(
                  borderRadius: BorderRadius.circular(4),
                  onTap: () => Navigator.pop(context),
                  child: RichText(
                    text: const TextSpan(
                      text: 'Already have an account? ',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 14,
                      ),
                      children: [
                        TextSpan(
                          text: 'Sign In',
                          style: TextStyle(
                            color: AppColors.green,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}
