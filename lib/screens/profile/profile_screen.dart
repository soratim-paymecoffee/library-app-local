import 'package:flutter/material.dart';
import '../../supabase_client.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_snackbar.dart';
import '../../utils/constants.dart';
import 'library_rules_screen.dart';
import '../admin/library_settings_screen.dart';
import '../../services/currency_service.dart';
import '../../services/settings_service.dart';
import '../../widgets/pay_fine_dialog.dart';
import '../../utils/carrier_detector.dart';
import '../../utils/fine_calculator.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Map<String, dynamic>? _profile;
  bool _isLoading = true;
  String _preferredCurrency = 'USD';
  int _borrowedBooksCount = 0;
  double _totalFineDue = 0;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    setState(() => _isLoading = true);
    try {
      final userId = supabase.auth.currentUser?.id;
      if (userId == null) {
        if (mounted) setState(() => _isLoading = false);
        return;
      }
      final data = await supabase
          .from('profiles')
          .select('full_name, student_id, phone, email, role, major')
          .eq('id', userId)
          .single();
      final currency = await CurrencyService.getUserPreferredCurrency();

      final loans = await supabase
          .from('loans')
          .select('id, status, due_date, fine_paid, books(price)')
          .eq('user_id', userId)
          .inFilter('status', [
            'borrowed',
            'pending_return',
            'lost',
            'damaged',
          ]);

      final finePerDay = await SettingsService.finePerDay();
      final now = DateTime.now();
      double totalFineDue = 0;
      int borrowedCount = 0;
      for (final loan in loans) {
        final status = loan['status'];
        if (status == 'borrowed' || status == 'pending_return') {
          borrowedCount++;
        }
        if (loan['fine_paid'] == true) continue;
        final price = (loan['books']?['price'] as num?)?.toDouble();

        if (status == 'lost' || status == 'damaged') {
          // Full replacement cost is due, regardless of due date.
          totalFineDue += FineCalculator.forLostOrDamaged(
            replacementPrice: price,
          );
          continue;
        }

        final dueDate = DateTime.parse(loan['due_date']).toLocal();
        totalFineDue += FineCalculator.calculate(
          dueDate: dueDate,
          finePerDay: finePerDay,
          replacementPrice: price,
          asOf: now,
        );
      }

      if (mounted) {
        setState(() {
          _preferredCurrency = currency ?? 'USD';
          _profile = data;
          _borrowedBooksCount = borrowedCount;
          _totalFineDue = totalFineDue;
        });
      }
    } catch (e) {
      if (mounted) AppSnackbar.showError(context, e);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _editProfile() async {
    final isAdmin = _profile?['role'] == 'admin';
    final nameController = TextEditingController(text: _profile?['full_name']);
    final phoneController = TextEditingController(text: _profile?['phone']);
    String? selectedMajor = _profile?['major'];

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Edit Profile'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Full Name',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: nameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    hintText: 'Enter your full name',
                    prefixIcon: Icon(
                      Icons.person_outline,
                      color: AppColors.green,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Phone Number',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    hintText: 'Enter your phone number',
                    prefixIcon: Icon(
                      Icons.phone_outlined,
                      color: AppColors.green,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (!isAdmin) ...[
                  const Text(
                    'Major (optional)',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Used to recommend books relevant to your studies.',
                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                  ),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    initialValue: selectedMajor,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      prefixIcon: Icon(
                        Icons.school_outlined,
                        color: AppColors.green,
                      ),
                      hintText: 'Select your major',
                    ),
                    items: AppConstants.majors
                        .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                        .toList(),
                    onChanged: (value) {
                      setDialogState(() => selectedMajor = value);
                    },
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (nameController.text.trim().isEmpty) {
                  AppSnackbar.showInfo(ctx, 'Name cannot be empty');
                  return;
                }

                try {
                  final userId = supabase.auth.currentUser?.id;
                  if (userId == null) {
                    if (ctx.mounted) AppSnackbar.showError(ctx, 'Session expired. Please log in again.');
                    return;
                  }
                  await supabase
                      .from('profiles')
                      .update({
                        'full_name': nameController.text.trim(),
                        'phone': phoneController.text.trim(),
                        'major': selectedMajor,
                      })
                      .eq('id', userId);

                  if (ctx.mounted) Navigator.pop(ctx, true);
                } catch (e) {
                  if (ctx.mounted) AppSnackbar.showError(ctx, e);
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (result == true) {
      _loadProfile();
      if (mounted) AppSnackbar.showSuccess(context, 'Profile updated!');
    }
  }

  Future<void> _logout() async {
    final confirmed = await AppSnackbar.confirmLogout(context);
    if (confirmed) {
      await supabase.auth.signOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final profile = _profile ?? {};
    final isAdmin = profile['role'] == 'admin';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            onPressed: _editProfile,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(
            child: Column(
              children: [
                CircleAvatar(
                  radius: 44,
                  backgroundColor: AppColors.greenLight,
                  child: Icon(
                    isAdmin ? Icons.admin_panel_settings : Icons.person,
                    size: 44,
                    color: AppColors.green,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  profile['full_name'] ?? '',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (isAdmin)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Chip(
                      label: const Text(
                        'Admin',
                        style: TextStyle(fontSize: 11, color: Colors.white),
                      ),
                      backgroundColor: AppColors.navy,
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!isAdmin) ...[
                    _InfoRow(
                      icon: Icons.badge_outlined,
                      label: 'Student ID',
                      value: profile['student_id'] ?? '-',
                    ),
                    const Divider(height: 20),
                    _InfoRow(
                      icon: Icons.school_outlined,
                      label: 'Major',
                      value: profile['major'],
                      placeholder:
                          'Not set — add it to get book recommendations',
                    ),
                    const Divider(height: 20),
                    _InfoRow(
                      icon: Icons.book_outlined,
                      label: 'Books Borrowed',
                      value: '$_borrowedBooksCount',
                    ),
                    const Divider(height: 20),
                  ],
                  _InfoRow(
                    icon: Icons.mail_outline,
                    label: 'Email',
                    value: profile['email'] ?? '-',
                  ),
                  const Divider(height: 20),
                  Builder(
                    builder: (context) {
                      final phone = profile['phone'] as String?;
                      final carrier = phone != null
                          ? CarrierDetector.detect(phone)
                          : null;
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: _InfoRow(
                              icon: Icons.phone_outlined,
                              label: 'Phone',
                              value: phone,
                              placeholder: 'Phone number empty',
                            ),
                          ),
                          if (carrier != null)
                            Padding(
                              padding: const EdgeInsets.only(left: 8),
                              child: SizedBox(
                                width: 54,
                                height: 38,
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(5),
                                  child: Image.asset(
                                    carrier.iconAsset,
                                    fit: BoxFit.cover,
                                    errorBuilder:
                                        (context, error, stackTrace) =>
                                            const SizedBox.shrink(),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          if (!isAdmin)
            Card(
              child: ListTile(
                leading: Icon(
                  Icons.qr_code_rounded,
                  color: _totalFineDue > 0 ? AppColors.red : AppColors.navy,
                ),
                title: const Text(
                  'Pay Fine',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: _totalFineDue > 0
                    ? FutureBuilder<String>(
                        future: CurrencyService.formatPrice(_totalFineDue),
                        builder: (context, snapshot) => Text(
                          'Total due: ${snapshot.data ?? '...'}',
                          style: const TextStyle(
                            color: AppColors.red,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      )
                    : const Text('No outstanding fines'),
                trailing: _totalFineDue > 0
                    ? const Icon(Icons.chevron_right, size: 20)
                    : null,
                onTap: _totalFineDue > 0
                    ? () => PayFineDialog.show(context, _totalFineDue)
                    : null,
              ),
            ),

          Card(
            child: ListTile(
              leading: const Icon(
                Icons.rule_folder_outlined,
                color: AppColors.navy,
              ),
              title: const Text(
                'Library Rules',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              trailing: const Icon(Icons.chevron_right, size: 20),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const LibraryRulesScreen()),
                );
              },
            ),
          ),

          Card(
            child: ListTile(
              leading: const Icon(
                Icons.attach_money_rounded,
                color: AppColors.navy,
              ),
              title: const Text(
                'Preferred Currency',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                _preferredCurrency == 'USD' ? 'USD (\$)' : 'KHR (៛)',
              ),
              trailing: DropdownButton<String>(
                value: _preferredCurrency,
                underline: const SizedBox(),
                items: const [
                  DropdownMenuItem(value: 'USD', child: Text('USD')),
                  DropdownMenuItem(value: 'KHR', child: Text('KHR')),
                ],
                onChanged: (value) async {
                  if (value == null) return;
                  await CurrencyService.setUserPreferredCurrency(value);
                  setState(() => _preferredCurrency = value);
                },
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (isAdmin) ...[
            const SizedBox(height: 10),
            Card(
              child: ListTile(
                leading: const Icon(Icons.tune_rounded, color: AppColors.navy),
                title: const Text(
                  'Library Settings',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                trailing: const Icon(Icons.chevron_right, size: 20),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const LibrarySettingsScreen(),
                    ),
                  );
                },
              ),
            ),
          ],
          const SizedBox(height: 24),

          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _logout,
              icon: const Icon(Icons.logout, color: AppColors.red),
              label: const Text(
                'Log Out',
                style: TextStyle(color: AppColors.red),
              ),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                side: const BorderSide(color: AppColors.red),
              ),
            ),
          ),
          const SizedBox(height: 32),
          Center(
            child: Text(
              'Version 1.0.8',
              style: TextStyle(color: AppColors.textTertiary, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? value;
  final String placeholder;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.placeholder = '-',
  });

  @override
  Widget build(BuildContext context) {
    final hasValue = value != null && value!.trim().isNotEmpty;

    return Row(
      children: [
        Icon(icon, size: 20, color: AppColors.textSecondary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              Text(
                hasValue ? value! : placeholder,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: hasValue ? FontWeight.w500 : FontWeight.normal,
                  color: hasValue ? AppColors.textPrimary : Colors.grey[400],
                  fontStyle: hasValue ? FontStyle.normal : FontStyle.italic,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
