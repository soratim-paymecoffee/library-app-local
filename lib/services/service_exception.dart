/// A simple, user-friendly exception thrown by service-layer methods.
///
/// Screens can catch this and display [message] directly in a snackbar
/// without exposing raw Supabase/network error details to the user.
class ServiceException implements Exception {
  final String message;
  final Object? cause;

  const ServiceException(this.message, {this.cause});

  @override
  String toString() => message;
}
