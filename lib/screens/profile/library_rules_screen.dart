import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../services/settings_service.dart';

class LibraryRulesScreen extends StatefulWidget {
  const LibraryRulesScreen({super.key});

  @override
  State<LibraryRulesScreen> createState() => _LibraryRulesScreenState();
}

class _LibraryRulesScreenState extends State<LibraryRulesScreen> {
  bool _isLoading = true;
  int _maxBooks = 3;
  int _loanDays = 7;
  int _renewalDays = 7;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final maxBooks = await SettingsService.maxBooksPerUser();
    final loanDays = await SettingsService.loanDurationDays();
    final renewalDays = await SettingsService.renewalExtensionDays();
    if (mounted) {
      setState(() {
        _maxBooks = maxBooks;
        _loanDays = loanDays;
        _renewalDays = renewalDays;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final rules = [
      _Rule(
        icon: Icons.menu_book_rounded,
        title: 'Borrowing limit',
        description: 'You can borrow up to $_maxBooks books at a time.',
      ),
      _Rule(
        icon: Icons.calendar_today_outlined,
        title: 'Loan period',
        description: 'Each book can be kept for $_loanDays days from the day you borrow it.',
      ),
      _Rule(
        icon: Icons.refresh_rounded,
        title: 'Renewal',
        description:
            'You may renew a book once, for $_renewalDays extra days, but only when it\'s due within 2 days. After renewal, it must be returned on time.',
      ),
      _Rule(
        icon: Icons.warning_amber_rounded,
        title: 'Overdue books',
        description: 'Books not returned by the due date are marked overdue. Please return them as soon as possible.',
      ),
      _Rule(
        icon: Icons.attach_money_rounded,
        title: 'Lost or damaged books',
        description: 'If a book is lost or damaged, you may be asked to cover its replacement cost.',
      ),
      _Rule(
        icon: Icons.favorite_outline_rounded,
        title: 'Take care of books',
        description: 'Please handle borrowed books with care so others can enjoy them too.',
      ),
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Library Rules')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  'A few simple guidelines to keep borrowing fair for everyone.',
                  style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                ),
                const SizedBox(height: 20),
                ...rules.map((rule) => _RuleCard(rule: rule)),
              ],
            ),
    );
  }
}

class _Rule {
  final IconData icon;
  final String title;
  final String description;

  _Rule({required this.icon, required this.title, required this.description});
}

class _RuleCard extends StatelessWidget {
  final _Rule rule;

  const _RuleCard({required this.rule});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 40,
              width: 40,
              decoration: BoxDecoration(
                color: AppColors.greenLight,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(rule.icon, color: AppColors.green, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(rule.title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(rule.description, style: TextStyle(fontSize: 12.5, color: Colors.grey[600], height: 1.4)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}