import 'package:flutter/material.dart';
import '../../supabase_client.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_snackbar.dart';
import '../../widgets/book_cover.dart';
import '../../widgets/shimmer_loading.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/pill_badge.dart';
import '../../utils/date_utils.dart';
import '../../models/loan.dart';

class RecentActivityScreen extends StatefulWidget {
  const RecentActivityScreen({super.key});

  @override
  State<RecentActivityScreen> createState() => _RecentActivityScreenState();
}

class _RecentActivityScreenState extends State<RecentActivityScreen> {
  List<Loan> _activity = [];
  List<Loan> _filteredActivity = [];
  bool _isLoading = true;
  String _filter = 'all';

  @override
  void initState() {
    super.initState();
    _fetchActivity();
  }

  Future<void> _fetchActivity() async {
    setState(() => _isLoading = true);
    try {
      final data = await supabase
          .from('loans')
          .select(
            'id, borrow_date, return_date, status, books(title, cover_url), profiles(full_name)',
          )
          .order('borrow_date', ascending: false);
      setState(() => _activity = data.map((e) => Loan.fromMap(e)).toList());
      _applyFilter();
    } catch (e) {
      if (mounted) AppSnackbar.showError(context, e);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _applyFilter() {
    final now = DateTime.now();
    DateTime? startDate;

    switch (_filter) {
      case 'today':
        startDate = DateTime(now.year, now.month, now.day);
        break;
      case 'week':
        final weekday = now.weekday;
        startDate = DateTime(
          now.year,
          now.month,
          now.day,
        ).subtract(Duration(days: weekday - 1));
        break;
      case 'month':
        startDate = DateTime(now.year, now.month, 1);
        break;
      case 'all':
      default:
        startDate = null;
    }

    setState(() {
      _filteredActivity = startDate == null
          ? _activity
            : _activity.where((loan) {
              final borrowDate = (loan.borrowDate ?? DateTime.now()).toLocal();
              final isBorrowRecent = !borrowDate.isBefore(startDate!);

              bool isReturnRecent = false;
              if (loan.returnDate != null) {
                final returnDate = loan.returnDate!.toLocal();
                isReturnRecent = !returnDate.isBefore(startDate);
              }

              return isBorrowRecent || isReturnRecent;
            }).toList();
    });
  }

  void _selectFilter(String filter) {
    setState(() => _filter = filter);
    _applyFilter();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Recent Activity')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _FilterChip(
                    label: 'All',
                    selected: _filter == 'all',
                    onTap: () => _selectFilter('all'),
                  ),
                  const SizedBox(width: 8),
                  _FilterChip(
                    label: 'Today',
                    selected: _filter == 'today',
                    onTap: () => _selectFilter('today'),
                  ),
                  const SizedBox(width: 8),
                  _FilterChip(
                    label: 'This Week',
                    selected: _filter == 'week',
                    onTap: () => _selectFilter('week'),
                  ),
                  const SizedBox(width: 8),
                  _FilterChip(
                    label: 'This Month',
                    selected: _filter == 'month',
                    onTap: () => _selectFilter('month'),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: _isLoading
                ? ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: 6,
                    itemBuilder: (context, index) => const ListRowShimmer(),
                  )
                : RefreshIndicator(
                    onRefresh: _fetchActivity,
                    child: _filteredActivity.isEmpty
                        ? EmptyState(
                            message: _activity.isEmpty
                                ? 'No activity yet.'
                                : 'No activity in this period.',
                            fallbackIcon: Icons.history,
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                            itemCount: _filteredActivity.length,
                            itemBuilder: (context, index) {
                              final loan = _filteredActivity[index];
                              final borrowDate = loan.borrowDate ?? DateTime.now();
                              final status = loan.status;
                              final returnDate = loan.returnDate;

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
                                default: // 'borrowed'
                                  statusColor = AppColors.navy;
                                  statusBg = const Color(0xFFE8ECF3);
                                  statusLabel = 'Borrowed';
                              }

                              return Container(
                                margin: const EdgeInsets.only(bottom: 12),
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: AppColors.cardBorder,
                                  ),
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
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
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
                                                  overflow:
                                                      TextOverflow.ellipsis,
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
                                                  loan.userFullName ??
                                                      'Unknown',
                                                  style: const TextStyle(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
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
                                                      ? Icons
                                                            .check_circle_outline
                                                      : Icons
                                                            .event_note_outlined,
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
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.navy : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? AppColors.navy : AppColors.cardBorder,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : AppColors.textPrimary,
          ),
        ),
      ),
    );
  }
}
