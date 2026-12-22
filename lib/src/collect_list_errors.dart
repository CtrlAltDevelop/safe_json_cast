import 'casts.dart';
import 'exception.dart';

/// The outcome of [collectListErrors]: the elements that converted and every
/// failure, both unmodifiable.
class ListCastReport<T> {
  /// Creates a report from [values] and [errors].
  ListCastReport(List<T> values, List<JsonCastException> errors)
      : values = List<T>.unmodifiable(values),
        errors = List<JsonCastException>.unmodifiable(errors);

  /// The elements that converted, in input order.
  final List<T> values;

  /// One exception per element that failed, in input order.
  final List<JsonCastException> errors;

  /// Whether every element converted.
  bool get isValid => errors.isEmpty;
}

/// Casts every element of a list and reports all failures, not just the first.
///
/// [asList] stops at the first bad element. Here each element is cast with the
/// field `'$field[index]'`, a failure is recorded and the walk continues, so a
/// bad batch is reported in one pass:
///
/// ```dart
/// final report = collectListErrors(json['trades'], field: 'trades', element: asInt);
/// // report.errors.map((e) => e.field) -> ['trades[1]', 'trades[3]']
/// ```
///
/// A value that is not a list yields a single error for [field] and no values.
ListCastReport<T> collectListErrors<T>(
  Object? value, {
  required String field,
  required JsonCast<T> element,
}) {
  if (value is! List) {
    return ListCastReport<T>(<T>[], <JsonCastException>[
      JsonCastException.wrongType(
        field: field,
        value: value,
        expectedType: 'List',
      ),
    ]);
  }
  final List<T> values = <T>[];
  final List<JsonCastException> errors = <JsonCastException>[];
  for (int index = 0; index < value.length; index++) {
    try {
      values.add(element(value[index], field: '$field[$index]'));
    } on JsonCastException catch (error) {
      errors.add(error);
    }
  }
  return ListCastReport<T>(values, errors);
}
