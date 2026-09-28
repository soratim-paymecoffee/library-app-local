import 'package:flutter/material.dart';
import '../../supabase_client.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_snackbar.dart';
import '../../utils/date_utils.dart';
import '../books/book_list_screen.dart';
import 'member_list_screen.dart';
import 'active_loans_screen.dart';
import 'recent_activity_screen.dart';
import '../../widgets/book_cover.dart';
import '../../widgets/shimmer_loading.dart';
import '../../widgets/pill_badge.dart';
import '../../models/loan.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  bool _isLoading = true;
  int _totalBooks = 0;
  int _totalMembers = 0;
  int _activeLoans = 0;
  int _overdueLoans = 0;
  int _dueTodayCount = 0;
  List<Loan> _recentActivity = [];
  List<int> _weeklyLoanCounts = List.filled(7, 0); // Mon-Sun counts

    void _push(Widget screen) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

  @override
  void initState() {
    super.initState();
    _fetchStats();
  }

  Future<void> _fetchStats() async {
    setState(() => _isLoading = true);
    try {
      // Weekly loan activity (last 7 days, including today)
      final weekAgo = DateTime.now().subtract(const Duration(days: 6));
      final weekStart = DateTime(weekAgo.year, weekAgo.month, weekAgo.day);

      final results = await Future.wait([
        supabase.from('books').select('id'),                                    
        supabase.from('profiles').select('id').neq('role', 'admin'),             
        supabase.from('loans').select('id, due_date').eq('status', 'borrowed'),  
        supabase.from('loans')                                                   
            .select(
              'id, borrow_date, return_date, status, books(title, cover_url), profiles(full_name)',
            )
            .order('borrow_date', ascending: false)
            .limit(5),
        supabase.from('loans')                                                   
            .select('borrow_date')
            .gte('borrow_date', weekStart.toIso8601String()),
      ]);

      final books = results[0] as List;
      final members = results[1] as List;
      final activeLoansData = results[2] as List;
      final recentData = results[3] as List;
      final weeklyData = results[4] as List;

      _totalBooks = books.length;
      _totalMembers = members.length;

      final activeLoansList = List<Map<String, dynamic>>.from(activeLoansData);
      _activeLoans = activeLoansList.length;

      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);

      _overdueLoans = activeLoansList.where((loan) {
        final due = DateTime.parse(loan['due_date']);
        return due.isBefore(now);
      }).length;

      _dueTodayCount = activeLoansList.where((loan) {
        final due = DateTime.parse(loan['due_date']);
        final dueDay = DateTime(due.year, due.month, due.day);
        return dueDay.isAtSameMomentAs(today);
      }).length;

      _recentActivity = recentData.map((e) => Loan.fromMap(e)).toList();

      final counts = List.filled(7, 0);
      for (final row in weeklyData) {
        final date = DateTime.parse(row['borrow_date']);
        final dayDiff = DateTime(
          date.year,
          date.month,
          date.day,
        ).difference(weekStart).inDays;
        if (dayDiff >= 0 && dayDiff < 7) {
          counts[dayDiff]++;
        }
      }
      _weeklyLoanCounts = counts;

      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) AppSnackbar.showError(context, e);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }


  Widget _sectionHeader(String title, {Widget? trailing}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Container(
                  width: 4,
                  height: 20,
                  decoration: BoxDecoration(
                    color: AppColors.green,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  title,
                  style: AppText.titleSm.copyWith(
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
            if (trailing != null) trailing,
          ],
        ),
      );

@override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Admin Dashboard')),
      body: _isLoading
          ? const Padding(
              padding: EdgeInsets.all(20),
              child: DashboardStatsShimmer(),
            )
          : RefreshIndicator(
              onRefresh: _fetchStats,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  // _HighlightCard owns the urgent/idle logic internally,
                  // so the old if/else here was passing the same thing twice.
                  _HighlightCard(
                    overdueCount: _overdueLoans,
                    dueTodayCount: _dueTodayCount,
                    onTap: () => _push(const ActiveLoansScreen()),
                  ),
                  const SizedBox(height: 20),

                  _sectionHeader('Overview'),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                    childAspectRatio: 1.2,
                    children: [
                      _IconTile(
                        icon: Icons.menu_book_rounded,
                        label: 'Total Books',
                        value: _totalBooks.toString(),
                        iconColor: AppColors.navy,
                        bgColor: AppColors.infoLight,
                        onTap: () => _push(const BookListScreen()),
                      ),
                      _IconTile(
                        icon: Icons.groups_rounded,
                        label: 'Members',
                        value: _totalMembers.toString(),
                        iconColor: AppColors.accent,
                        bgColor: AppColors.accentLight,
                        onTap: () => _push(const MemberListScreen()),
                      ),
                      _IconTile(
                        icon: Icons.swap_horiz_rounded,
                        label: 'Active Loans',
                        value: _activeLoans.toString(),
                        iconColor: AppColors.green,
                        bgColor: AppColors.greenLight,
                        onTap: () => _push(const ActiveLoansScreen()),
                      ),
                      _IconTile(
                        icon: Icons.warning_amber_rounded,
                        label: 'Overdue',
                        value: _overdueLoans.toString(),
                        iconColor: _overdueLoans > 0
                            ? AppColors.red
                            : AppColors.textTertiary,
                        bgColor: _overdueLoans > 0
                            ? AppColors.redLight
                            : AppColors.cardBorder,
                        onTap: () => _push(
                          const ActiveLoansScreen(overdueOnly: true),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  _sectionHeader('Loans this week'),
                  _WeeklySummaryRow(counts: _weeklyLoanCounts),
                  const SizedBox(height: 24),

                  _sectionHeader(
                    'Recent activity',
                    trailing: TextButton(
                      onPressed: () => _push(const RecentActivityScreen()),
                      child: const Text('See all'),
                    ),
                  ),
                  if (_recentActivity.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        'No activity yet.',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    )
                  else
                    ..._recentActivity.map((loan) {
                      final borrowDate = loan.borrowDate ?? DateTime.now();
                      final returnDate = loan.returnDate;
                      final status = loan.status;

                      late final Color statusColor;
                      late final Color statusBg;
                      late final String statusLabel;

                      switch (status) {
                        case 'returned':
                          statusColor = AppColors.green;
                          statusBg = AppColors.greenLight;
                          statusLabel = 'Returned';
                          break;
                        case 'pending_return':
                          statusColor = Colors.orange[800]!;
                          statusBg = Colors.orange[50]!;
                          statusLabel = 'Pending Return';
                          break;
                        case 'lost':
                          statusColor = Colors.orange[900]!;
                          statusBg = Colors.orange[50]!;
                          statusLabel = 'Lost';
                          break;
                        case 'damaged':
                          statusColor = AppColors.red;
                          statusBg = const Color(0xFFFCE9E9);
                          statusLabel = 'Damaged';
                          break;
                        case 'resolved':
                          statusColor = AppColors.textSecondary;
                          statusBg = AppColors.background;
                          statusLabel = 'Resolved';
                          break;
                        default:
                          statusColor = AppColors.navy;
                          statusBg = const Color(0xFFE8ECF3);
                          statusLabel = 'Borrowed';
                      }

                      return MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.cardBorder),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              BookCover(
                                url: loan.bookCoverUrl,
                                width: 54,
                                height: 80,
                                borderRadius: 3,
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            loan.bookTitle ?? 'Unknown Book',
                                            style: const TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                            ),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        PillBadge(
                                          label: statusLabel,
                                          textColor: statusColor,
                                          backgroundColor: statusBg,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.person_outline,
                                          size: 14,
                                          color: AppColors.textSecondary,
                                        ),
                                        const SizedBox(width: 5),
                                        Expanded(
                                          child: Text(
                                            loan.userFullName ?? 'Unknown',
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.calendar_today_outlined,
                                          size: 13,
                                          color: Colors.grey[500],
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          'Borrowed ${AppDateUtils.formatDate(borrowDate)}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey[600],
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (returnDate != null) ...[
                                      const SizedBox(height: 4),
                                      Row(
                                        children: [
                                          Icon(
                                            status == 'returned'
                                                ? Icons.check_circle_outline
                                                : Icons.event_note_outlined,
                                            size: 13,
                                            color: Colors.grey[500],
                                          ),
                                          const SizedBox(width: 5),
                                          Text(
                                            '${status == 'returned' ? 'Returned' : 'Closed'} ${AppDateUtils.formatDate(returnDate)}',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: Colors.grey[600],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                ],
              ),
            ),
    );
  }
}

class _HighlightCard extends StatelessWidget {
  final int overdueCount;
  final int dueTodayCount;
  final VoidCallback onTap;

  const _HighlightCard({
    required this.overdueCount,
    required this.dueTodayCount,
    required this.onTap,
  });


  @override
  Widget build(BuildContext context) {
    final hasUrgent = overdueCount > 0 || dueTodayCount > 0;

    String title;
    String subtitle;
    IconData icon;

    if (overdueCount > 0) {
      title = '$overdueCount book${overdueCount > 1 ? 's' : ''} overdue';
      subtitle = dueTodayCount > 0
          ? 'Plus $dueTodayCount due today — tap to review'
          : 'Tap to see who needs a reminder';
      icon = Icons.warning_amber_rounded;
    } else if (dueTodayCount > 0) {
      title = '$dueTodayCount book${dueTodayCount > 1 ? 's' : ''} due today';
      subtitle = 'Tap to see the details';
      icon = Icons.today_rounded;
    } else {
      title = 'All caught up 🎉';
      subtitle = 'No overdue books right now';
      icon = Icons.check_circle_outline_rounded;
    }

    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: hasUrgent ? AppColors.navy : AppColors.greenLight,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            Container(
              height: 52,
              width: 52,
              decoration: BoxDecoration(
                color: hasUrgent
                    ? Colors.white.withValues(alpha: 0.15)
                    : Colors.white,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                color: hasUrgent ? Colors.white : AppColors.green,
                size: 26,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppText.titleMd.copyWith(
                      color: hasUrgent ? Colors.white : AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: AppText.bodySm.copyWith(
                      color:
                          hasUrgent ? Colors.white70 : Colors.grey[700],
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right,
              color: hasUrgent ? Colors.white70 : AppColors.green,
            ),
          ],
        ),
      ),
    );
  }
}

class _IconTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color iconColor;
  final Color bgColor;
  final VoidCallback onTap;

  const _IconTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.iconColor,
    required this.bgColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.cardBorder),
            boxShadow: [
              BoxShadow(
                color: AppColors.navy.withValues(alpha: 0.04),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                height: 38,
                width: 38,
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: iconColor, size: 20),
              ),
              const SizedBox(height: 10),
              Flexible(
                child: Text(
                  value,
                  style: AppText.titleLg.copyWith(
                    color: iconColor,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(height: 4),
              Flexible(
                child: Text(
                  label,
                  style: AppText.bodySm.copyWith(
                    color: AppColors.textSecondary,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WeeklySummaryRow extends StatefulWidget {
  final List<int> counts;

  const _WeeklySummaryRow({required this.counts});

  @override
  State<_WeeklySummaryRow> createState() => _WeeklySummaryRowState();
}

class _WeeklySummaryRowState extends State<_WeeklySummaryRow>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _animation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOutCubic),
    );
    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final labels = List.generate(7, (i) {
      final date = today.subtract(Duration(days: 6 - i));
      const dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      return dayNames[date.weekday - 1];
    });

    final total = widget.counts.fold<int>(0, (sum, c) => sum + c);
    final maxCount =
        widget.counts.isEmpty ? 1 : widget.counts.reduce((a, b) => a > b ? a : b).toDouble();
    final maxHeight = maxCount == 0 ? 80.0 : 120.0;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '$total total this week',
                style: AppText.titleMd.copyWith(
                  color: AppColors.textPrimary,
                ),
              ),
              const Icon(
                Icons.trending_up_rounded,
                color: AppColors.green,
                size: 20,
              ),
            ],
          ),
          const SizedBox(height: 20),
          AnimatedBuilder(
            animation: _animation,
            builder: (context, child) {
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: List.generate(7, (index) {
                  final isToday = index == 6;
                  final count = widget.counts[index].toDouble();
                  final barHeight =
                      maxCount == 0 ? 0.0 : (count / maxCount) * maxHeight * _animation.value;

                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Space for number above bar
                      SizedBox(
                        width: 28,
                        height: 24,
                        child: Align(
                          alignment: Alignment.center,
                          child: widget.counts[index] > 0
                              ? Text(
                                  widget.counts[index].toString(),
                                  style: AppText.labelSm.copyWith(
                                    color: isToday
                                        ? AppColors.green
                                        : AppColors.info,
                                    fontWeight: FontWeight.w700,
                                  ),
                                )
                              : const SizedBox(),
                        ),
                      ),
                      // Bar
                      Container(
                        width: 28,
                        height: maxHeight,
                        alignment: Alignment.bottomCenter,
                        child: Container(
                          width: 24,
                          height: barHeight,
                          decoration: BoxDecoration(
                            color: isToday ? AppColors.green : AppColors.info,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(6),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: (isToday
                                        ? AppColors.green
                                        : AppColors.info)
                                    .withValues(alpha: 0.25),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        labels[index],
                        style: TextStyle(
                          fontSize: 11,
                          color: isToday
                              ? AppColors.green
                              : AppColors.textSecondary,
                          fontWeight: isToday
                              ? FontWeight.w700
                              : FontWeight.normal,
                        ),
                      ),
                    ],
                  );
                }),
              );
            },
          ),
        ],
      ),
    );
  }
}
