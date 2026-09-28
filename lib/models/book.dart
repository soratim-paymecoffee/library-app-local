class Book {
  final String id;
  final String title;
  final String author;
  final String? category;
  final String? description;
  final String? coverUrl;
  final int totalCopies;
  final int availableCopies;
  final String? publisher;
  final int? yearPublished;
  final String? language;
  final int? pages;
  final double? price;
  final String? isbn;
  final String? location;
  final DateTime? createdAt;

  Book({
    required this.id,
    required this.title,
    required this.author,
    this.category,
    this.description,
    this.coverUrl,
    required this.totalCopies,
    required this.availableCopies,
    this.publisher,
    this.yearPublished,
    this.language,
    this.pages,
    this.price,
    this.isbn,
    this.location,
    this.createdAt,
  });

  factory Book.fromMap(Map<String, dynamic> map) {
    return Book(
      id: map['id'],
      title: map['title'],
      author: map['author'],
      category: map['category'],
      description: map['description'],
      coverUrl: map['cover_url'],
      totalCopies: map['total_copies'] ?? 1,
      availableCopies: map['available_copies'] ?? 1,
      publisher: map['publisher'],
      yearPublished: map['year_published'],
      language: map['language'],
      pages: map['pages'],
      price: (map['price'] as num?)?.toDouble(),
      isbn: map['isbn'],
      location: map['location'],
      createdAt: map['created_at'] != null
          ? DateTime.tryParse(map['created_at'])
          : null,
    );
  }

  /// Converts this Book to a map suitable for Supabase insert/update.
  /// Does NOT include `id` or `available_copies` (computed by the DB view).
  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'author': author,
      'category': category,
      'description': description,
      'cover_url': coverUrl,
      'total_copies': totalCopies,
      'publisher': publisher,
      'year_published': yearPublished,
      'language': language,
      'pages': pages,
      'price': price,
      'isbn': isbn,
      'location': location,
    };
  }

  /// Creates a copy with the given fields replaced.
  Book copyWith({
    String? id,
    String? title,
    String? author,
    String? category,
    String? description,
    String? coverUrl,
    int? totalCopies,
    int? availableCopies,
    String? publisher,
    int? yearPublished,
    String? language,
    int? pages,
    double? price,
    String? isbn,
    String? location,
    DateTime? createdAt,
  }) {
    return Book(
      id: id ?? this.id,
      title: title ?? this.title,
      author: author ?? this.author,
      category: category ?? this.category,
      description: description ?? this.description,
      coverUrl: coverUrl ?? this.coverUrl,
      totalCopies: totalCopies ?? this.totalCopies,
      availableCopies: availableCopies ?? this.availableCopies,
      publisher: publisher ?? this.publisher,
      yearPublished: yearPublished ?? this.yearPublished,
      language: language ?? this.language,
      pages: pages ?? this.pages,
      price: price ?? this.price,
      isbn: isbn ?? this.isbn,
      location: location ?? this.location,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is Book && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'Book(id: $id, title: $title, author: $author)';
}