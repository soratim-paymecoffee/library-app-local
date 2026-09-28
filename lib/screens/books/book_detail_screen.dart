import 'package:flutter/material.dart';
import '../../models/book.dart';
import '../../supabase_client.dart';
import '../../services/user_service.dart';
import '../../services/book_service.dart';
import '../../services/currency_service.dart';
import '../../services/settings_service.dart';
import '../../services/notification_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_snackbar.dart';
import '../../widgets/book_cover.dart';
import '../../utils/date_utils.dart';
import 'add_book_screen.dart';

class BookDetailScreen extends StatefulWidget {
  final Book book;
  const BookDetailScreen({super.key, required this.book});

  @override
  State<BookDetailScreen> createState() => _BookDetailScreenState();
}

class _BookDetailScreenState extends State<BookDetailScreen> {
  bool _isProcessing = false;
  bool _descriptionExpanded = false;
  bool _isLoading = true;
  bool _hasChanges = false;
  String _role = 'member';
  late Book _book;

  String? _activeLoanId;
  String? _activeLoanStatus; // 'borrowed' or 'pending_return'

  @override
  void initState() {
    super.initState();
    _book = widget.book;
    _loadEverything();
  }

  Future<void> _loadEverything() async {
    await Future.wait([_loadRole(), _refreshBookData(), _checkActiveLoan()]);
    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _loadRole() async {
    final profile = await UserService.getCurrentProfile();
    if (mounted) setState(() => _role = profile['role']);
  }

  Future<void> _refreshBookData() async {
    try {
      final book = await BookService.fetchBookById(widget.book.id);
      if (mounted) setState(() => _book = book);
    } catch (_) {
      // fall back to widget.book if fetch fails
    }
  }

  Future<void> _checkActiveLoan() async {
    try {
      final userId = supabase.auth.currentUser?.id;
      if (userId == null) return;
      final loan = await BookService.checkActiveLoan(widget.book.id, userId);
      if (mounted) {
        setState(() {
          _activeLoanId = loan?['id'];
          _activeLoanStatus = loan?['status'];
        });
      }
    } catch (_) {
      // no active loan found, leave null
    }
  }

  Future<void> _borrowBook() async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) {
      if (mounted) AppSnackbar.showError(context, 'Session expired. Please log in again.');
      return;
    }

    final currentCount = await BookService.countUserActiveLoans(userId);
    final maxBooks = await BookService.maxBooksPerUser;
    if (currentCount >= maxBooks) {
      if (mounted) {
        await AppSnackbar.showInfo(
          context,
          'You already have $maxBooks books borrowed. '
          'Please return one before borrowing another.',
        );
      }
      return;
    }

    final purpose = await _showPurposePicker();
    if (purpose == null) return; // user cancelled

