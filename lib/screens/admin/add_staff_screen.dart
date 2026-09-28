import 'package:flutter/material.dart';
import '../../utils/carrier_detector.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_snackbar.dart';
import '../../services/admin_user_service.dart';
import '../../services/service_exception.dart';
import '../../supabase_client.dart';

class AddStaffScreen extends StatefulWidget {
  const AddStaffScreen({super.key});

  @override
  State<AddStaffScreen> createState() => _AddStaffScreenState();
}

class _AddStaffScreenState extends State<AddStaffScreen> {
  final _nameController = TextEditingController();
  final _studentIdController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  String _role = 'member';
  bool _isSaving = false;
  bool _obscurePassword = true;
  CarrierInfo? _detectedCarrier;

  Future<void> _createAccount() async {
    if (_nameController.text.trim().isEmpty ||
        _phoneController.text.trim().isEmpty ||
        _emailController.text.trim().isEmpty ||
        _passwordController.text.trim().isEmpty ||
        (_role == 'member' && _studentIdController.text.trim().isEmpty)) {
      AppSnackbar.showInfo(context, 'Please fill in all required fields');
      return;
    }

    if (_passwordController.text.trim().length < 6) {
      AppSnackbar.showInfo(context, 'Password must be at least 6 characters');
      return;
    }

    setState(() => _isSaving = true);
    try {
      // Pre-check for duplicates before attempting signup, since a failed
      // signup due to a duplicate rolls back the whole transaction and
      // Supabase doesn't expose which field caused it.
      final duplicateCheck = await supabase
          .from('profiles')
          .select('student_id, phone')
          .or(
            'phone.eq.${_phoneController.text.trim()}'
            '${_role == 'member' ? ',student_id.eq.${_studentIdController.text.trim()}' : ''}',
          )
          .maybeSingle();

      if (duplicateCheck != null) {
        final dupStudentId = duplicateCheck['student_id'];
        final dupPhone = duplicateCheck['phone'];

        if (_role == 'member' &&
            dupStudentId == _studentIdController.text.trim()) {
          if (mounted) {
            await AppSnackbar.showError(
              context,
              'This Student ID is already registered.',
            );
          }
          setState(() => _isSaving = false);
          return;
        }
        if (dupPhone == _phoneController.text.trim()) {
          if (mounted) {
            await AppSnackbar.showError(
              context,
              'This phone number is already registered.',
            );
          }
          setState(() => _isSaving = false);
          return;
        }
      }

      await AdminUserService.createUser(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
        fullName: _nameController.text.trim(),
        phone: _phoneController.text.trim(),
        role: _role,
        studentId: _role == 'member' ? _studentIdController.text.trim() : null,
      );

      if (mounted) {
        await AppSnackbar.showSuccess(
          context,
          'Account created for ${_nameController.text.trim()}. '
          'Share the email and password with them directly.',
        );
        if (mounted) Navigator.pop(context, true);
      }
    } catch (e) {
      debugPrint(
        'ADD STAFF EMAIL ERROR: $e | CAUSE: ${e is ServiceException ? e.cause : 'n/a'}',
      );
      if (mounted) {
        final message = e is ServiceException
            ? '${e.message} ${e.cause?.toString() ?? ''}'
            : e.toString();
        if (message.contains('already registered') ||
            message.contains('user_already_exists')) {
          await AppSnackbar.showError(
            context,
            'This email is already registered.',
          );
        } else {
          await AppSnackbar.showError(
            context,
            'Something went wrong. Please try again.',
          );
        }
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    String? hint,
    TextInputType? keyboardType,
    bool obscure = false,
    Widget? suffix,
    bool required = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              text: label,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
                color: AppColors.textPrimary,
              ),
              children: required
                  ? [
                      const TextSpan(
                        text: ' *',
                        style: TextStyle(color: AppColors.red),
                      ),
                    ]
                  : [],
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: controller,
            obscureText: obscure,
            keyboardType: keyboardType,
            decoration: InputDecoration(hintText: hint, suffixIcon: suffix),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Add Staff / Member')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFE8ECF3),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.info_outline,
                    size: 18,
                    color: AppColors.navy,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'This creates a login for someone who isn\'t a student. Share the email and password with them directly.',
                      style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            _field(
              'Full Name',
              _nameController,
              hint: 'Sok Dara',
              required: true,
            ),

            const Text(
              'Role',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
            const SizedBox(height: 6),
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _role,
                  isExpanded: true,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  items: const [
                    DropdownMenuItem(
                      value: 'member',
                      child: Text('Member (Student)'),
                    ),
                    DropdownMenuItem(value: 'staff', child: Text('Staff')),
                  ],
                  onChanged: (value) =>
                      setState(() => _role = value ?? 'member'),
                ),
              ),
            ),
            const SizedBox(height: 16),

            if (_role == 'member')
              _field(
                'Student ID',
                _studentIdController,
                hint: '0022578',
                required: true,
              ),

            _field(
              'Email',
              _emailController,
              hint: 'sokdara@library.edu',
              keyboardType: TextInputType.emailAddress,
              required: true,
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      text: 'Phone',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                        color: AppColors.textPrimary,
                      ),
                      children: [
                        const TextSpan(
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
                    onChanged: (value) => setState(
                      () => _detectedCarrier = CarrierDetector.detect(value),
                    ),
                    decoration: InputDecoration(
                      hintText: '012 345 678',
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
                                    errorBuilder:
                                        (context, error, stackTrace) =>
                                            const SizedBox.shrink(),
                                  ),
                                ),
                              ),
                            )
                          : null,
                    ),
                  ),
                ],
              ),
            ),

            _field(
              'Password',
              _passwordController,
              hint: 'At least 6 characters',
              obscure: _obscurePassword,
              required: true,
              suffix: IconButton(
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

            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: _isSaving
                  ? const Center(child: CircularProgressIndicator())
                  : ElevatedButton(
                      onPressed: _createAccount,
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      child: const Text(
                        'Create Account',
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
