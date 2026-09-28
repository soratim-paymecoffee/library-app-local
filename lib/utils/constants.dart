class AppConstants {
  static const List<String> bookCategories = [
    'Fiction',
    'Non-Fiction',
    'Science',
    'History',
    'Programming',
    'Business',
    'Self-Help',
    'Biography',
    'Education',
    'Other',
  ];

  // Student majors, offered as an optional profile field. Not required at
  // signup — students add this later from their Profile page.
  static const List<String> majors = [
    'Information Technology',
    'Network Administration',
    'Computer Science',
    'Business Administration',
    'Marketing',
    'Accounting',
    'Graphic Design',
    'Nursing',
    'Education',
    'Engineering',
    'Law',
    'Literature',
    'Other',
  ];

  // Maps a major to the closest matching book category, used to power the
  // "Recommended for You" section. Majors without a clean match fall back
  // to a sensible default in bookCategoryForMajor() below.
  static const Map<String, String> majorToCategory = {
    'Information Technology': 'Programming',
    'Network Administration': 'Programming',
    'Computer Science': 'Programming',
    'Business Administration': 'Business',
    'Marketing': 'Business',
    'Accounting': 'Business',
    'Graphic Design': 'Non-Fiction',
    'Nursing': 'Science',
    'Education': 'Education',
    'Engineering': 'Science',
    'Law': 'Non-Fiction',
    'Literature': 'Fiction',
  };

  /// Returns the book category to recommend for a given [major], or null
  /// if there's no sensible mapping (e.g. major is null or 'Other').
  static String? bookCategoryForMajor(String? major) {
    if (major == null || major.isEmpty) return null;
    return majorToCategory[major];
  }
}