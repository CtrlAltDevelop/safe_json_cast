import 'casts.dart';
import 'exception.dart';
import 'range.dart';

/// A space, a no-break space and the narrow one French formatting uses.
final RegExp _spaces = RegExp('[ \u00A0\u202F]');

final RegExp _plainDecimal = RegExp(r'^[+-]?(?:\d+\.?\d*|\.\d+)$');

/// Casts a number written with locale grouping, such as `'1.234.567,89'`.
///
/// [asDouble] only understands `,` as a thousands separator. Here the
/// [groupSeparator] and [decimalSeparator] are explicit, so European
/// (`.` and `,`), Swiss (`'`) and space-grouped amounts all read correctly.
/// Whitespace around the text is ignored. A [num] passes through. A
/// [groupSeparator] of `' '` also strips no-break spaces. A
/// [decimalSeparator] of `','` with the default [groupSeparator] means the text
/// is not grouped.
///
/// Throws a [JsonCastException] naming [field] when the text is not a plain
/// decimal once grouping is removed (exponents and repeated decimal
/// separators are rejected), or when it falls outside [min] / [max].
double asLocalizedNum(
  Object? value, {
  required String field,
  String groupSeparator = ',',
  String decimalSeparator = '.',
  num? min,
  num? max,
}) {
  if (value is num) {
    return asDouble(value, field: field, min: min, max: max);
  }
  if (value is String) {
    String text = value.trim();
    // `decimalSeparator: ','` alone meets the default group separator; stripping
    // it first would read '1,5' as 15. `groupSeparator: '.'` alone still groups.
    if (!(groupSeparator == ',' && decimalSeparator == ',')) {
      text = text.replaceAll(
        groupSeparator == ' ' ? _spaces : groupSeparator,
        '',
      );
    }
    final String normalized = text.replaceAll(decimalSeparator, '.');
    if (_plainDecimal.hasMatch(normalized)) {
      final double parsed = double.parse(normalized);
      if (parsed.isFinite) {
        return checkRange(parsed, field, value, 'double', min, max);
      }
    }
  }
  throw JsonCastException.unparsable(
    field: field,
    value: value,
    expectedType: 'localized number',
  );
}

/// Casts a localized number, mapping `null` to `null`.
///
/// See [asLocalizedNum].
double? asNullableLocalizedNum(
  Object? value, {
  required String field,
  String groupSeparator = ',',
  String decimalSeparator = '.',
  num? min,
  num? max,
}) {
  if (value == null) return null;
  return asLocalizedNum(
    value,
    field: field,
    groupSeparator: groupSeparator,
    decimalSeparator: decimalSeparator,
    min: min,
    max: max,
  );
}
