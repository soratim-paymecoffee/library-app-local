# 📚 Library Management System (LibraryApp)

A modern, role-based mobile library management system built with **Flutter** and powered by **Supabase**. Developed as a Year 4 Capstone / Final Year Project.

---

## 📖 Overview

**LibraryApp** bridges the gap between students/members and library administrators. It provides students with seamless access to book catalogs, loan history, personalized recommendations based on academic majors, and real-time fine calculation with mobile payment options. Administrators benefit from a centralized dashboard to track active/overdue loans, manage members and staff, and configure library policies.

---

## ✨ Key Features

### 🎓 For Students & Members
- **Catalog & Search**: Browse books with filtering by categories (Fiction, Science, Programming, History, Business, etc.).
- **Smart Recommendations**: Tailored book recommendations based on the student's declared academic major.
- **My Loans**: Real-time tracking of borrowed books, issue dates, due dates, and return statuses.
- **Fine Calculation & Settlement**:
  - Automatic overdue fee calculation with configurable daily rates.
  - In-app payment modal with QR and local carrier payment support (Smart, Cellcard, Metfone, Seatel).
- **Reminders & Notifications**: Scheduled local alerts for approaching return deadlines.
- **Profile & Library Rules**: View member profile details, student major, and library loan policies.

### 🛡️ For Administrators & Staff
- **Admin Dashboard**: Live statistics showing total inventory, active loans, overdue returns, and registered members.
- **Loan Management**: Review active loans, process book returns, and grant loan extensions.
- **Book Catalog Administration**: Add new titles with cover photos, categories, total copies, and author details.
- **Member Directory**: View all registered library members and their loan statuses.
- **Staff Delegation**: Add new staff members with role assignments.
- **Configurable Settings**: Customize maximum loan durations, fine rates per day, and currency formatting.
- **Audit & Recent Activity**: Activity logs tracking recent borrowings and returns.

### 🔐 Authentication & Deep Linking
- Secure authentication via Supabase Auth (Sign Up, Sign In, Sign Out).
- Password recovery flow with automated deep-link callbacks (`AppLinks`).
- Role-Based Access Control (RBAC) dynamically rendering member vs. admin interfaces.

---

## 🛠️ Tech Stack

- **Framework**: [Flutter](https://flutter.dev/) (Dart 3)
- **Backend & Database**: [Supabase](https://supabase.com/) (Auth, PostgreSQL, Row Level Security, Storage)
- **State Management & Architecture**: Service-oriented architecture with reactive streams (`StreamBuilder`)
- **Key Packages**:
  - `supabase_flutter`: Backend connectivity and authentication.
  - `flutter_local_notifications` & `timezone`: Scheduled reminders and alerts.
  - `cached_network_image`: Smooth image loading and caching for book covers.
  - `lottie` & `shimmer`: Modern animated loaders and placeholder states.
  - `app_links`: Universal & deep linking for password recovery.
  - `image_picker`: Book cover uploads from camera or gallery.
  - `google_fonts`: Typographic styling.

---

## 📁 Project Structure

```text
lib/
├── main.dart                  # Application entry point & deep link initialization
├── supabase_client.dart       # Supabase client configuration
├── models/                    # Data models (Book, Loan, etc.)
│   ├── book.dart
│   └── loan.dart
├── screens/                   # UI Screens organized by module
│   ├── admin/                 # Admin dashboard, active loans, staff & settings
│   ├── auth/                  # Login, Signup, Onboarding, Password recovery
│   ├── books/                 # Book list, details, add book
│   ├── loans/                 # Member loan tracking
│   ├── profile/               # User profile & library rules
│   └── main_nav_screen.dart   # Role-based bottom navigation container
├── services/                  # Business logic & API communication
│   ├── admin_user_service.dart
│   ├── book_service.dart
│   ├── currency_service.dart
│   ├── loan_service.dart
│   ├── notification_service.dart
│   ├── settings_service.dart
│   └── user_service.dart
├── theme/                     # App styling & theme configuration
├── utils/                     # Helpers (Fine calculator, dates, constants)
└── widgets/                   # Reusable UI components (BookCover, PayFineDialog, Shimmer)
```

---

## 🚀 Getting Started

### Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (`^3.12.2` or higher)
- [Dart SDK](https://dart.dev/get-dart)
- Android Studio / VS Code with Flutter extension
- A [Supabase](https://supabase.com/) project

### Installation

1. **Clone the repository**:
   ```bash
   git clone https://github.com/soratim-paymecoffee/library-app-local.git
   cd library_management_app
   ```

2. **Install dependencies**:
   ```bash
   flutter pub get
   ```

3. **Configure Supabase**:
   Update your Supabase credentials in [`lib/supabase_client.dart`](file:///d:/Flutter/year-4-project/library_management_app/lib/supabase_client.dart):
   ```dart
   const supabaseUrl = 'YOUR_SUPABASE_PROJECT_URL';
   const supabaseAnonKey = 'YOUR_SUPABASE_ANON_KEY';
   ```

4. **Run the application**:
   ```bash
   flutter run
   ```

---

## 🧪 Testing

Run unit and widget tests:
```bash
flutter test
```

---

## 📄 License & Academic Note

This project is developed for educational and academic evaluation as a Year 4 University project.
