import 'package:firebase_auth/firebase_auth.dart';

/// Maps any thrown error into a short, user-friendly message suitable for UI.
String friendlyErrorMessage(Object error) {
  if (error is FirebaseAuthException) {
    return _authMessage(error);
  }
  if (error is FirebaseException) {
    switch (error.code) {
      case 'permission-denied':
        return "You don't have permission to do that.";
      case 'unavailable':
        return 'Network unavailable. Check your connection and try again.';
      case 'not-found':
        return 'The requested item no longer exists.';
      case 'deadline-exceeded':
        return 'The request timed out. Please try again.';
    }
    final message = error.message;
    if (message != null && message.trim().isNotEmpty) return message;
  }
  return 'Something went wrong. Please try again.';
}

String _authMessage(FirebaseAuthException error) {
  switch (error.code) {
    case 'invalid-email':
      return 'That email address looks invalid.';
    case 'user-disabled':
      return 'This account has been disabled.';
    case 'user-not-found':
    case 'wrong-password':
    case 'invalid-credential':
      return 'Incorrect email or password.';
    case 'email-already-in-use':
      return 'An account already exists with this email.';
    case 'weak-password':
      return 'Please choose a stronger password (min 6 characters).';
    case 'network-request-failed':
      return 'Network error. Check your connection and try again.';
    case 'too-many-requests':
      return 'Too many attempts. Please try again later.';
    case 'requires-recent-login':
      return 'For security, please sign out and sign in again before making this change.';
    case 'operation-not-allowed':
      return 'Email sign-in is not enabled. Please contact support.';
    default:
      final message = error.message;
      if (message != null && message.trim().isNotEmpty) return message;
      return 'Authentication failed. Please try again.';
  }
}
