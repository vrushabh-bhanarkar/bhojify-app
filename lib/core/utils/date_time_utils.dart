import 'package:intl/intl.dart';

/// Indian Standard Time (IST) offset from UTC (+05:30).
const Duration indiaTimezoneOffset = Duration(hours: 5, minutes: 30);

/// Parses server date/time values and normalizes them to the device's local timezone.
///
/// Handles:
/// - `DateTime` instances (converted via `.toLocal()`)
/// - ISO-8601 strings with explicit timezone (`Z`, `+00:00`, `-05:30`, etc.)
/// - Bare MySQL/Laravel UTC timestamps (`YYYY-MM-DD HH:MM:SS`), treated as UTC
///   before converting to local time
/// - Local ISO-8601 strings without timezone suffix (kept in local time)
DateTime parseServerDateTime(dynamic val, {DateTime? fallback}) {
  return parseNullableServerDateTime(val) ?? fallback ?? DateTime.now();
}

DateTime? parseNullableServerDateTime(dynamic val) {
  if (val == null) return null;
  if (val is DateTime) return val.toLocal();

  final raw = val.toString().trim();
  if (raw.isEmpty || raw == 'null') return null;

  // Explicit timezone offset or UTC 'Z' suffix -> parse and convert to local.
  final hasExplicitTz = RegExp(r'(Z|[+-]\d{2}:?\d{2})$', caseSensitive: false).hasMatch(raw);
  if (hasExplicitTz) {
    return DateTime.tryParse(raw)?.toLocal();
  }

  // Space-separated SQL datetime without timezone (e.g. "2026-10-23 11:11:18")
  // returned by the Laravel backend is stored in UTC.
  final isSpaceSqlUtc = RegExp(r'^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}(\.\d+)?$').hasMatch(raw);
  if (isSpaceSqlUtc) {
    final normalizedUtc = '${raw.replaceFirst(' ', 'T')}Z';
    return DateTime.tryParse(normalizedUtc)?.toLocal();
  }

  return DateTime.tryParse(raw)?.toLocal();
}

/// Converts any [DateTime] instant to Indian Standard Time (IST, UTC+05:30)
/// wall-clock fields so `DateFormat` displays IST regardless of device timezone.
DateTime toIndianTime(DateTime dt) {
  return dt.toUtc().add(indiaTimezoneOffset);
}

/// Formats any [DateTime] instant in Indian Standard Time (IST, UTC+05:30).
String formatIndianTime(DateTime dt, {String pattern = 'h:mm a'}) {
  return DateFormat(pattern).format(toIndianTime(dt));
}
