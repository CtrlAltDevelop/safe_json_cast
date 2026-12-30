import 'casts.dart';
import 'exception.dart';

/// Casts an epoch timestamp, as a number or a numeric string, to a UTC
/// [DateTime].
///
/// Unlike [asDateTime], this never parses ISO 8601 text: `'2023-11-14T…'` is
/// rejected, so a field that must be an epoch cannot silently accept a
/// different format. Numeric strings (`'1700000000'`) are read as numbers,
/// which [asDateTime] does not do. With the default [EpochUnit.guess],
/// magnitudes of 1e12 and above are milliseconds, the rest seconds; pass
/// [unit] to remove the guess. Fractions are truncated.
///
/// Throws a [JsonCastException] naming [field] when [value] is not a finite
/// number or the instant is outside what [DateTime] can hold.
DateTime asEpochDateTime(
  Object? value, {
  required String field,
  EpochUnit unit = EpochUnit.guess,
}) {
  final Object? number = value is String ? num.tryParse(value.trim()) : value;
  if (number is num && number.isFinite) {
    try {
      return asDateTime(number, field: field, unit: unit);
    } on JsonCastException {
      // Falls through, to quote the value as it arrived.
    }
  }
  throw JsonCastException.unparsable(
    field: field,
    value: value,
    expectedType: 'epoch DateTime',
  );
}

/// Casts an epoch timestamp to a [DateTime], mapping `null` to `null`.
///
/// See [asEpochDateTime].
DateTime? asNullableEpochDateTime(
  Object? value, {
  required String field,
  EpochUnit unit = EpochUnit.guess,
}) {
  if (value == null) return null;
  return asEpochDateTime(value, field: field, unit: unit);
}
