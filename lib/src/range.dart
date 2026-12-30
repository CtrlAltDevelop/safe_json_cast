import 'exception.dart';

/// Rejects [converted] when it falls outside an inclusive bound the caller
/// asked for, quoting the [raw] value the field arrived as.
T checkRange<T extends num>(
  T converted,
  String field,
  Object? raw,
  String expectedType,
  num? min,
  num? max,
) {
  if (min != null && converted < min) {
    throw JsonCastException.outOfRange(
      field: field,
      value: raw,
      expectedType: expectedType,
      bound: max == null ? 'the minimum $min' : 'the range $min..$max',
    );
  }
  if (max != null && converted > max) {
    throw JsonCastException.outOfRange(
      field: field,
      value: raw,
      expectedType: expectedType,
      bound: min == null ? 'the maximum $max' : 'the range $min..$max',
    );
  }
  return converted;
}
