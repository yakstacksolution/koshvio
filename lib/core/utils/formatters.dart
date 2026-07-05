/// Shared formatting helpers used across the app.
library;

const List<String> _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

final RegExp _thousandsSeparator = RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))');

/// Formats an amount as `Rs. 1,234` with thousands separators.
///
/// The sign is dropped — convey profit/loss through colour or a label instead.
String formatCurrency(double amount) {
  final grouped = amount.abs().round().toString().replaceAllMapped(
    _thousandsSeparator,
    (m) => '${m[1]},',
  );
  return 'Rs. $grouped';
}

/// Formats a date as `07 Jun 2026`.
String formatShortDate(DateTime date) {
  final day = date.day.toString().padLeft(2, '0');
  return '$day ${_months[date.month - 1]} ${date.year}';
}

/// Formats a date as `Jun 2026`.
String formatMonthYear(DateTime date) {
  return '${_months[date.month - 1]} ${date.year}';
}

/// Returns up to two uppercase initials derived from a display name, falling
/// back to the email local-part. Returns `?` when nothing usable is available.
String initialsFrom(String? name, String email) {
  final source = (name != null && name.trim().isNotEmpty)
      ? name.trim()
      : email.split('@').first;
  final parts = source
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) {
    final word = parts.first;
    return word.substring(0, word.length >= 2 ? 2 : 1).toUpperCase();
  }
  return (parts.first[0] + parts.last[0]).toUpperCase();
}
