import 'dart:ui';
import 'package:flutter/material.dart';
import '../../supabase_client.dart';
import '../../models/book.dart';
import '../../services/user_service.dart';
import '../../theme/app_theme.dart';
import 'book_detail_screen.dart';
import 'add_book_screen.dart';
import '../../widgets/book_cover.dart';
import '../../widgets/shimmer_loading.dart';
import '../../widgets/empty_state.dart';
import '../../utils/constants.dart';
import '../profile/profile_screen.dart';

class BookListScreen extends StatefulWidget {
  const BookListScreen({super.key});

  @override
  State<BookListScreen> createState() => _BookListScreenState();
}

class _BookListScreenState extends State<BookListScreen> {
  List<Book> _books = [];
  List<Book> _filteredBooks = [];
  bool _isLoading = true;
  String _role = 'member';
  String? _major;
  List<Book> _recommendedBooks = [];
  bool _isLoadingRecommended = true;
  final _searchController = TextEditingController();
  String _selectedCategory = 'All';
  final List<String> _categories = ['All', ...AppConstants.bookCategories];
  String _sortBy = 'recent';

  @override
  void initState() {
    super.initState();
    _loadRole();
    _fetchBooks();
    _searchController.addListener(_filterBooks);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadRole() async {
    try {
      final profile = await UserService.getCurrentProfile();
      if (mounted) {
        setState(() {
          _role = profile['role'];
          _major = profile['major'];
        });
      }
      if (_role != 'admin') {
        _fetchRecommendedBooks();
      } else {
        if (mounted) setState(() => _isLoadingRecommended = false);
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingRecommended = false);
      debugPrint('Failed to load role: $e');
    }
  }

  Future<void> _fetchRecommendedBooks() async {
    final category = AppConstants.bookCategoryForMajor(_major);
    if (category == null) {
      if (mounted) setState(() => _isLoadingRecommended = false);
      return;
    }

    setState(() => _isLoadingRecommended = true);
    try {
      final data = await supabase
          .from('books_with_availability')
          .select()
          .eq('category', category)
          .order('created_at', ascending: false)
          .limit(10);
      final books = (data as List).map((b) => Book.fromMap(b)).toList();
      if (mounted) setState(() => _recommendedBooks = books);
    } catch (e) {
      // Recommendations are a nice-to-have — fail quietly rather than
      // interrupting the whole page with an error dialog.
      debugPrint('Failed to load recommended books: $e');
    } finally {
      if (mounted) setState(() => _isLoadingRecommended = false);
    }
  }

  Future<void> _fetchBooks() async {
    setState(() => _isLoading = true);
    try {
      final data = await supabase
          .from('books_with_availability')
          .select()
          .order('created_at', ascending: false);
      final books = (data as List).map((b) => Book.fromMap(b)).toList();

      setState(() {
        _books = books;
      });
      _filterBooks();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error loading books: $e')));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _filterBooks() {
    final query = _searchController.text.trim().toLowerCase();
    final filtered = _books.where((book) {
      final matchesSearch =
          query.isEmpty ||
          book.title.toLowerCase().contains(query) ||
          book.author.toLowerCase().contains(query);
      final matchesCategory =
          _selectedCategory == 'All' || book.category == _selectedCategory;
      return matchesSearch && matchesCategory;
    }).toList();
    _sortList(filtered);
    setState(() => _filteredBooks = filtered);
  }

  /// Sorts [list] in place — no setState, caller is responsible.
  void _sortList(List<Book> list) {
    switch (_sortBy) {
      case 'title':
        list.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
        break;
      case 'author':
        list.sort((a, b) => a.author.toLowerCase().compareTo(b.author.toLowerCase()));
        break;
      case 'availability':
        list.sort((a, b) => b.availableCopies.compareTo(a.availableCopies));
        break;
      case 'recent':
      default:
        list.sort((a, b) {
          if (a.createdAt == null && b.createdAt == null) return 0;
          if (a.createdAt == null) return 1;
          if (b.createdAt == null) return -1;
          return b.createdAt!.compareTo(a.createdAt!);
        });
    }
  }

  void _selectCategory(String category) {
    setState(() => _selectedCategory = category);
    _filterBooks();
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
              _sortTile('recent', 'Recently added', Icons.access_time),
              _sortTile('title', 'Title (A-Z)', Icons.sort_by_alpha),
              _sortTile('author', 'Author (A-Z)', Icons.person_outline),
              _sortTile(
                'availability',
                'Most available',
                Icons.library_books_outlined,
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
        _sortBy = value;
        _filterBooks(); // re-filter + re-sort + single setState
        Navigator.pop(context);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Book Catalog')),
      body: RefreshIndicator(
        onRefresh: _fetchBooks,
        child: CustomScrollView(
          slivers: [
            // Recommended for You (students only — admins don't have a major)
            // Scrolls away with the rest of the content instead of being
            // permanently fixed, so it doesn't eat space from the grid.
            if (_role != 'admin')
              SliverToBoxAdapter(
                child: _RecommendedSection(
                  major: _major,
                  books: _recommendedBooks,
                  isLoading: _isLoadingRecommended,
                  onGoToProfile: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const ProfileScreen()),
                    );
                    _loadRole();
                  },
                  onBookTap: (book) async {
                    final changed = await Navigator.push<bool>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => BookDetailScreen(book: book),
                      ),
                    );
                    if (changed == true) _fetchBooks();
                  },
                ),
              ),

            // Search + filter row
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        decoration: InputDecoration(
                          hintText: 'Search by title or author',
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
                        icon: const Icon(Icons.tune, color: AppColors.navy),
                        onPressed: _showSortOptions,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Category chips
            SliverToBoxAdapter(
              child: SizedBox(
                height: 40,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: _categories.length,
                  itemBuilder: (context, index) {
                    final category = _categories[index];
                    final isSelected = category == _selectedCategory;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(category),
                        selected: isSelected,
                        onSelected: (_) => _selectCategory(category),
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
                      ),
                    );
                  },
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 12)),

            // Book count indicator
            if (!_isLoading)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Text(
                        '${_filteredBooks.length} book${_filteredBooks.length != 1 ? 's' : ''} found',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey[700],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 8)),

