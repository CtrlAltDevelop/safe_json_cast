import 'dart:convert';
import 'dart:typed_data';

import 'calendar.dart';
import 'casts.dart';
import 'exception.dart';

/// Casts a JSON object to whichever variant its [discriminator] key names.
///
/// For the payloads that carry their own type. The entry of [variants] under
/// that key's value builds the result, receiving the object and [field]:
///
/// ```dart
/// asUnion<Payment>(
///   json['payment'],
///   field: 'payment',
///   variants: {
///     'card': (json, field) => Card.fromJson(json),
///     'cash': (json, field) => Cash.fromJson(json),
///   },
/// );
/// ```
///
/// The discriminator is matched exactly. Throws a [JsonCastException] naming
/// [field] when [value] is not an object, or `'$field.$discriminator'` when
/// that key is missing or names no variant.
T asUnion<T>(
  Object? value, {
  required String field,
  required Map<String, T Function(Map<String, dynamic> json, String field)>
      variants,
  String discriminator = 'type',
}) {
  final Map<String, dynamic> json = asMap(value, field: field);
  final String path = '$field.$discriminator';
  final String tag = asStrictString(json[discriminator], field: path);
  final T Function(Map<String, dynamic>, String)? build = variants[tag];
  if (build != null) return build(json, field);
  throw JsonCastException(
    field: path,
    value: tag,
    expectedType: 'one of [${variants.keys.join(', ')}]',
    message:
        'Field "$path"="$tag" is not one of [${variants.keys.join(', ')}].',
  );
}

/// Casts to a variant like [asUnion], mapping `null` to `null`.
T? asNullableUnion<T>(
  Object? value, {
  required String field,
  required Map<String, T Function(Map<String, dynamic> json, String field)>
      variants,
  String discriminator = 'type',
}) {
  if (value == null) return null;
  return asUnion<T>(
    value,
    field: field,
    variants: variants,
    discriminator: discriminator,
  );
}

/// Casts [value] with [cast] and requires the result to be in [allowed].
///
/// ```dart
/// asOneOf('10', field: 'size', cast: asInt, allowed: {10, 25, 50}); // 10
/// ```
///
/// Throws a [JsonCastException] naming [field] when it is not.
T asOneOf<T>(
  Object? value, {
  required String field,
  required JsonCast<T> cast,
  required Set<T> allowed,
}) {
  final T converted = cast(value, field: field);
  if (allowed.contains(converted)) return converted;
  throw JsonCastException(
    field: field,
    value: value,
    expectedType: 'one of [${allowed.join(', ')}]',
    message: 'Field "$field"="$value" is not one of [${allowed.join(', ')}].',
  );
}

/// Casts like [asOneOf], mapping `null` to `null`.
T? asNullableOneOf<T>(
  Object? value, {
  required String field,
  required JsonCast<T> cast,
  required Set<T> allowed,
}) {
  if (value == null) return null;
  return asOneOf<T>(value, field: field, cast: cast, allowed: allowed);
}

final RegExp _dateOnly = RegExp(r'^(\d{4})-(\d\d)-(\d\d)$');

/// Casts a `'YYYY-MM-DD'` calendar date to UTC midnight of that day.
///
/// For birthdays, due dates and the like, where a time zone would move the
/// day. A [DateTime] keeps its year, month and day. Text with a time part, or
/// naming a date that does not exist, is rejected.
///
/// Throws a [JsonCastException] naming [field] when [value] is not one.
DateTime asDateOnly(Object? value, {required String field}) {
  if (value is DateTime) {
    return DateTime.utc(value.year, value.month, value.day);
  }
  final RegExpMatch? m =
      value is String ? _dateOnly.firstMatch(value.trim()) : null;
  if (m != null) {
    final int year = int.parse(m.group(1)!);
    final int month = int.parse(m.group(2)!);
    final int day = int.parse(m.group(3)!);
    if (isRealDate(year, month, day)) return DateTime.utc(year, month, day);
  }
  throw JsonCastException.unparsable(
    field: field,
    value: value,
    expectedType: 'date (YYYY-MM-DD)',
  );
}

/// Casts like [asDateOnly], mapping `null` to `null`.
DateTime? asNullableDateOnly(Object? value, {required String field}) {
  if (value == null) return null;
  return asDateOnly(value, field: field);
}

/// A comma is accepted only between groups of three integer digits, so a
/// decimal comma is never mistaken for grouping.
final RegExp _amount = RegExp(
  r'^([+-])?([1-9]\d{0,2}(?:,\d{3})+|\d*)(?:\.(\d*))?$',
);
final RegExp _trailingZeros = RegExp(r'0+$');
final RegExp _leadingZeros = RegExp('^0+');

/// 2^53, the largest integer a JavaScript number holds exactly.
const int _maxExactInt = 9007199254740992;

