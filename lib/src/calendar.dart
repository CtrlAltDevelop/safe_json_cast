/// Whether [year]-[month]-[day] is a date that exists, rather than one
/// [DateTime] would roll over into the next month.
bool isRealDate(int year, int month, int day) {
  final DateTime date = DateTime.utc(year, month, day);
  return date.month == month && date.day == day;
}