    setState(() => _isProcessing = true);
    try {
      final loanDays = await SettingsService.loanDurationDays();
      final dueDate = DateTime.now().add(Duration(days: loanDays));

      final loanData = await BookService.borrowBook(
        bookId: _book.id,
        userId: userId,
        purpose: purpose,
      );

      // Schedule local notification for 2 days before due date
      await NotificationService.scheduleDueDateReminder(
        loanData['id'],
        _book.title,
        loanData['due_date'],
      );

      if (mounted) {
        await AppSnackbar.showSuccess(
          context,
          'Book borrowed! Due on ${AppDateUtils.formatDate(dueDate)}.',
        );
        _hasChanges = true;
        await _refreshBookData();
        await _checkActiveLoan();
      }
    } catch (e) {
      if (mounted) AppSnackbar.showError(context, e);
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<String?> _showPurposePicker() async {
    final options = [
      'Class assignment',
      'Personal reading',
      'Research',
      'Other',
    ];
    String selected = options[0];

    return showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'What\'s this book for?',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Helps the library understand borrowing needs.',
                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: options.map((option) {
                      final isSelected = option == selected;
                      return ChoiceChip(
                        label: Text(option),
                        selected: isSelected,
                        onSelected: (_) =>
                            setDialogState(() => selected = option),
                        backgroundColor: Colors.white,
                        selectedColor: AppColors.navy,
                        checkmarkColor: Colors.white,
                        labelStyle: TextStyle(
                          color: isSelected
                              ? Colors.white
                              : AppColors.textPrimary,
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                          side: BorderSide(
                            color: isSelected
                                ? AppColors.navy
                                : AppColors.cardBorder,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(ctx, selected),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 13),
                      ),
                      child: const Text('Confirm Borrow'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: TextButton(
                      onPressed: () => Navigator.pop(ctx, null),
                      child: const Text('Cancel'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _returnBook() async {
    if (_activeLoanId == null) return;
    setState(() => _isProcessing = true);
    try {
      await BookService.markAsReturning(_activeLoanId!);

      if (mounted) {
        await AppSnackbar.showSuccess(
          context,
          'Marked as returned! Please give the book to the librarian — it\'ll be confirmed shortly.',
        );
        _hasChanges = true;
        await _refreshBookData();
        await _checkActiveLoan();
      }
    } catch (e) {
      if (mounted) {
        AppSnackbar.showError(context, e);
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _deleteBook() async {
    final borrowerNames = await BookService.fetchActiveBorrowerNames(_book.id);

    if (borrowerNames.isNotEmpty) {
      final namesList = borrowerNames.join(', ');
      if (mounted) {
        await AppSnackbar.showInfo(
          context,
          'This book can\'t be deleted while it\'s still borrowed by: $namesList. '
          'Please wait until ${borrowerNames.length == 1 ? 'it is' : 'they are'} returned.',
        );
      }
      return;
    }

    if (!mounted) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete book?'),
        content: Text('This will permanently remove "${_book.title}".'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await BookService.deleteBook(_book.id, coverUrl: _book.coverUrl);
      if (mounted) {
        await AppSnackbar.showSuccess(context, 'Book deleted');
        if (mounted) Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        AppSnackbar.showError(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final book = _book;
    final hasDescription =
        book.description != null && book.description!.isNotEmpty;
    final hasActiveLoan = _activeLoanId != null;
    final isPendingReturn = _activeLoanStatus == 'pending_return';
    final isAdmin = _role == 'admin';

    return WillPopScope(
      onWillPop: () async {
        Navigator.pop(context, _hasChanges);
        return false;
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
        title: Text(
          book.title,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        actions: isAdmin
            ? [
                IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () async {
                    final result = await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => AddBookScreen(existingBook: book),
                      ),
                    );
                    if (result == true && mounted) {
                      _hasChanges = true;
                      await _refreshBookData();
                    }
                  },
                ),
              ]
            : null,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── HERO: flat gradient band, cover framed by white ring ──
                  Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.bottomCenter,
                    children: [
                      Container(
                        height: 150,
                        width: double.infinity,
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [AppColors.navy, Color(0xFF46609F)],
                          ),
                          borderRadius: BorderRadius.vertical(
                            bottom: Radius.circular(24),
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: -70,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: BookCover(
                            url: book.coverUrl,
                            width: 130,
                            height: 190,
                            borderRadius: 9,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 88),

                  // ── Title block (centered, typography-led) ──
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      children: [
                        Text(
                          book.title,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          book.author,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: book.availableCopies > 0
                                ? Colors.green.shade50
                                : Colors.red.shade50,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: book.availableCopies > 0
                                      ? Colors.green.shade600
                                      : Colors.red.shade600,
                                ),
                              ),
                              const SizedBox(width: 7),
                              Text(
                                '${book.availableCopies}/${book.totalCopies} available',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: book.availableCopies > 0
                                      ? Colors.green.shade700
                                      : Colors.red.shade700,
                                ),
                              ),
                            ],
                          ),
                        ),

                        // ── ABOUT: bare text, no container ──
                        if (hasDescription) ...[
                          const SizedBox(height: 30),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: _sectionHeader('About'),
                          ),
                          const SizedBox(height: 10),
                          LayoutBuilder(
                            builder: (context, constraints) {
                              const textStyle = TextStyle(
                                fontSize: 14,
                                height: 1.7,
                                color: Color(0xFF3C4250),
                              );
                              final span = TextSpan(
                                text: book.description!,
                                style: textStyle,
                              );
                              final painter = TextPainter(
                                text: span,
                                maxLines: 3,
                                textDirection: TextDirection.ltr,
                              )..layout(maxWidth: constraints.maxWidth);
                              final doesOverflow = painter.didExceedMaxLines;

                              return SizedBox(
                                width: double
                                    .infinity, // ← block now spans the screen; 'start' means screen-left
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      book.description!,
                                      maxLines: _descriptionExpanded ? null : 3,
                                      overflow: _descriptionExpanded
                                          ? TextOverflow.visible
                                          : TextOverflow.ellipsis,
                                      style: textStyle,
                                    ),
                                    if (doesOverflow)
                                      GestureDetector(
                                        onTap: () => setState(
                                          () => _descriptionExpanded =
                                              !_descriptionExpanded,
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.only(
                                            top: 6,
                                          ),
                                          child: Text(
                                            _descriptionExpanded
                                                ? 'Show less'
                                                : 'Read more',
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.navy,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ],

                        // ── DETAILS: hairline-divided list, zero boxes ──
                        const SizedBox(height: 30),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: _sectionHeader('Details'),
                        ),

                        const SizedBox(height: 6),
                        Builder(
                          builder: (context) {
                            final items = <_DetailItem>[
                              _DetailItem(
                                Icons.category_outlined,
                                'Category',
                                value: (book.category?.isNotEmpty ?? false)
                                    ? book.category!
                                    : 'N/A',
                              ),
                              _DetailItem(
                                Icons.business_outlined,
                                'Publisher',
                                value: (book.publisher?.isNotEmpty ?? false)
                                    ? book.publisher!
                                    : 'N/A',
                              ),
                              _DetailItem(
                                Icons.calendar_month_outlined,
                                'Year published',
                                value: book.yearPublished?.toString() ?? 'N/A',
                              ),
                              _DetailItem(
                                Icons.language_rounded,
                                'Language',
                                value: (book.language?.isNotEmpty ?? false)
                                    ? book.language!
                                    : 'N/A',
                              ),
                              _DetailItem(
                                Icons.auto_stories_outlined,
                                'Pages',
                                value: book.pages?.toString() ?? 'N/A',
                              ),
                              _DetailItem(
                                Icons.qr_code_2_rounded,
                                'ISBN',
                                value: (book.isbn?.isNotEmpty ?? false)
                                    ? book.isbn!
                                    : 'N/A',
                              ),
                              _DetailItem(
                                Icons.location_on_outlined,
                                'Shelf location',
                                value: (book.location?.isNotEmpty ?? false)
                                    ? book.location!
                                    : 'N/A',
                              ),
                              if (isAdmin)
                                (book.price != null && book.price! > 0)
                                    ? _DetailItem.future(
                                        Icons.payments_outlined,
                                        'Replacement price',
                                        future: CurrencyService.formatPrice(
                                          book.price!,
                                        ),
                                      )
                                    : const _DetailItem(
                                        Icons.payments_outlined,
                                        'Replacement price',
                                        value: 'N/A',
                                      ),
                            ];

                            return Column(
                              children: [
                                for (var i = 0; i < items.length; i++) ...[
                                  if (i > 0)
                                    Divider(
                                      height: 1,
                                      thickness: 1,
                                      color: Colors.black.withValues(alpha: 0.05),
                                    ),
                                  items[i],
                                ],
                              ],
                            );
                          },
                        ),

                        // ── Admin borrowers: flat color block ──
                        if (isAdmin) ...[
                          const SizedBox(height: 28),
                          FutureBuilder<List<String>>(
                            future: BookService.fetchActiveBorrowerNames(
                              book.id,
                            ),
                            builder: (context, snapshot) {
                              if (!snapshot.hasData || snapshot.data!.isEmpty) {
                                return const SizedBox.shrink();
                              }
                              final names = snapshot.data!;
                              return Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.amber.shade50,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Currently borrowed (${names.length})',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.3,
                                        color: Colors.orange[900],
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    for (final name in names.take(5))
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: 4,
                                        ),
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Container(
                                              width: 5,
                                              height: 5,
                                              margin: const EdgeInsets.only(
                                                right: 10,
                                                top: 6,
                                              ),
                                              decoration: const BoxDecoration(
                                                color: AppColors.amber,
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                            Expanded(
                                              child: Text(
                                                name,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 13,
                                                  color: Colors.grey[800],
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    if (names.length > 5)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 2),
                                        child: Text(
                                          '+${names.length - 5} more',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.orange[900],
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ],

                        // ── Actions: flat solids, no glow ──
                        const SizedBox(height: 32),
                        if (isAdmin)
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () async {
                                    final result = await Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            AddBookScreen(existingBook: book),
                                      ),
                                    );
                                    if (result == true && mounted) {
                                      await _refreshBookData();
                                    }
                                  },
                                  icon: const Icon(
                                    Icons.edit_outlined,
                                    size: 18,
                                  ),
                                  label: const Text('Update'),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.navy,
                                    side: BorderSide(
                                      color: AppColors.navy.withValues(alpha: 0.35),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 14,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: _deleteBook,
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    size: 18,
                                  ),
                                  label: const Text('Delete'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.red,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 14,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          )
                        else if (_isProcessing)
                          const Center(
                            child: Padding(
                              padding: EdgeInsets.all(16),
                              child: CircularProgressIndicator(),
                            ),
                          )
                        else if (isPendingReturn)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 15),
                            decoration: BoxDecoration(
                              color: AppColors.greenLight,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.hourglass_top_rounded,
                                  size: 18,
                                  color: AppColors.green,
                                ),
                                SizedBox(width: 8),
                                Text(
                                  'Pending confirmation from librarian',
                                  style: TextStyle(
                                    color: AppColors.green,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
                                  ),
                                ),
                              ],
                            ),
                          )
                        else if (hasActiveLoan)
                          SizedBox(
                            width: double.infinity,
                            height: 52,
                            child: ElevatedButton.icon(
                              onPressed: _returnBook,
                              icon: const Icon(
                                Icons.assignment_return_outlined,
                                size: 19,
                              ),
                              label: const Text(
                                'Return this book',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.orange,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            ),
                          )
                        else if (book.availableCopies > 0)
                          SizedBox(
                            width: double.infinity,
                            height: 52,
                            child: ElevatedButton(
                              onPressed: _borrowBook,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.navy,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              child: const Text(
                                'Borrow this book',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          )
                        else
                          SizedBox(
                            width: double.infinity,
                            height: 52,
                            child: ElevatedButton(
                              onPressed: null,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.grey.shade100,
                                disabledForegroundColor: Colors.grey.shade500,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              child: const Text(
                                'Not available',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),

                        const SizedBox(height: 36),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
    );
  }

  Widget _sectionHeader(String text) {
    return Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.4,
        color: AppColors.textTertiary,
      ),
    );
  }
}

/// Flat detail row: icon + muted label left, bold value right
class _DetailItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? value;
  final Future<String?>? future;

  const _DetailItem(this.icon, this.label, {this.value}) : future = null;

  const _DetailItem.future(this.icon, this.label, {required this.future})
    : value = null;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 13),
      child: Row(
        children: [
          Icon(icon, size: 17, color: Colors.grey[500]),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontSize: 13.5, color: Colors.grey[600]),
            ),
          ),
          if (future != null)
            Flexible(
              child: FutureBuilder<String?>(
                future: future,
                builder: (context, snap) => Text(
                  snap.hasError ? 'N/A' : snap.data ?? '...',
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            )
          else
            Flexible(
              child: Text(
                value ?? '',
                textAlign: TextAlign.right,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
