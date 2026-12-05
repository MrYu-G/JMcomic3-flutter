/// Formats a publication calendar day encoded as Unix seconds in UTC.
/// The API supplies a date, so local time zones must not move it to another day.
String? formatPublicationDate(int? timestamp) {
  // Check before multiplying so an oversized timestamp cannot wrap into range.
  const maxDateTimeSeconds = 8640000000000;
  if (timestamp == null || timestamp <= 0 || timestamp > maxDateTimeSeconds) {
    return null;
  }
  try {
    final date = DateTime.fromMillisecondsSinceEpoch(
      timestamp * 1000,
      isUtc: true,
    );
    String two(int value) => value.toString().padLeft(2, '0');
    final year = date.year.toString().padLeft(4, '0');
    return '$year-${two(date.month)}-${two(date.day)}';
  } on ArgumentError {
    return null;
  }
}
