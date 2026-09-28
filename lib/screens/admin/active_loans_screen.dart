import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../supabase_client.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_snackbar.dart';
import '../../widgets/book_cover.dart';
import '../../widgets/shimmer_loading.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/pill_badge.dart';
import '../../utils/date_utils.dart';
import '../../services/book_service.dart';
import '../../services/settings_service.dart';
import '../../services/currency_service.dart';
import '../../utils/fine_calculator.dart';
import '../../models/loan.dart';

class ActiveLoansScreen extends StatefulWidget {
  final bool overdueOnly;
  const ActiveLoansScreen({super.key, this.overdueOnly = false});

  @override
  State<ActiveLoansScreen> createState() => _ActiveLoansScreenState();
}

class _ActiveLoansScreenState extends State<ActiveLoansScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isApprovingRenewal = false;
  List<Loan> _loans = [];
  bool _isLoading = true;
  final _searchController = TextEditingController();
  List<Loan> _filteredLoans = [];
  String _sortBy = 'due_soonest'; // due_soonest, most_overdue, name_az

  double _finePerDay = 0.5;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _fetchLoans();
    _loadFineRate();
    _searchController.addListener(_filterLoans);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _applySort() {
    setState(() {
      switch (_sortBy) {
        case 'due_soonest':
          _filteredLoans.sort(
            (a, b) => (a.dueDate ?? DateTime(0))
                .compareTo(b.dueDate ?? DateTime(0)),
          );
          break;
        case 'most_overdue':
          // Oldest due date first = most days overdue at the top
          _filteredLoans.sort((a, b) {
            final aDue = a.dueDate ?? DateTime(0);
            final bDue = b.dueDate ?? DateTime(0);
            final now = DateTime.now();
            final aOverdue = now.difference(aDue).inDays;
            final bOverdue = now.difference(bDue).inDays;
            return bOverdue.compareTo(aOverdue); // most overdue first
          });
          break;
        case 'name_az':
          _filteredLoans.sort((a, b) {
            final nameA = (a.userFullName ?? '').toLowerCase();
            final nameB = (b.userFullName ?? '').toLowerCase();
            return nameA.compareTo(nameB);
          });
          break;
      }
    });
  }

  Future<void> _loadFineRate() async {
    final rate = await SettingsService.finePerDay();
    if (mounted) setState(() => _finePerDay = rate);
  }

  Future<void> _reportLostOrDamaged(
    Loan loan,
    String reason,
  ) async {
    final price = loan.bookPrice ?? 0;
    final borrowerName = loan.userFullName ?? 'this student';

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Mark as ${reason == 'lost' ? 'Lost' : 'Damaged'}?'),
        content: Text(
          'This will close $borrowerName\'s loan for "${loan.bookTitle ?? 'Unknown Book'}" and remove one copy from circulation.'
          '${price > 0 ? '\n\nReplacement cost: \$${price.toStringAsFixed(2)}' : ''}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Confirm', style: TextStyle(color: AppColors.red)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await BookService.markLostOrDamaged(
        loanId: loan.id,
        bookId: loan.bookId ?? '',
        currentTotalCopies: loan.bookTotalCopies ?? 1,
        reason: reason,
      );
      if (mounted) {
        await AppSnackbar.showSuccess(
          context,
          'Marked as $reason. Copy removed from circulation.',
        );
        _fetchLoans();
      }
    } catch (e) {
      debugPrint('ERROR IN _reportLostOrDamaged: ' + e.toString());
      if (mounted) AppSnackbar.showError(context, e);
    }
  }

  void _showLostDamagedMenu(Loan loan) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Report an issue',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
              ListTile(
                leading: const Icon(
                  Icons.help_outline_rounded,
                  color: Colors.orange,
                ),
                title: const Text('Report as Lost'),
                onTap: () {
                  Navigator.pop(ctx);
                  _reportLostOrDamaged(loan, 'lost');
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.broken_image_outlined,
                  color: AppColors.red,
                ),
                title: const Text('Report as Damaged'),
                onTap: () {
                  Navigator.pop(ctx);
                  _reportLostOrDamaged(loan, 'damaged');
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  void _filterLoans() {
    final query = _searchController.text.trim().toLowerCase();
    final now = DateTime.now();

    setState(() {
      _filteredLoans = _loans.where((loan) {
        if (widget.overdueOnly) {
          final dueDate = loan.dueDate;
          if (dueDate == null || !dueDate.isBefore(now)) return false;
        }
        if (query.isEmpty) return true;

        final name = (loan.userFullName ?? '').toLowerCase();
        final id = (loan.userStudentId ?? '').toLowerCase();
        final title = (loan.bookTitle ?? 'Unknown Book').toLowerCase();
        return name.contains(query) ||
            id.contains(query) ||
            title.contains(query);
      }).toList();
    });
    _applySort();
  }

  Future<void> _fetchLoans() async {
    setState(() => _isLoading = true);
    try {
      final data = await supabase
          .from('loans')
          .select(
            'id, due_date, borrow_date, purpose, status, book_id, user_id, fine_paid, renewed, renewal_requested, books(title, cover_url, price, total_copies), profiles(full_name, student_id, phone, email)',
          )
          .inFilter('status', ['borrowed', 'pending_return', 'lost', 'damaged'])
          .order('due_date');

      setState(() => _loans = data.map((e) => Loan.fromMap(e)).toList());
      _filterLoans();
    } catch (e) {
      if (mounted) AppSnackbar.showError(context, e);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  List<Loan> get _pendingReturnLoans =>
      _loans.where((l) => l.isPendingReturn).toList();

  List<Loan> get _renewalRequestLoans => _loans
      .where((l) => l.status == 'borrowed' && l.renewalRequested)
      .toList();

  Future<void> _approveRenewal(Loan loan) async {
    if (_isApprovingRenewal) return;
    setState(() => _isApprovingRenewal = true);
    try {
      final currentDueDate = loan.dueDate ?? DateTime.now();
      debugPrint('CALLING BookService.approveRenewal');
      debugPrint('ABOUT TO AWAIT BookService.approveRenewal');
      final newDueDate = await BookService.approveRenewal(
        loan.id,
        currentDueDate,
      );
      if (mounted) {
        // Switch to the Renewals tab (index 1) before showing the message
        _tabController.animateTo(1);
        await AppSnackbar.showSuccess(
          context,
          'Renewal approved. New due date: ${AppDateUtils.formatDate(newDueDate)}.',
        );
        _fetchLoans();
      }
    } catch (e) {
      debugPrint('ERROR IN _approveRenewal: ' + e.toString());
      if (mounted) AppSnackbar.showError(context, e);
    } finally {
      if (mounted) setState(() => _isApprovingRenewal = false);
    }
  }

  Future<void> _denyRenewal(Loan loan) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Deny Renewal?'),
        content: const Text(
          'The due date will stay the same. The student can request again later.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Deny', style: TextStyle(color: AppColors.red)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await BookService.denyRenewal(loan.id);
      if (mounted) {
        await AppSnackbar.showSuccess(context, 'Renewal request denied.');
        _fetchLoans();
      }
    } catch (e) {
      debugPrint('ERROR IN _denyRenewal: ' + e.toString());
      if (mounted) AppSnackbar.showError(context, e);
    }
  }

  Future<void> _confirmReturn(Loan loan) async {
    try {
      await BookService.confirmReturn(loan.id);
      if (mounted) {
        await AppSnackbar.showSuccess(
          context,
          'Return confirmed! Book is back in circulation.',
        );
        _fetchLoans();
      }
    } catch (e) {
      debugPrint('ERROR IN _confirmReturn: ' + e.toString());
      if (mounted) AppSnackbar.showError(context, e);
    }
  }

  Future<void> _markFinePaid(Loan loan) async {
    try {
      await BookService.markFinePaid(loan.id);
      if (mounted) {
        await AppSnackbar.showSuccess(context, 'Fine marked as paid.');
        _fetchLoans();
      }
    } catch (e) {
      debugPrint('ERROR IN _markFinePaid: ' + e.toString());
      if (mounted) AppSnackbar.showError(context, e);
    }
  }

  double _calculateFine(DateTime dueDate, double price) {
    return FineCalculator.calculate(
      dueDate: dueDate,
      finePerDay: _finePerDay,
      replacementPrice: price,
    );
  }

  Future<void> _emailStudent(String email, String bookTitle) async {
    final uri = Uri(
      scheme: 'mailto',
      path: email,
      query: 'subject=${Uri.encodeComponent('Regarding: $bookTitle')}',
    );
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else if (mounted) {
      AppSnackbar.showInfo(context, 'Could not open email app');
    }
  }

  void _showSortOptions() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Sort by',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
              _sortTile(
                'due_soonest',
                'Due soonest first',
                Icons.schedule_rounded,
              ),
              _sortTile(
                'most_overdue',
                'Most overdue first',
                Icons.warning_amber_rounded,
              ),
              _sortTile(
                'name_az',
                'Student name (A-Z)',
                Icons.sort_by_alpha_rounded,
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  Widget _sortTile(String value, String label, IconData icon) {
    return ListTile(
      leading: Icon(icon, color: AppColors.navy),
      title: Text(label),
      trailing: _sortBy == value
          ? const Icon(Icons.check, color: AppColors.green)
          : null,
      onTap: () {
        setState(() => _sortBy = value);
        _applySort();
        Navigator.pop(context);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(widget.overdueOnly ? 'Overdue Books' : 'Active Loans'),
        bottom: widget.overdueOnly
            ? null
            : TabBar(
                controller: _tabController,
                tabs: [
                  const Tab(text: 'Active'),
                  Tab(
                    text:
                        'Renewals${_renewalRequestLoans.isNotEmpty ? ' (${_renewalRequestLoans.length})' : ''}',
                  ),
                  Tab(
                    text:
                        'Pending Returns${_pendingReturnLoans.isNotEmpty ? ' (${_pendingReturnLoans.length})' : ''}',
                  ),
                  const Tab(text: 'Issues'),
                ],
              ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Search by student, ID, or book title',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 18),
                              onPressed: () => _searchController.clear(),
                            )
                          : null,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.cardBorder),
                  ),
                  child: IconButton(
                    icon: const Icon(Icons.sort_rounded, color: AppColors.navy),
                    onPressed: _showSortOptions,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: widget.overdueOnly
                ? _buildLoansList(_filteredLoans)
                : TabBarView(
                    controller: _tabController,
                    children: [
                      _buildLoansList(
                        _filteredLoans
                            .where((l) => l.status == 'borrowed')
                            .toList(),
                      ),
                      _buildRenewalRequestsList(),
                      _buildPendingReturnsList(),
                      _buildIssuesList(),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoansList(List<Loan> loans) {
    return _isLoading
        ? ListView.builder(
            itemCount: 5,
            itemBuilder: (context, index) => const ListRowShimmer(),
          )
        : RefreshIndicator(
            onRefresh: _fetchLoans,
            child: loans.isEmpty
                ? EmptyState(
                    message: widget.overdueOnly
                        ? (_searchController.text.isEmpty
                              ? 'No overdue books right now. 🎉'
                              : 'No overdue books match your search.')
                        : (_loans.isEmpty
                              ? 'No active loans right now.'
                              : 'No loans match your search.'),
                    fallbackIcon: widget.overdueOnly
                        ? Icons.check_circle_outline
                        : Icons.swap_horiz,
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: loans.length,
                    itemBuilder: (context, index) {
                      final loan = loans[index];
                      final dueDate = loan.dueDate ?? DateTime.now();
                      final now = DateTime.now();
                      final isOverdue = dueDate.isBefore(now);
                      final isDueSoon =
                          !isOverdue && dueDate.difference(now).inDays <= 2;
                      final price = loan.bookPrice ?? 0;
                      final fine = _calculateFine(dueDate, price);
                      final finePaid = loan.finePaid;
                      final showFine = fine > 0 && !finePaid;

                      Color statusColor = AppColors.textSecondary;
                      String statusLabel =
                          'Due ${AppDateUtils.formatDate(dueDate)}';
                      if (isOverdue) {
                        statusColor = AppColors.red;
                        final days = now.difference(dueDate).inDays;
                        statusLabel = days == 0
                            ? 'Overdue today'
                            : '$days day${days > 1 ? 's' : ''} overdue';
                      } else if (isDueSoon) {
                        statusColor = Colors.orange[800]!;
                        final days = dueDate.difference(now).inDays;
                        statusLabel = days == 0
                            ? 'Due today'
                            : 'Due in $days day${days > 1 ? 's' : ''}';
                      }

                      return Container(
                        margin: const EdgeInsets.only(bottom: 14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isOverdue
                                ? AppColors.red.withValues(alpha: 0.3)
                                : AppColors.cardBorder,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Book header row
                            Padding(
                              padding: const EdgeInsets.all(14),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  BookCover(
                                    url: loan.bookCoverUrl,
                                    width: 48,
                                    height: 66,
                                    borderRadius: 8,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                loan.bookTitle ??
                                                    'Unknown Book',
                                                style: const TextStyle(
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            if (loan.renewed)
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                  left: 6,
                                                ),
                                                child: PillBadge(
                                                  label: 'Renewed',
                                                  textColor: AppColors.navy,
                                                  backgroundColor: const Color(
                                                    0xFFE8ECF3,
                                                  ),
                                                  fontSize: 10,
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 7,
                                                        vertical: 3,
                                                      ),
                                                ),
                                              ),
                                            if (loan.renewalRequested)
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                  left: 6,
                                                ),
                                                child: PillBadge(
                                                  label: 'Renewal pending',
                                                  textColor:
                                                      AppColors.amberDark,
                                                  backgroundColor:
                                                      AppColors.amberLight,
                                                  fontSize: 10,
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 7,
                                                        vertical: 3,
                                                      ),
                                                ),
                                              ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        PillBadge(
                                          label: statusLabel,
                                          textColor: statusColor,
                                          backgroundColor: statusColor
                                              .withValues(alpha: 0.1),
                                          borderRadius: 6,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (showFine)
                                    FutureBuilder<String>(
                                      future: CurrencyService.formatPrice(fine),
                                      builder: (context, snapshot) {
                                        return Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.end,
                                          children: [
                                            Text(
                                              snapshot.data ?? '...',
                                              style: const TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.w800,
                                                color: AppColors.red,
                                              ),
                                            ),
                                            Text(
                                              'fine',
                                              style: TextStyle(
                                                fontSize: 10,
                                                color: Colors.grey[500],
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            GestureDetector(
                                              onTap: () => _markFinePaid(loan),
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 3,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: AppColors.greenLight,
                                                  borderRadius:
                                                      BorderRadius.circular(6),
                                                ),
                                                child: const Text(
                                                  'Mark as Paid',
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w700,
                                                    color: AppColors.green,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        );
                                      },
                                    ),
                                  IconButton(
                                    icon: const Icon(
                                      Icons.more_vert,
                                      size: 20,
                                      color: AppColors.textSecondary,
                                    ),
                                    onPressed: () => _showLostDamagedMenu(loan),
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(),
                                  ),
                                ],
                              ),
                            ),
                            const Divider(height: 1),

                            // Borrower info section
                            Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 16,
                                        backgroundColor: AppColors.greenLight,
                                        child: Text(
                                          (loan.userFullName ?? '?')
                                              .substring(0, 1)
                                              .toUpperCase(),
                                          style: const TextStyle(
                                            color: AppColors.green,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              loan.userFullName ??
                                                  'Unknown',
                                              style: const TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            if (loan.userStudentId != null)
                                              Text(
                                                'ID: ${loan.userStudentId}',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: Colors.grey[600],
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  _InfoLine(
                                    icon: Icons.phone_outlined,
                                    text:
                                        (loan.userPhone != null &&
                                            loan.userPhone!.isNotEmpty)
                                        ? loan.userPhone!
                                        : 'Phone empty',
                                    muted:
                                        loan.userPhone == null ||
                                        loan.userPhone!.isEmpty,
                                  ),
                                  if (loan.purpose != null) ...[
                                    const SizedBox(height: 6),
                                    _InfoLine(
                                      icon: Icons.info_outline,
                                      text: 'Purpose: ${loan.purpose}',
                                    ),
                                  ],
                                  if (loan.userEmail != null) ...[
                                    const SizedBox(height: 10),
                                    GestureDetector(
                                      onTap: () => _emailStudent(
                                        loan.userEmail!,
                                        loan.bookTitle ?? 'Unknown Book',
                                      ),
                                      child: Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 10,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.background,
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            const Icon(
                                              Icons.email_outlined,
                                              size: 16,
                                              color: AppColors.navy,
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              'Email ${loan.userFullName?.split(' ').first ?? 'student'}',
                                              style: const TextStyle(
                                                fontSize: 13,
                                                color: AppColors.navy,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          );
  }

  Widget _buildPendingReturnsList() {
    final pending = _pendingReturnLoans;

    if (_isLoading) {
      return ListView.builder(
        itemCount: 3,
        itemBuilder: (context, index) => const ListRowShimmer(),
      );
    }

    if (pending.isEmpty) {
      return const EmptyState(
        message: 'No returns waiting for confirmation.',
        fallbackIcon: Icons.check_circle_outline,
      );
    }

    return RefreshIndicator(
      onRefresh: _fetchLoans,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: pending.length,
        itemBuilder: (context, index) {
          final loan = pending[index];

          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    BookCover(
                      url: loan.bookCoverUrl,
                      width: 44,
                      height: 60,
                      borderRadius: 6,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            loan.bookTitle ?? 'Unknown Book',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Marked returned by ${loan.userFullName ?? 'Unknown'}',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => _confirmReturn(loan),
                    icon: const Icon(Icons.check_circle_outline, size: 18),
                    label: const Text('Confirm Received'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.green,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildRenewalRequestsList() {
    final requests = _renewalRequestLoans;

    if (_isLoading) {
      return ListView.builder(
        itemCount: 3,
        itemBuilder: (context, index) => const ListRowShimmer(),
      );
    }

    if (requests.isEmpty) {
      return const EmptyState(
        message: 'No renewal requests waiting for approval.',
        fallbackIcon: Icons.check_circle_outline,
      );
    }

    return RefreshIndicator(
      onRefresh: _fetchLoans,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: requests.length,
        itemBuilder: (context, index) {
          final loan = requests[index];
          final dueDate = loan.dueDate ?? DateTime.now();

          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    BookCover(
                      url: loan.bookCoverUrl,
                      width: 44,
                      height: 60,
                      borderRadius: 6,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            loan.bookTitle ?? 'Unknown Book',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Requested by ${loan.userFullName ?? 'Unknown'}',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Currently due ${AppDateUtils.formatDate(dueDate)}',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => _denyRenewal(loan),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.red,
                          side: const BorderSide(color: AppColors.red),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: const Text('Deny'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _isApprovingRenewal
                            ? null
                            : () => _approveRenewal(loan),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.green,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: const Text('Approve'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _resolveIssue(Loan loan) async {
    try {
      await BookService.resolveIssue(loan.id);
      if (mounted) {
        await AppSnackbar.showSuccess(context, 'Issue resolved.');
        _fetchLoans();
      }
    } catch (e) {
      debugPrint('ERROR IN _resolveIssue: ' + e.toString());
      if (mounted) AppSnackbar.showError(context, e);
    }
  }

  Future<void> _deleteIssue(Loan loan) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Delete Record?'),
        content: const Text('This will permanently delete this loan record.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: AppColors.red)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await BookService.deleteLoan(loan.id);
      if (mounted) {
        await AppSnackbar.showSuccess(context, 'Record deleted.');
        _fetchLoans();
      }
    } catch (e) {
      debugPrint('ERROR IN _deleteIssue: ' + e.toString());
      if (mounted) AppSnackbar.showError(context, e);
    }
  }

  Widget _buildIssuesList() {
    final issues = _filteredLoans
        .where((l) => l.status == 'lost' || l.status == 'damaged')
        .toList();

    if (_isLoading) {
      return ListView.builder(
        itemCount: 3,
        itemBuilder: (context, index) => const ListRowShimmer(),
      );
    }

    if (issues.isEmpty) {
      return const EmptyState(
        message: 'No reported issues.',
        fallbackIcon: Icons.check_circle_outline,
      );
    }

    return RefreshIndicator(
      onRefresh: _fetchLoans,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: issues.length,
        itemBuilder: (context, index) {
          final loan = issues[index];
          final price = loan.bookPrice ?? 0;
          final isLost = loan.status == 'lost';
          final finePaid = loan.finePaid;

          return Container(
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      BookCover(
                        url: loan.bookCoverUrl,
                        width: 48,
                        height: 66,
                        borderRadius: 8,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              loan.bookTitle ?? 'Unknown Book',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: (isLost ? Colors.orange : AppColors.red)
                                    .withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                isLost ? 'Reported Lost' : 'Reported Damaged',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: isLost
                                      ? Colors.orange[800]
                                      : AppColors.red,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (price > 0)
                        FutureBuilder<String>(
                          future: CurrencyService.formatPrice(price),
                          builder: (context, snapshot) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  snapshot.data ?? '...',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.red,
                                  ),
                                ),
                                Text(
                                  'replacement',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: Colors.grey[500],
                                  ),
                                ),
                                const SizedBox(height: 4),
                                if (finePaid)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.greenLight,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: const Text(
                                      'Paid',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.green,
                                      ),
                                    ),
                                  )
                                else
                                  GestureDetector(
                                    onTap: () => _markFinePaid(loan),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.greenLight,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: const Text(
                                        'Mark as Paid',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.green,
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
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 16,
                            backgroundColor: AppColors.greenLight,
                            child: Text(
                              (loan.userFullName ?? '?')
                                  .substring(0, 1)
                                  .toUpperCase(),
                              style: const TextStyle(
                                color: AppColors.green,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  loan.userFullName ?? 'Unknown',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (loan.userStudentId != null)
                                  Text(
                                    'ID: ${loan.userStudentId}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey[600],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _InfoLine(
                        icon: Icons.phone_outlined,
                        text:
                            (loan.userPhone != null &&
                                loan.userPhone!.isNotEmpty)
                            ? loan.userPhone!
                            : 'Phone empty',
                        muted:
                            loan.userPhone == null ||
                            loan.userPhone!.isEmpty,
                      ),
                      if (loan.userEmail != null) ...[
                        const SizedBox(height: 12),
                        GestureDetector(
                          onTap: () => _emailStudent(
                            loan.userEmail!,
                            loan.bookTitle ?? 'Unknown Book',
                          ),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: AppColors.background,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.email_outlined,
                                  size: 16,
                                  color: AppColors.navy,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Email Student',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: AppColors.navy,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => _deleteIssue(loan),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.red,
                                side: const BorderSide(color: AppColors.red),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                              ),
                              child: const Text('Delete'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () => _resolveIssue(loan),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.green,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                              ),
                              child: const Text('Resolve'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  final IconData icon;
  final String text;
  final bool muted;

  const _InfoLine({required this.icon, required this.text, this.muted = false});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 15, color: Colors.grey[500]),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 13,
              color: muted ? Colors.grey[400] : AppColors.textPrimary,
              fontStyle: muted ? FontStyle.italic : FontStyle.normal,
            ),
          ),
        ),
      ],
    );
  }
}