            // Book grid
            if (_isLoading)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 14,
                    mainAxisSpacing: 20,
                    childAspectRatio: 0.52,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) => const BookGridCardShimmer(),
                    childCount: 6,
                  ),
                ),
              )
            else if (_filteredBooks.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyState(
                  message: _books.isEmpty
                      ? 'No books yet. Add one to get started!'
                      : 'No books match your search.',
                  fallbackIcon: Icons.menu_book_outlined,
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 14,
                    mainAxisSpacing: 20,
                    childAspectRatio: 0.52,
                  ),
                  delegate: SliverChildBuilderDelegate((context, index) {
                    final book = _filteredBooks[index];
                    return _BookGridCard(
                      book: book,
                      onTap: () async {
                        final changed = await Navigator.push<bool>(
                          context,
                          MaterialPageRoute(
                            builder: (_) => BookDetailScreen(book: book),
                          ),
                        );
                        if (changed == true) _fetchBooks();
                      },
                    );
                  }, childCount: _filteredBooks.length),
                ),
              ),
          ],
        ),
      ),
      floatingActionButton: _role == 'admin'
          ? FloatingActionButton(
              onPressed: () async {
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AddBookScreen()),
                );
                if (result == true) _fetchBooks();
              },
              child: const Icon(Icons.add),
            )
          : null,
    );
  }
}

class _RecommendedSection extends StatelessWidget {
  final String? major;
  final List<Book> books;
  final bool isLoading;
  final VoidCallback onGoToProfile;
  final ValueChanged<Book> onBookTap;

  const _RecommendedSection({
    required this.major,
    required this.books,
    required this.isLoading,
    required this.onGoToProfile,
    required this.onBookTap,
  });

