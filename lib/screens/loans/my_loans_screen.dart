import 'package:flutter/material.dart';
import '../../supabase_client.dart';
import '../../models/book.dart';
import '../books/book_detail_screen.dart';
import '../../widgets/app_snackbar.dart';
import '../../utils/date_utils.dart';
import '../../utils/fine_calculator.dart';
import '../../widgets/book_cover.dart';
import '../../widgets/shimmer_loading.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import '../../theme/app_theme.dart';
import '../../widgets/empty_state.dart';
import '../../services/book_service.dart';
import '../../services/currency_service.dart';
import '../../services/notification_service.dart';
import '../../services/settings_service.dart';
import '../../widgets/pay_fine_dialog.dart';
import '../../widgets/pill_badge.dart';
import '../../models/loan.dart';

class MyLoansScreen extends StatefulWidget {
  const MyLoansScreen({super.key});

  @override
  State<MyLoansScreen> createState() => _MyLoansScreenState();
}

class _MyLoansScreenState extends State<MyLoansScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  List<Loan> _currentLoans = [];
  List<Loan> _historyLoans = [];
  bool _isLoadingCurrent = true;
  bool _isLoadingHistory = true;

  double _finePerDay = 0.5;
  DateTime? _lastRenewalDate;
  static const _renewalCooldown = Duration(days: 30);

  bool get _monthlyRenewalAvailable {
    if (_lastRenewalDate == null) return true;
    return DateTime.now().difference(_lastRenewalDate!) >= _renewalCooldown;
  }

  DateTime? get _nextRenewalEligibleDate =>
      _lastRenewalDate?.add(_renewalCooldown);

  Map<String, dynamic> _loanSummary() {
    final now = DateTime.now();
    int overdueCount = 0;
    int dueTodayCount = 0;
    double totalFineEstimate = 0;

    for (final loan in _currentLoans) {
      final dueDate = loan.dueDate?.toLocal() ?? now;
      final price = loan.bookPrice;

      if (dueDate.isBefore(now)) {
        overdueCount++;
        if (!loan.finePaid) {
          totalFineEstimate += FineCalculator.calculate(
            dueDate: dueDate,
            finePerDay: _finePerDay,
            replacementPrice: price,
            asOf: now,
          );
        }
      } else {
        final dueDay = DateTime(dueDate.year, dueDate.month, dueDate.day);
        final today = DateTime(now.year, now.month, now.day);
        if (dueDay.isAtSameMomentAs(today)) dueTodayCount++;
      }
    }

    return {
      'overdueCount': overdueCount,
      'dueTodayCount': dueTodayCount,
      'totalFineEstimate': totalFineEstimate,
    };
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadFineRate();
    _loadLastRenewalDate();
    _fetchCurrentLoans();
    _fetchHistoryLoans();
  }

  Future<void> _loadFineRate() async {
    final rate = await SettingsService.finePerDay();
    if (mounted) setState(() => _finePerDay = rate);
  }

  Future<void> _loadLastRenewalDate() async {
    final userId = supabase.auth.currentUser!.id;
    final date = await BookService.lastRenewalDate(userId);
    if (mounted) setState(() => _lastRenewalDate = date);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _fetchCurrentLoans() async {
    setState(() => _isLoadingCurrent = true);
    try {
      final userId = supabase.auth.currentUser!.id;
      final data = await supabase
          .from('loans')
          .select(
            'id, due_date, borrow_date, purpose, status, book_id, user_id, fine_paid, renewed, renewal_requested, books(title, cover_url, price, total_copies), profiles(full_name, student_id, phone, email)',
          )
          .eq('user_id', userId)
          .inFilter('status', ['borrowed', 'pending_return'])
          .order('due_date');
      setState(() => _currentLoans = data.map((e) => Loan.fromMap(e)).toList());
    } catch (e) {
      if (mounted) AppSnackbar.showError(context, e);
    } finally {
      if (mounted) setState(() => _isLoadingCurrent = false);
    }
  }

  Future<void> _renewLoan(Loan loan) async {
    if (!_monthlyRenewalAvailable) {
      AppSnackbar.showInfo(
        context,
        'You can only request one renewal per month. '
        'Try again after ${AppDateUtils.formatDate(_nextRenewalEligibleDate!)}.',
      );
      return;
    }
    try {
      await BookService.requestRenewal(loan.id);

      if (mounted) {
        AppSnackbar.showAutoDismiss(
          context,
          'Waiting for the librarian to approve your renewal.',
          title: 'Request Sent',
          icon: Icons.hourglass_top_rounded,
        );
        _fetchCurrentLoans();
      }
    } catch (e) {
      if (mounted) AppSnackbar.showError(context, e);
    }
  }

  Future<void> _fetchHistoryLoans() async {
    setState(() => _isLoadingHistory = true);
    try {
      final userId = supabase.auth.currentUser!.id;
      final data = await supabase
          .from('loans')
          .select(
            'id, due_date, borrow_date, return_date, purpose, status, book_id, user_id, fine_paid, renewed, renewal_requested, books(title, cover_url, price, total_copies), profiles(full_name, student_id, phone, email)',
          )
          .eq('user_id', userId)
          .eq('status', 'returned')
          .order('return_date', ascending: false);
      setState(() => _historyLoans = data.map((e) => Loan.fromMap(e)).toList());
    } catch (e) {
      if (mounted) {
        AppSnackbar.showError(context, e);
      }
    } finally {
      if (mounted) setState(() => _isLoadingHistory = false);
    }
  }

  Future<void> _returnBook(Loan loan) async {
    try {
      await BookService.markAsReturning(loan.id);

      // Cancel the local notification since the book is returning
      await NotificationService.cancelReminder(loan.id);

      if (mounted) {
        await AppSnackbar.showSuccess(
          context,
          'Marked as returned! Please give the book to the librarian — it\'ll be confirmed shortly.',
        );
        _fetchCurrentLoans();
      }
    } catch (e) {
      if (mounted) {
        AppSnackbar.showError(context, e);
      }
    }
  }

  Future<void> _openBookDetail(String bookId) async {
    try {
      final bookData = await supabase
          .from('books_with_availability')
          .select()
          .eq('id', bookId)
          .single();
      final bookObj = Book.fromMap(bookData);
      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => BookDetailScreen(book: bookObj)),
        );
      }
    } catch (e) {
      if (mounted) AppSnackbar.showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Loans'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Current'),
            Tab(text: 'History'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // TAB 1: Current loans
          Column(
            children: [
              Builder(
                builder: (context) {
                  final summary = _loanSummary();
                  final hasOverdue = summary['overdueCount'] > 0;
                  final hasDueToday = summary['dueTodayCount'] > 0;
                  if (!hasOverdue && !hasDueToday) {
                    return const SizedBox.shrink();
                  }

                  final canPayFine =
                      hasOverdue && summary['totalFineEstimate'] > 0;

                  return Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: canPayFine
                          ? () => PayFineDialog.show(
                              context,
                              summary['totalFineEstimate'],
                            )
                          : null,
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: hasOverdue
                              ? const Color(0xFFFCE9E9)
                              : Colors.orange[50],
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: hasOverdue
                                ? AppColors.red.withValues(alpha: 0.3)
                                : Colors.orange.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              hasOverdue
                                  ? Icons.warning_amber_rounded
                                  : Icons.today_rounded,
                              color: hasOverdue
                                  ? AppColors.red
                                  : Colors.orange[800],
                              size: 28,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    hasOverdue
                                        ? '${summary['overdueCount']} book${summary['overdueCount'] > 1 ? 's' : ''} overdue'
                                        : '${summary['dueTodayCount']} book${summary['dueTodayCount'] > 1 ? 's' : ''} due today',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: hasOverdue
                                          ? AppColors.red
                                          : Colors.orange[900],
                                    ),
                                  ),
                                  if (hasOverdue &&
                                      summary['totalFineEstimate'] > 0)
                                    FutureBuilder<String>(
                                      future: CurrencyService.formatPrice(
                                        summary['totalFineEstimate'],
                                      ),
                                      builder: (context, snapshot) {
                                        return Padding(
                                          padding: const EdgeInsets.only(
                                            top: 4,
                                          ),
                                          child: Text(
                                            'Estimated fine: ${snapshot.data ?? '...'}',
                                            style: TextStyle(
                                              fontSize: 13,
                                              color: Colors.grey[700],
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        );
                                      },
                                    )
                                  else if (hasDueToday)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: Text(
                                        'Return or renew today to avoid a late fee.',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          color: Colors.grey[700],
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            if (canPayFine)
                              Icon(
                                Icons.chevron_right_rounded,
                                color: AppColors.red.withValues(alpha: 0.6),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),

              Expanded(
                child: _isLoadingCurrent
                    ? ListView.builder(
                        itemCount: 4,
                        itemBuilder: (context, index) => const ListRowShimmer(),
                      )
                    : RefreshIndicator(
                        onRefresh: _fetchCurrentLoans,
                        child: _currentLoans.isEmpty
                            ? const EmptyState(
                                message:
                                    'You have no borrowed books right now.',
                                fallbackIcon: Icons.assignment_outlined,
                              )
                            : ListView.builder(
                                itemCount: _currentLoans.length,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                itemBuilder: (context, index) {
                                  final loan = _currentLoans[index];
                                  final dueDate = loan.dueDate ?? DateTime.now();
                                  final now = DateTime.now();
                                  final isOverdue = loan.isOverdue;
                                  final daysOverdue = isOverdue
                                      ? now.difference(dueDate).inDays
                                      : 0;
                                  final daysLeft = !isOverdue
                                      ? dueDate.difference(now).inDays
                                      : 0;
                                  final alreadyRenewed = loan.renewed;
                                  final renewalRequested = loan.renewalRequested;
                                  final isAlmostDue =
                                      !isOverdue && daysLeft <= 2;
                                  final canRenew =
                                      !renewalRequested &&
                                      isAlmostDue &&
                                      _monthlyRenewalAvailable;
                                  final blockedByMonthlyLimit =
                                      !renewalRequested &&
                                      isAlmostDue &&
                                      !_monthlyRenewalAvailable;
                                  final isPendingReturn = loan.isPendingReturn;

                                  return Slidable(
                                    key: ValueKey(loan.id),
                                    endActionPane: isPendingReturn
                                        ? null
                                        : ActionPane(
                                            motion: const DrawerMotion(),
                                            extentRatio: 0.28,
                                            children: [
                                              SlidableAction(
                                                onPressed: (_) =>
                                                    _returnBook(loan),
                                                backgroundColor:
                                                    AppColors.green,
                                                foregroundColor: Colors.white,
                                                icon: Icons
                                                    .assignment_return_outlined,
                                                label: 'Return',
                                                borderRadius:
                                                    BorderRadius.circular(16),
                                              ),
                                            ],
                                          ),
                                    child: Container(
                                      margin: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isPendingReturn
                                            ? AppColors.greenLight
                                            : isOverdue
                                            ? Colors.red.shade50
                                            : Theme.of(
                                                context,
                                              ).colorScheme.surface,
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: isPendingReturn
                                              ? AppColors.green.withValues(
                                                  alpha: 0.4,
                                                )
                                              : isOverdue
                                              ? Colors.red.shade300
                                              : Colors.grey.withValues(
                                                  alpha: 0.08,
                                                ),
                                          width: isPendingReturn || isOverdue
                                              ? 1.2
                                              : 1,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withOpacity(
                                              0.05,
                                            ),
                                            blurRadius: 12,
                                            offset: const Offset(0, 4),
                                          ),
                                        ],
                                      ),
                                      child: Column(
                                        children: [
                                          // ── Tappable main content ──
                                          Material(
                                            color: Colors.transparent,
                                            child: InkWell(
                                              borderRadius:
                                                  BorderRadius.circular(16),
                                              onTap: () => _openBookDetail(
                                                loan.bookId ?? '',
                                              ),
                                              child: Padding(
                                                padding: const EdgeInsets.all(
                                                  12,
                                                ),
                                                child: Row(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.center,
                                                  children: [
                                                    // ── Book cover with soft shadow ──
                                                    Container(
                                                      decoration: BoxDecoration(
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              8,
                                                            ),
                                                        boxShadow: [
                                                          BoxShadow(
                                                            color: Colors.black
                                                                .withOpacity(
                                                                  0.15,
                                                                ),
                                                            blurRadius: 8,
                                                            offset:
                                                                const Offset(
                                                                  0,
                                                                  3,
                                                                ),
                                                          ),
                                                        ],
                                                      ),
                                                      child: ClipRRect(
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              8,
                                                            ),
                                                        child: BookCover(
                                                          url: loan.bookCoverUrl,
                                                          width: 48,
                                                          height: 68,
                                                          borderRadius: 8,
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 14),

                                                    // ── Title + meta ──
                                                    Expanded(
                                                      child: Column(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: [
                                                          Row(
                                                            children: [
                                                              Expanded(
                                                                child: Text(
                                                                  loan.bookTitle ?? 'Unknown Book',
                                                                  style: const TextStyle(
                                                                    fontSize:
                                                                        15,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w700,
                                                                  ),
                                                                  maxLines: 2,
                                                                  overflow:
                                                                      TextOverflow
                                                                          .ellipsis,
                                                                ),
                                                              ),
                                                              if (loan.renewed)
                                                                Padding(
                                                                  padding:
                                                                      const EdgeInsets.only(
                                                                        left: 6,
                                                                      ),
                                                                  child: PillBadge(
                                                                    label:
                                                                        'Renewed',
                                                                    textColor:
                                                                        AppColors
                                                                            .navy,
                                                                    backgroundColor:
                                                                        const Color(
                                                                          0xFFE8ECF3,
                                                                        ),
                                                                    fontSize:
                                                                        10,
                                                                    padding: const EdgeInsets.symmetric(
                                                                      horizontal:
                                                                          7,
                                                                      vertical:
                                                                          3,
                                                                    ),
                                                                  ),
                                                                ),
                                                            ],
                                                          ),
                                                          const SizedBox(
                                                            height: 6,
                                                          ),
                                                          if (loan.borrowDate != null) ...[
                                                            _dateRow(
                                                              icon: Icons
                                                                  .calendar_today_outlined,
                                                              text:
                                                                  'Borrowed ${AppDateUtils.formatDate(loan.borrowDate!)}',
                                                            ),
                                                            const SizedBox(
                                                              height: 5,
                                                            ),
                                                          ],

                                                          // ── Status line ──
                                                          if (isPendingReturn)
                                                            _pillBadge(
                                                              label:
                                                                  'Pending confirmation',
                                                              background:
                                                                  AppColors
                                                                      .green,
                                                            )
                                                          else if (isOverdue)
                                                            _pillBadge(
                                                              label:
                                                                  daysOverdue ==
                                                                      0
                                                                  ? 'Overdue today'
                                                                  : '$daysOverdue day${daysOverdue > 1 ? 's' : ''} overdue',
                                                              background:
                                                                  Colors.red,
                                                            )
                                                          else
                                                            _dateRow(
                                                              icon: Icons
                                                                  .schedule_rounded,
                                                              text:
                                                                  daysLeft == 0
                                                                  ? 'Due today'
                                                                  : 'Due in $daysLeft day${daysLeft > 1 ? 's' : ''}',
                                                              color:
                                                                  daysLeft <= 2
                                                                  ? Colors
                                                                        .orange
                                                                        .shade800
                                                                  : null,
                                                            ),
                                                        ],
                                                      ),
                                                    ),

                                                    const SizedBox(width: 8),
                                                    Icon(
                                                      Icons
                                                          .chevron_right_rounded, // ✅ fixed direction
                                                      color: AppColors
                                                          .textSecondary,
                                                      size: 20,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),

                                          // ── Renew button (outside tap zone) ──
                                          if (canRenew)
                                            Padding(
                                              padding:
                                                  const EdgeInsets.fromLTRB(
                                                    14,
                                                    0,
                                                    14,
                                                    12,
                                                  ),
                                              child: SizedBox(
                                                width: double.infinity,
                                                child: OutlinedButton.icon(
                                                  onPressed: () =>
                                                      _renewLoan(loan),
                                                  icon: const Icon(
                                                    Icons.refresh_rounded,
                                                    size: 16,
                                                  ),
                                                  label: const Text(
                                                    'Renew for 7 more days',
                                                  ),
                                                  style: OutlinedButton.styleFrom(
                                                    foregroundColor:
                                                        AppColors.navy,
                                                    backgroundColor: AppColors
                                                        .navy
                                                        .withValues(
                                                          alpha: 0.03,
                                                        ),
                                                    side: BorderSide(
                                                      color: AppColors.navy
                                                          .withValues(
                                                            alpha: 0.35,
                                                          ),
                                                    ),
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          vertical: 10,
                                                        ),
                                                    shape: RoundedRectangleBorder(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            12,
                                                          ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),

                                          if (blockedByMonthlyLimit)
                                            Padding(
                                              padding:
                                                  const EdgeInsets.fromLTRB(
                                                    14,
                                                    0,
                                                    14,
                                                    12,
                                                  ),
                                              child: Text(
                                                'You can renew again on '
                                                '${AppDateUtils.formatDate(_nextRenewalEligibleDate!)}.',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: Colors.grey[600],
                                                  fontStyle: FontStyle.italic,
                                                ),
                                              ),
                                            ),

                                          if (renewalRequested &&
                                              !alreadyRenewed)
                                            Padding(
                                              padding:
                                                  const EdgeInsets.fromLTRB(
                                                    14,
                                                    0,
                                                    14,
                                                    12,
                                                  ),
                                              child: Container(
                                                width: double.infinity,
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      vertical: 10,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: Colors.orange[50],
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                  border: Border.all(
                                                    color: Colors.orange
                                                        .withValues(alpha: 0.3),
                                                  ),
                                                ),
                                                child: Center(
                                                  child: Text(
                                                    'Renewal requested — waiting for approval',
                                                    style: TextStyle(
                                                      fontSize: 12.5,
                                                      color: Colors.orange[900],
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
              ),
            ],
          ),

          // TAB 2: History
          _isLoadingHistory
              ? ListView.builder(
                  itemCount: 4,
                  itemBuilder: (context, index) => const ListRowShimmer(),
                )
              : RefreshIndicator(
                  onRefresh: _fetchHistoryLoans,
                  child: _historyLoans.isEmpty
                      ? const EmptyState(
                          message: 'No borrow history yet.',
                          fallbackIcon: Icons.history,
                        )
                      : ListView.builder(
                          itemCount: _historyLoans.length,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          itemBuilder: (context, index) {
                            final loan = _historyLoans[index];
                            final borrowDate = loan.borrowDate ?? DateTime.now();
                            final returnDate = loan.returnDate ?? DateTime.now();

                            return Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              decoration: BoxDecoration(
                                color: Theme.of(context).colorScheme.surface,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: Colors.grey.withValues(alpha: 0.08),
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.05),
                                    blurRadius: 12,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(16),
                                  onTap: () => _openBookDetail(loan.bookId ?? ''),
                                  child: Padding(
                                    padding: const EdgeInsets.all(12),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                      children: [
                                        // ── Book cover with soft shadow ──
                                        Container(
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                            boxShadow: [
                                              BoxShadow(
                                                color: Colors.black.withOpacity(
                                                  0.15,
                                                ),
                                                blurRadius: 8,
                                                offset: const Offset(0, 3),
                                              ),
                                            ],
                                          ),
                                          child: ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                            child: BookCover(
                                              url: loan.bookCoverUrl,
                                              width: 48,
                                              height: 68,
                                              borderRadius: 8,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 14),

                                        // ── Title + date rows ──
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                loan.bookTitle ?? 'Unknown Book',
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w600,
                                                  height: 1.25,
                                                ),
                                              ),
                                              const SizedBox(height: 8),
                                              _dateRow(
                                                icon: Icons
                                                    .calendar_today_outlined,
                                                text:
                                                    'Borrowed ${AppDateUtils.formatDate(borrowDate)}',
                                              ),
                                              const SizedBox(height: 4),
                                              _dateRow(
                                                icon:
                                                    Icons.check_circle_outline,
                                                text:
                                                    'Returned ${AppDateUtils.formatDate(returnDate)}',
                                                color: Colors.green.shade600,
                                              ),
                                            ],
                                          ),
                                        ),

                                        const SizedBox(width: 8),

                                        // ── Returned badge ──
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.green.shade50,
                                            borderRadius: BorderRadius.circular(
                                              20,
                                            ),
                                            border: Border.all(
                                              color: Colors.green.shade200,
                                            ),
                                          ),
                                          child: Text(
                                            'Returned',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: Colors.green.shade700,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
        ],
      ),
    );
  }
}

/// Pill badge for strong statuses (overdue / pending)
Widget _pillBadge({required String label, required Color background}) {
  return Container(
    margin: const EdgeInsets.only(top: 2),
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 11,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

/// Small reusable row for the date lines
Widget _dateRow({required IconData icon, required String text, Color? color}) {
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 13, color: color ?? Colors.grey[500]),
      const SizedBox(width: 5),
      Flexible(
        child: Text(
          text,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12, color: color ?? Colors.grey[600]),
        ),
      ),
    ],
  );
}