/// Casts a decimal amount to a whole number of minor units: `'19.99'` is
/// `1999` cents.
///
/// The text is converted digit by digit, never through a [double]. Commas are
/// accepted only as thousands grouping (`'1,234.50'`): unlike [asDouble],
/// `'1,5'` is rejected rather than read as 15. [decimals] is how many places the
/// minor unit has — 2 for dollars, 0 for yen, 3 for dinars — and must be
/// between 0 and 15.
///
/// Throws a [JsonCastException] naming [field] when the value is not a plain
/// decimal, has more non-zero places than [decimals], or exceeds 2^53 minor
/// units: an amount is never rounded or wrapped.
int asMinorUnits(Object? value, {required String field, int decimals = 2}) {
  RangeError.checkValueInInterval(decimals, 0, 15, 'decimals');
  final RegExpMatch? m = value is num || value is String
      ? _amount.firstMatch(value.toString().trim())
      : null;
  if (m != null) {
    final String whole = m.group(2)!.replaceAll(',', '');
    final String fraction = m.group(3) ?? '';
    final String places = fraction.replaceFirst(_trailingZeros, '');
    if (whole.length + fraction.length > 0 && places.length <= decimals) {
      final String digits = '$whole${places.padRight(decimals, '0')}';
      final int? units = int.tryParse('0$digits');
      // On the web 2^53 + 1 parses to 2^53, so the limit is checked as text.
      if (units != null &&
          units <= _maxExactInt &&
          (units < _maxExactInt ||
              digits.replaceFirst(_leadingZeros, '') == '$_maxExactInt')) {
        return m.group(1) == '-' ? -units : units;
      }
    }
  }
  throw JsonCastException.unparsable(
    field: field,
    value: value,
    expectedType: 'amount with at most $decimals decimal places',
  );
}

/// Casts like [asMinorUnits], mapping `null` to `null`.
int? asNullableMinorUnits(
  Object? value, {
  required String field,
  int decimals = 2,
}) {
  if (value == null) return null;
  return asMinorUnits(value, field: field, decimals: decimals);
}

/// Casts a JSON object that may still be encoded: a map, a JSON [String], or
/// UTF-8 bytes (`List<int>`).
///
/// For a response body, a socket frame or an object nested as a string.
///
/// Throws a [JsonCastException] naming [field] when the text cannot be decoded
/// or does not decode to an object. The message never quotes the payload.
Map<String, dynamic> asJsonObject(Object? value, {required String field}) {
  if (value is! String && value is! List<int>) {
    return asMap(value, field: field);
  }
  return asMap(_decodeJson(value!, field, 'a JSON object'), field: field);
}

/// Decodes JSON text or UTF-8 bytes, never quoting the payload in the message.
Object? _decodeJson(Object value, String field, String expectedType) {
  try {
    return jsonDecode(
      value is String ? value : utf8.decode(value as List<int>),
    );
  } on FormatException catch (error) {
    throw JsonCastException(
      field: field,
      value: value,
      expectedType: expectedType,
      message: 'Field "$field" is not valid JSON: ${error.message}.',
    );
  }
}

/// Casts a JSON array that may still be encoded: a list, a JSON [String], or
/// UTF-8 bytes (a [Uint8List]).
///
/// The array counterpart of [asJsonObject], for a response body that is a list
/// or a list nested as a string.
///
/// Throws a [JsonCastException] naming [field] when the text cannot be decoded
/// or does not decode to an array.
List<dynamic> asJsonArray(Object? value, {required String field}) {
  Object? decoded = value;
  if (value is String || value is Uint8List) {
    decoded = _decodeJson(value!, field, 'a JSON array');
  }
  if (decoded is List) return decoded;
  throw JsonCastException.wrongType(
    field: field,
    value: decoded,
    expectedType: 'a JSON array',
  );
}

/// Casts like [asJsonArray], mapping `null` to `null`.
List<dynamic>? asNullableJsonArray(Object? value, {required String field}) {
  if (value == null) return null;
  return asJsonArray(value, field: field);
}

/// Casts like [asJsonObject], mapping `null` to `null`.
Map<String, dynamic>? asNullableJsonObject(
  Object? value, {
  required String field,
}) {
  if (value == null) return null;
  return asJsonObject(value, field: field);
}

final RegExp _uuid = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
);

/// Casts a decimal number to clean text without ever going through a [double],
/// for arbitrary-precision types and exact storage.
///
/// `' +1,234.500 '` is `'1234.500'`: grouping commas, a `+` and leading zeros
/// go, and trailing zeros stay. Commas are accepted only as thousands
/// grouping, as in [asMinorUnits]. A [num] is rendered with `toString()`, and
/// rejected if that needs an exponent.
///
/// Throws a [JsonCastException] naming [field] when [value] is not a plain
/// decimal.
String asDecimalString(Object? value, {required String field}) {
  final RegExpMatch? m = value is num || value is String
      ? _amount.firstMatch(value.toString().trim())
      : null;
  if (m != null) {
    final String whole =
        m.group(2)!.replaceAll(',', '').replaceFirst(_leadingZeros, '');
    final String fraction = m.group(3) ?? '';
    if (m.group(2)!.isNotEmpty || fraction.isNotEmpty) {
      return '${m.group(1) == '-' ? '-' : ''}${whole.isEmpty ? '0' : whole}'
          '${fraction.isEmpty ? '' : '.$fraction'}';
    }
  }
  throw JsonCastException.unparsable(
    field: field,
    value: value,
    expectedType: 'decimal',
  );
}

/// Casts like [asDecimalString], mapping `null` to `null`.
String? asNullableDecimalString(Object? value, {required String field}) {
  if (value == null) return null;
  return asDecimalString(value, field: field);
}

/// Casts a hyphenated UUID of any version, returned in lowercase.
///
/// Throws a [JsonCastException] naming [field] when [value] is not one.
String asUuid(Object? value, {required String field}) {
  if (value is String) {
    final String text = value.toLowerCase();
    if (_uuid.hasMatch(text)) return text;
  }
  throw JsonCastException.unparsable(
    field: field,
    value: value,
    expectedType: 'UUID',
  );
}

/// Casts like [asUuid], mapping `null` to `null`.
String? asNullableUuid(Object? value, {required String field}) {
  if (value == null) return null;
  return asUuid(value, field: field);
}