  @override
  Widget build(BuildContext context) {
    final hasMajor = major != null && major!.isNotEmpty;

    // No major set yet — nudge them to add one, without blocking the page.
    if (!hasMajor) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.greenLight,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.green.withValues(alpha: 0.25)),
          ),
          child: Row(
            children: [
              const Icon(Icons.school_outlined, color: AppColors.green),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Want book recommendations? Add your major in your profile.',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: onGoToProfile,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.green,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                child: const Text(
                  'Add major',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Major set, still loading recommendations.
    if (isLoading) {
      return SizedBox(
        height: 190,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          itemCount: 4,
          itemBuilder: (context, index) => const Padding(
            padding: EdgeInsets.only(right: 12),
            child: SizedBox(width: 110, child: BookGridCardShimmer()),
          ),
        ),
      );
    }

    // Major set, but nothing in the catalog matches yet — say nothing
    // rather than showing an awkward empty section.
    if (books.isEmpty) {
      return const SizedBox.shrink();
    }

    // Major set and we have matches — show the featured carousel.
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Recommended for $major',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          _RecommendedCarousel(books: books, onBookTap: onBookTap),
        ],
      ),
    );
  }
}

/// Infinite-loop "coverflow" carousel: the centered book is full size and
/// sharp; neighbors on either side are scaled down and blurred. Swiping
/// left/right cycles through all [books] and wraps around forever.
class _RecommendedCarousel extends StatefulWidget {
  final List<Book> books;
  final ValueChanged<Book> onBookTap;

  const _RecommendedCarousel({required this.books, required this.onBookTap});

  @override
  State<_RecommendedCarousel> createState() => _RecommendedCarouselState();
}

class _RecommendedCarouselState extends State<_RecommendedCarousel> {
  static const int _loopMultiplier = 5000;

  late final PageController _controller;
  double _page = 0;

  @override
  void initState() {
    super.initState();
    final initialPage = (_loopMultiplier ~/ 2) * widget.books.length;
    _page = initialPage.toDouble();
    _controller = PageController(
      viewportFraction: 0.42,
      initialPage: initialPage,
    );
    _controller.addListener(() {
      setState(() => _page = _controller.page ?? _page);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.books.length;
    if (count == 0) return const SizedBox.shrink();

    return SizedBox(
      height: 260,
      child: PageView.builder(
        controller: _controller,
        itemCount: count * _loopMultiplier,
        itemBuilder: (context, index) {
          final book = widget.books[index % count];

          // How far this card is from the currently centered page, in
          // "pages" — 0 = centered, 1 = one card away, etc.
          final distance = (_page - index).abs().clamp(0.0, 1.0);
          final scale = 1 - (distance * 0.28); // center: 1.0, side: ~0.72
          final blurSigma = distance * 3.0; // center: 0, side: up to ~3
          final opacity = 1 - (distance * 0.45); // center: 1.0, side: ~0.55

          return Center(
            child: GestureDetector(
              onTap: () => widget.onBookTap(book),
              child: Transform.scale(
                scale: scale,
                child: Opacity(
                  opacity: opacity,
                  child: ImageFiltered(
                    imageFilter: ImageFilter.blur(
                      sigmaX: blurSigma,
                      sigmaY: blurSigma,
                    ),
                    child: _CarouselCard(book: book),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _CarouselCard extends StatelessWidget {
  final Book book;

  const _CarouselCard({required this.book});

  @override
  Widget build(BuildContext context) {
    final isAvailable = book.availableCopies > 0;

    return Container(
      width: 150,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: BookCover(
              url: book.coverUrl,
              width: double.infinity,
              height: double.infinity,
              borderRadius: 10,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            book.title,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  book.author,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(
                isAvailable ? Icons.check_circle : Icons.remove_circle,
                size: 12,
                color: isAvailable ? AppColors.green : AppColors.red,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BookGridCard extends StatelessWidget {
  final Book book;
  final VoidCallback onTap;

  const _BookGridCard({required this.book, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isAvailable = book.availableCopies > 0;

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          AspectRatio(
            aspectRatio: 2 / 3,
            child: BookCover(
              url: book.coverUrl,
              width: double.infinity,
              height: double.infinity,
              borderRadius: 10,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            book.title,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              Expanded(
                child: Text(
                  book.author,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                isAvailable ? Icons.check_circle : Icons.remove_circle,
                size: 14,
                color: isAvailable ? AppColors.green : AppColors.red,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
