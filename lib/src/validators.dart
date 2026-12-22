import 'casts.dart';
import 'exception.dart';

/// Checks a converted value, returning a reason it is unacceptable or `null`.
typedef Validator<T> = String? Function(T value);

/// Fails on `null`, blank text and empty lists, maps or sets.
Validator<Object?> required() => (Object? value) {
      final bool empty = value == null ||
          (value is String && value.trim().isEmpty) ||
          (value is Iterable && value.isEmpty) ||
          (value is Map && value.isEmpty);
      return empty ? 'is required' : null;
    };

/// Fails unless the value lies in the inclusive range [min]..[max].
Validator<num> inRange(num min, num max) => (num value) =>
    value >= min && value <= max ? null : 'must be within the range $min..$max';

/// Fails unless a string, list, map or set holds between [min] and [max]
/// items, inclusive. A string is counted in code points, so an emoji is one.
/// Any other value fails.
Validator<Object?> lengthBetween(int min, int max) {
  RangeError.checkNotNegative(min, 'min');
  RangeError.checkValueInInterval(max, min, max, 'max');
  return (Object? value) {
    final int? length = switch (value) {
      final String text => text.runes.length,
      final Iterable<Object?> items => items.length,
      final Map<Object?, Object?> map => map.length,
      _ => null,
    };
    return length != null && length >= min && length <= max
        ? null
        : 'must have a length within $min..$max';
  };
}

/// Fails unless [pattern] matches somewhere in the text.
Validator<String> matchesPattern(RegExp pattern) => (String value) =>
    pattern.hasMatch(value) ? null : 'must match ${pattern.pattern}';

/// Combines [validators] into one that reports the first failure.
Validator<T> allValid<T>(Iterable<Validator<T>> validators) => (T value) {
      for (final Validator<T> validator in validators) {
        final String? reason = validator(value);
        if (reason != null) return reason;
      }
      return null;
    };

/// Casts [value] with [cast], then runs [validators] on the result.
///
/// The first failing validator throws a [JsonCastException] naming [field]
/// and carrying the raw value. A failing [cast] throws as it always does.
///
/// ```dart
/// asValidated('USD', field: 'ccy', cast: asString,
///     validators: [required(), matchesPattern(RegExp(r'^[A-Z]{3}$'))]);
/// ```
T asValidated<T>(
  Object? value, {
  required String field,
  required JsonCast<T> cast,
  Iterable<Validator<T>> validators = const [],
}) {
  final T converted = cast(value, field: field);
  final String? reason = allValid<T>(validators)(converted);
  if (reason == null) return converted;
  throw JsonCastException(
    field: field,
    value: value,
    expectedType: '$T',
    message: 'Field "$field"="$value" $reason.',
  );
}
