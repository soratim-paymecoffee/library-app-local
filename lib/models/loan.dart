/// Represents a book loan record.
///
/// Supabase returns joined data as nested maps (e.g. `books(title, author)`),
/// so [fromMap] flattens those into top-level fields for easy access.
class Loan {
  final String id;
  final String? bookId;
  final String? userId;
  final DateTime? dueDate;
  final DateTime? borrowDate;
  final DateTime? returnDate;
  final String status;
  final bool renewed;
  final bool renewalRequested;
  final bool finePaid;
  final String? purpose;

  // Flattened from Supabase join: books(title, author, cover_url, price)
  final String? bookTitle;
  final String? bookAuthor;
  final String? bookCoverUrl;
  final double? bookPrice;
  final int? bookTotalCopies;

  // Flattened from Supabase join: profiles(full_name, student_id, phone, email)
  final String? userFullName;
  final String? userStudentId;
  final String? userPhone;
  final String? userEmail;

  Loan({
    required this.id,
    this.bookId,
    this.userId,
    this.dueDate,
    this.borrowDate,
    this.returnDate,
    required this.status,
    this.renewed = false,
    this.renewalRequested = false,
    this.finePaid = false,
    this.purpose,
    this.bookTitle,
    this.bookAuthor,
    this.bookCoverUrl,
    this.bookPrice,
    this.bookTotalCopies,
    this.userFullName,
    this.userStudentId,
    this.userPhone,
    this.userEmail,
  });

  factory Loan.fromMap(Map<String, dynamic> map) {
    final book = map['books'] as Map<String, dynamic>?;
    final profile = map['profiles'] as Map<String, dynamic>?;

    return Loan(
      id: map['id'],
      bookId: map['book_id'],
      userId: map['user_id'],
      dueDate: map['due_date'] != null ? DateTime.parse(map['due_date']) : null,
      borrowDate:
          map['borrow_date'] != null
              ? DateTime.parse(map['borrow_date'])
              : null,
      returnDate:
          map['return_date'] != null
              ? DateTime.parse(map['return_date'])
              : null,
      status: map['status'] ?? 'unknown',
      renewed: map['renewed'] == true,
      renewalRequested: map['renewal_requested'] == true,
      finePaid: map['fine_paid'] == true,
      purpose: map['purpose'],
      // Flatten nested book join
      bookTitle: book?['title'],
      bookAuthor: book?['author'],
      bookCoverUrl: book?['cover_url'],
      bookPrice: (book?['price'] as num?)?.toDouble(),
      bookTotalCopies: (book?['total_copies'] as num?)?.toInt(),
      // Flatten nested profile join
      userFullName: profile?['full_name'],
      userStudentId: profile?['student_id'],
      userPhone: profile?['phone'],
      userEmail: profile?['email'],
    );
  }

  /// Whether this loan is past its due date.
  bool get isOverdue =>
      dueDate != null && dueDate!.isBefore(DateTime.now());

  /// Whether this loan is waiting for admin confirmation of a return.
  bool get isPendingReturn => status == 'pending_return';

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is Loan && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() =>
      'Loan(id: $id, bookTitle: $bookTitle, status: $status)';
}
