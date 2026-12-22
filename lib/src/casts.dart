import 'calendar.dart';
import 'exception.dart';

/// The shape every cast in this package has: a raw JSON value in, a [T] out,
/// and the name of the field to quote when it fails.
///
/// Named so a cast can be passed around — to [SafeJsonMap.castAt], or as a
/// value in the map [SafeJsonMap.collectErrors] takes.
typedef JsonCast<T> = T Function(Object? value, {required String field});

/// How a numeric epoch timestamp should be read by [asDateTime].
enum EpochUnit {
  /// Read the number as whole seconds since the Unix epoch.
  seconds,

  /// Read the number as milliseconds since the Unix epoch.
  milliseconds,

  /// Read the number as microseconds since the Unix epoch.
  microseconds,

  /// Pick between [seconds] and [milliseconds] by magnitude: 1e12 and above is
  /// milliseconds, anything smaller is seconds. The default, and a heuristic —
  /// see [asDateTime].
  guess,
}

/// What [asDateTime] should do with an ISO 8601 string that names no time
/// zone — `'2026-08-23T09:15:00'`, or a bare `'2026-08-23'`.
///
/// Such a timestamp means nothing on its own, and [DateTime.parse] reads it in
/// the machine's zone, so the same payload becomes a different instant on a
/// laptop in Tehran and a server in UTC. Which of these is right depends on
/// the API, so there is no safe default — [local] is the one Dart already
/// gives, kept so the behaviour does not change under anyone.
enum MissingZone {
  /// Read it in the machine's local zone, as [DateTime.parse] does.
  local,

  /// Read the same wall clock as UTC. The right choice for an API that means
  /// UTC and simply does not write the `Z`.
  utc,

  /// Refuse it, naming the field. For an API where a zone-less timestamp is a
  /// bug rather than a convention.
  reject,
}

/// One trailing time-zone designator: `Z`, `+03`, `+0330` or `-05:00`.
final RegExp _zoneSuffix = RegExp(r'(?:[Zz]|[+-]\d{2}:?(?:\d{2})?)$');

/// Where the time part of an ISO 8601 string starts, so a zone designator is
/// never confused with the date's own hyphens.
final RegExp _timeSeparator = RegExp('[Tt ]');

/// Whether [text] states a time zone at all.
///
/// A date with no time part — `'2026-08-23'` — states none either, and is as
/// ambiguous as a zone-less time.
bool _hasZone(String text) {
  final int separator = text.indexOf(_timeSeparator);
  return separator != -1 && _zoneSuffix.hasMatch(text.substring(separator));
}

/// The date and clock fields of the strings [DateTime.parse] accepts.
final RegExp _dateFields = RegExp(
  r'^([+-]?\d{4,6})-?(\d\d)-?(\d\d)'
  r'(?:[ T](\d\d)(?::?(\d\d)(?::?(\d\d)(?:[.,](\d+))?)?)?)?',
);

final RegExp _nonZeroDigit = RegExp('[1-9]');

/// Whether every field of [text] is in range. [DateTime.parse] rolls an
/// impossible one over, turning February 30 into March 2.
bool _fieldsInRange(String text) {
  final RegExpMatch? m = _dateFields.firstMatch(text);
  if (m == null) return true;
  int part(int group) => int.parse(m.group(group) ?? '0');
  final int hour = part(4);
  final int minute = part(5);
  final int second = part(6);
  // ISO 8601 allows 24:00:00 as the end of a day, and 60 for a leap second.
  final bool endOfDay = hour == 24 &&
      minute == 0 &&
      second == 0 &&
      !(m.group(7)?.contains(_nonZeroDigit) ?? false);
  return isRealDate(part(1), part(2), part(3)) &&
      (hour < 24 || endOfDay) &&
      minute < 60 &&
      second <= 60;
}

/// Whether [value] truncates to an [int] without being clamped. 2^63 is written
/// as a double so the bound also compiles to JavaScript.
bool _fitsInt(num value) =>
    value >= -9223372036854775808.0 && value < 9223372036854775808.0;

/// Rejects [converted] when it falls outside an inclusive bound the caller
/// asked for, quoting the [raw] value the field arrived as.
T _checkRange<T extends num>(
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

/// Strips grouping commas and surrounding whitespace from [text], without
/// allocating when there is nothing to strip — the common case for a numeric
/// field that arrived as a plain string.
String _normalizeNumber(String text) {
  final String trimmed = text.trim();
  return trimmed.contains(',') ? trimmed.replaceAll(',', '') : trimmed;
}

/// Parses [text] as a decimal number after stripping grouping commas and
/// surrounding whitespace, or returns `null` when it is not one — or is not
/// finite, so `'NaN'`, `'Infinity'` and `'1e999'` never get through.
double? _parseFinite(String text) {
  final double? parsed = double.tryParse(_normalizeNumber(text));
  return parsed != null && parsed.isFinite ? parsed : null;
}

/// The largest magnitude of epoch seconds, milliseconds and microseconds that
/// [DateTime] accepts, which is 100,000,000 days either side of the epoch.
const int _maxEpochSeconds = 8640000000000;
const int _maxEpochMillis = 8640000000000000;

/// The largest number of microseconds [asDuration] accepts: 2^53, the most a
/// JavaScript number holds exactly, so a value reads the same on every platform.
const int _maxDurationMicros = 9007199254740992;

/// Casts a raw JSON value to a non-null [String].
///
/// A [String] passes through untouched. Any other non-null value is rendered
/// with `toString()`, so a numeric id arriving as `12` yields `'12'`. Only
/// `null` is rejected.
///
/// Throws a [FormatException] naming [field] when [value] is `null`.
String asString(Object? value, {required String field}) {
  if (value is String) return value;
  if (value != null) return value.toString();
  throw JsonCastException.nullValue(field: field, expectedType: 'String');
}

/// Casts a raw JSON value to a [String], mapping `null` to `null`.
///
/// See [asString] for how non-null values are converted.
String? asNullableString(Object? value, {required String field}) {
  if (value == null) return null;
  return asString(value, field: field);
}

/// Casts a raw JSON value to a [String] with one leading and one trailing
/// `/` removed.
///
/// Intended for URL fragments that a server may or may not send with
/// separators attached, so they can be joined without doubling up:
///
/// ```dart
/// asCleanUrl('/v1/markets/', field: 'markets'); // 'v1/markets'
/// ```
///
/// Only a single separator is stripped from each end. Throws a
/// [FormatException] naming [field] when [value] is `null`.
String asCleanUrl(Object? value, {required String field}) {
  var url = asString(value, field: field);
  if (url.startsWith('/')) url = url.substring(1);
  if (url.endsWith('/')) url = url.substring(0, url.length - 1);
  return url;
}

/// Casts a raw JSON value to a [String] with its outer `/` separators
/// removed, mapping `null` to `null`.
///
/// See [asCleanUrl].
String? asNullableCleanUrl(Object? value, {required String field}) {
  if (value == null) return null;
  return asCleanUrl(value, field: field);
}

/// Casts a raw JSON value to a non-null [double].
///
/// Accepts any [num], and a [String] holding a decimal number — surrounding
/// whitespace and grouping commas are removed first, so `' 1,234.5 '` parses.
/// This is the cast to use for money and quantities, which exchange APIs
/// routinely send as strings to preserve precision.
///
/// Pass [min] or [max] to reject a value that converts cleanly but cannot be
/// right — a negative quantity, a percentage above 100 — at the parse site
/// rather than wherever it is first used. The bounds are inclusive and are
/// checked after conversion.
///
/// `NaN` and the infinities are rejected, whether they arrive as a number or as
/// text such as `'NaN'` or `'1e999'` — they parse cleanly, sail through every
/// bound, and surface later as a blank chart.
///
/// Throws a [FormatException] naming [field] and quoting the value when it
/// cannot be parsed.
double asDouble(Object? value, {required String field, num? min, num? max}) {
  if (value is num && value.isFinite) {
    return _checkRange(value.toDouble(), field, value, 'double', min, max);
  }
  if (value is String) {
    final parsed = _parseFinite(value);
    if (parsed != null) {
      return _checkRange(parsed, field, value, 'double', min, max);
    }
  }
  throw JsonCastException.unparsable(
    field: field,
    value: value,
    expectedType: 'double',
  );
}

/// Casts a raw JSON value to a [double], mapping `null` to `null`.
///
/// See [asDouble].
double? asNullableDouble(
  Object? value, {
  required String field,
  num? min,
  num? max,
}) {
  if (value == null) return null;
  return asDouble(value, field: field, min: min, max: max);
}

/// Casts a raw JSON value to a non-null [int].
///
/// An [int] passes through. Any other [num] is truncated toward zero. A
/// [String] is parsed as a decimal number — grouping commas and surrounding
/// whitespace are removed — and then truncated, so `'1,024.9'` yields `1024`.
/// A string of plain digits is read as an integer directly, so a long id keeps
/// every digit rather than being rounded through a [double].
///
/// `NaN` and the infinities are rejected, as they are by [asDouble], and so is
/// a number outside the 64-bit range rather than being clamped to it.
///
/// Pass [min] or [max] to reject a value that converts cleanly but cannot be
/// right — a negative quantity, a percentage above 100 — at the parse site
/// rather than wherever it is first used. The bounds are inclusive and are
/// checked after conversion.
///
/// Throws a [FormatException] naming [field] and quoting the value when it
/// cannot be parsed.
int asInt(Object? value, {required String field, num? min, num? max}) {
  if (value is int) return _checkRange(value, field, value, 'int', min, max);
  if (value is num && _fitsInt(value)) {
    return _checkRange(value.toInt(), field, value, 'int', min, max);
  }
  if (value is String) {
    final String text = _normalizeNumber(value);
    final int? exact = int.tryParse(text);
    if (exact != null) {
      return _checkRange(exact, field, value, 'int', min, max);
    }
    final double? parsed = _parseFinite(text);
    if (parsed != null && _fitsInt(parsed)) {
      return _checkRange(parsed.toInt(), field, value, 'int', min, max);
    }
  }
  throw JsonCastException.unparsable(
    field: field,
    value: value,
    expectedType: 'int',
  );
}

/// Casts a raw JSON value to an [int], mapping `null` to `null`.
///
/// See [asInt].
int? asNullableInt(Object? value, {required String field, num? min, num? max}) {
  if (value == null) return null;
  return asInt(value, field: field, min: min, max: max);
}

/// Casts a raw JSON value to a non-null [bool].
///
/// A [bool] passes through. A [num] is true when non-zero, except `NaN`, which
/// is rejected rather than read as true. A [String] is
/// matched case-insensitively against `true`/`t`/`1`/`yes`/`y` and
/// `false`/`f`/`0`/`no`/`n`.
///
/// Throws a [FormatException] naming [field] and quoting the value when it
/// matches none of those.
bool asBool(Object? value, {required String field}) {
  if (value is bool) return value;
  if (value is num && !value.isNaN) return value != 0;
  if (value is String) {
    switch (value.trim().toLowerCase()) {
      case 'true' || 't' || '1' || 'yes' || 'y':
        return true;
      case 'false' || 'f' || '0' || 'no' || 'n':
        return false;
    }
  }
  throw JsonCastException.unparsable(
    field: field,
    value: value,
    expectedType: 'bool',
  );
}

/// Casts a raw JSON value to a [bool], mapping `null` to `null`.
///
/// See [asBool].
bool? asNullableBool(Object? value, {required String field}) {
  if (value == null) return null;
  return asBool(value, field: field);
}

/// Casts a raw JSON value to a non-null [DateTime].
///
/// A [DateTime] passes through. A [String] is read with [DateTime.parse], so
/// ISO 8601 works and the result keeps whatever zone the text specified.
/// When the text specifies none, [missingZone] decides — see [MissingZone],
/// and note that the default keeps Dart's own behaviour of reading it in the
/// machine's local zone. A
/// [num] is treated as a Unix epoch offset and always yields a UTC
/// [DateTime]: values of 1e12 and above are read as milliseconds, smaller ones
/// as seconds.
///
/// Pass [unit] to skip the guess when the API's unit is known — that is the
/// safer choice for any timestamp that may fall near the boundary below, and
/// the only way to read microsecond epochs.
///
/// That threshold is a heuristic. It reads any second-precision timestamp
/// after 33658-09-27 as milliseconds, and any millisecond-precision timestamp
/// before 2001-09-09 as seconds. If your API's unit is known, prefer
/// [asInt] and construct the [DateTime] yourself.
///
/// Text naming a date or time that does not exist, such as `'2026-02-30'` or
/// an hour of 25, is rejected rather than rolled over.
///
/// A number that is not finite, or that lands outside the 100,000,000 days
/// either side of the epoch a [DateTime] can hold, is rejected with the same
/// exception rather than the [RangeError] the constructor would raise.
///
/// Throws a [FormatException] naming [field] and quoting the value when it
/// cannot be parsed.
DateTime asDateTime(
  Object? value, {
  required String field,
  EpochUnit unit = EpochUnit.guess,
  MissingZone missingZone = MissingZone.local,
}) {
  if (value is DateTime) return value;
  if (value is String) {
    final String text = value.trim();
    final DateTime? parsed = DateTime.tryParse(text);
    if (parsed != null && _fieldsInRange(text)) {
      if (_hasZone(text)) return parsed;
      switch (missingZone) {
        case MissingZone.local:
          return parsed;
        case MissingZone.utc:
          // Parsed again as UTC: converting the local result would keep the
          // hour a DST gap had already shifted.
          return DateTime.parse(
            text.contains(_timeSeparator) ? '${text}Z' : '${text}T00Z',
          );
        case MissingZone.reject:
          throw JsonCastException(
            field: field,
            value: value,
            expectedType: 'DateTime',
            message:
                'Field "$field"="$value" names no time zone, so the instant '
                'it means depends on where this code runs.',
          );
      }
    }
  }
  if (value is num && _fitsInt(value)) {
    final int epoch = value.toInt();
    final EpochUnit resolved = unit == EpochUnit.guess
        ? (epoch.abs() >= 1000000000000
            ? EpochUnit.milliseconds
            : EpochUnit.seconds)
        : unit;
    switch (resolved) {
      case EpochUnit.seconds when epoch.abs() <= _maxEpochSeconds:
        return DateTime.fromMillisecondsSinceEpoch(epoch * 1000, isUtc: true);
      case EpochUnit.milliseconds when epoch.abs() <= _maxEpochMillis:
        return DateTime.fromMillisecondsSinceEpoch(epoch, isUtc: true);
      case EpochUnit.microseconds when epoch.abs() <= _maxEpochMillis * 1000:
        return DateTime.fromMicrosecondsSinceEpoch(epoch, isUtc: true);
      case _:
        break;
    }
  }
  throw JsonCastException.unparsable(
    field: field,
    value: value,
    expectedType: 'DateTime',
  );
}

/// Casts a raw JSON value to a [DateTime], mapping `null` to `null`.
///
/// See [asDateTime].
DateTime? asNullableDateTime(
  Object? value, {
  required String field,
  EpochUnit unit = EpochUnit.guess,
  MissingZone missingZone = MissingZone.local,
}) {
  if (value == null) return null;
  return asDateTime(value, field: field, unit: unit, missingZone: missingZone);
}

/// Casts a raw JSON value to a non-null JSON object.
///
/// Use it to hand a nested object to another `fromJson` without an unchecked
/// `as Map<String, dynamic>`, which would otherwise fail far from the field
/// that caused it.
///
/// Throws a [FormatException] naming [field] when [value] is not a map keyed
/// by [String].
Map<String, dynamic> asMap(Object? value, {required String field}) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) {
    // A map decoded from a non-JSON source, or one that lost its type
    // argument, still qualifies as long as every key is a String.
    if (value.keys.every((Object? key) => key is String)) {
      return value.cast<String, dynamic>();
    }
  }
  throw JsonCastException.wrongType(
    field: field,
    value: value,
    expectedType: 'a JSON object',
  );
}

/// Casts a raw JSON value to a JSON object, mapping `null` to `null`.
///
/// See [asMap].
Map<String, dynamic>? asNullableMap(Object? value, {required String field}) {
  if (value == null) return null;
  return asMap(value, field: field);
}

/// Casts a raw JSON value to a non-null [List], converting each element with
/// [element].
///
/// [element] receives the raw element and an indexed field name — `'trades[3]'`
/// for the fourth entry of `trades` — so a cast failure inside the list still
/// says which entry broke:
///
/// ```dart
/// asList(
///   json['changeLogs'],
///   field: 'changeLogs',
///   element: (raw, field) => ChangeLog.fromJson(asMap(raw, field: field)),
/// );
/// ```
///
/// The result is fixed-length unless [growable] is set.
///
/// Throws a [FormatException] naming [field] when [value] is not a list.
List<T> asList<T>(
  Object? value, {
  required String field,
  required T Function(Object? element, String field) element,
  bool growable = false,
}) {
  if (value is! List) {
    throw JsonCastException.wrongType(
      field: field,
      value: value,
      expectedType: 'a JSON array',
    );
  }
  return List<T>.generate(
    value.length,
    (int index) => element(value[index], '$field[$index]'),
    growable: growable,
  );
}

/// Casts a raw JSON value to a [List], mapping `null` to `null`.
///
/// See [asList].
List<T>? asNullableList<T>(
  Object? value, {
  required String field,
  required T Function(Object? element, String field) element,
  bool growable = false,
}) {
  if (value == null) return null;
  return asList<T>(value, field: field, element: element, growable: growable);
}

/// Casts a raw JSON value to a non-null [num].
///
/// A [num] passes through with its own subtype intact — an `int` stays an
/// `int` — and a numeric [String] is parsed, grouping commas and surrounding
/// whitespace removed first. Use it when a field is genuinely either, and
/// rounding it through [asDouble] or [asInt] would lose something.
///
/// `NaN` and the infinities are rejected, as they are by [asDouble].
///
/// Throws a [JsonCastException] naming [field] and quoting the value when it
/// cannot be parsed.
num asNum(Object? value, {required String field, num? min, num? max}) {
  if (value is num && value.isFinite) {
    return _checkRange(value, field, value, 'num', min, max);
  }
  if (value is String) {
    final num? parsed = num.tryParse(_normalizeNumber(value));
    if (parsed != null && parsed.isFinite) {
      return _checkRange(parsed, field, value, 'num', min, max);
    }
  }
  throw JsonCastException.unparsable(
    field: field,
    value: value,
    expectedType: 'num',
  );
}

/// Casts a raw JSON value to a [num], mapping `null` to `null`.
///
/// See [asNum].
num? asNullableNum(Object? value, {required String field, num? min, num? max}) {
  if (value == null) return null;
  return asNum(value, field: field, min: min, max: max);
}

/// Casts a raw JSON value to a non-null [BigInt].
///
/// An integral [num] and an integer [String] both convert — grouping commas
/// and surrounding whitespace are removed. This is the cast for identifiers
/// and balances that overflow a Dart [int] on the web, where `int` is a
/// double: a 19-digit order id survives here and does not there.
///
/// A non-integral value is rejected rather than truncated, since silently
/// dropping a fraction from a quantity is the kind of loss this package
/// exists to make loud.
///
/// Throws a [JsonCastException] naming [field] and quoting the value when it
/// cannot be parsed.
BigInt asBigInt(Object? value, {required String field}) {
  if (value is BigInt) return value;
  if (value is int) return BigInt.from(value);
  if (value is num && value == value.roundToDouble() && value.isFinite) {
    return BigInt.from(value);
  }
  if (value is String) {
    final parsed = BigInt.tryParse(_normalizeNumber(value));
    if (parsed != null) return parsed;
  }
  throw JsonCastException.unparsable(
    field: field,
    value: value,
    expectedType: 'BigInt',
  );
}

/// Casts a raw JSON value to a [BigInt], mapping `null` to `null`.
///
/// See [asBigInt].
BigInt? asNullableBigInt(Object? value, {required String field}) {
  if (value == null) return null;
  return asBigInt(value, field: field);
}

/// Casts a raw JSON value to a non-null [Uri].
///
/// A [Uri] passes through. A [String] is read with [Uri.tryParse] after
/// trimming, so the malformed ones fail here rather than at the request that
/// would have used them.
///
/// Throws a [JsonCastException] naming [field] and quoting the value when it
/// cannot be parsed.
Uri asUri(Object? value, {required String field}) {
  if (value is Uri) return value;
  if (value is String) {
    final parsed = Uri.tryParse(value.trim());
    if (parsed != null) return parsed;
  }
  throw JsonCastException.unparsable(
    field: field,
    value: value,
    expectedType: 'Uri',
  );
}

/// Casts a raw JSON value to a [Uri], mapping `null` to `null`.
///
/// See [asUri].
Uri? asNullableUri(Object? value, {required String field}) {
  if (value == null) return null;
  return asUri(value, field: field);
}

/// Casts a raw JSON value to one of the enum [values], matching by name.
///
/// The value is read as a [String] and compared against `EnumName.name`,
/// case-insensitively and ignoring surrounding whitespace, so `'FILLED'`,
/// `'filled'` and `'Filled'` all reach `OrderStatus.filled`. Pass [wireNames]
/// when the API's spelling differs from Dart's — a map from the wire value to
/// the enum entry, consulted first and matched case-insensitively too:
///
/// ```dart
/// asEnum(
///   json['status'],
///   field: 'status',
///   values: OrderStatus.values,
///   wireNames: const {'PARTIALLY_FILLED': OrderStatus.partiallyFilled},
/// );
/// ```
///
/// Throws a [JsonCastException] naming [field], quoting the value and listing
/// the accepted names when nothing matches.
T asEnum<T extends Enum>(
  Object? value, {
  required String field,
  required List<T> values,
  Map<String, T> wireNames = const {},
}) {
  if (value is T) return value;
  final name = asString(value, field: field).trim().toLowerCase();
  for (final MapEntry<String, T> entry in wireNames.entries) {
    if (entry.key.toLowerCase() == name) return entry.value;
  }
  for (final T candidate in values) {
    // Enum names are ASCII, so lowercasing keeps the length: compare that
    // first and only the likely match pays for a new string.
    if (candidate.name.length == name.length &&
        candidate.name.toLowerCase() == name) {
      return candidate;
    }
  }
  final String accepted = <String>[
    ...wireNames.keys,
    ...values.map((T candidate) => candidate.name),
  ].join(', ');
  throw JsonCastException(
    field: field,
    value: value,
    expectedType: 'one of [$accepted]',
    message: 'Field "$field"="$value" is not one of [$accepted].',
  );
}

/// Casts a raw JSON value to one of the enum [values], mapping `null` to
/// `null`.
///
/// See [asEnum].
T? asNullableEnum<T extends Enum>(
  Object? value, {
  required String field,
  required List<T> values,
  Map<String, T> wireNames = const {},
}) {
  if (value == null) return null;
  return asEnum<T>(value, field: field, values: values, wireNames: wireNames);
}

/// Casts a raw JSON value to a non-null map with [String] keys, converting
/// each entry's value with [entry].
///
/// For the objects an API uses as a dictionary rather than a record — a
/// balance per asset, a label per locale — where the keys are data and cannot
/// be spelled out in a model. [entry] receives the raw value and a keyed
/// field name — `'balances.BTC'` — so a failure inside still says which entry
/// broke.
///
/// ```dart
/// asMapOf<double>(
///   json['balances'],
///   field: 'balances',
///   entry: (raw, field) => asDouble(raw, field: field),
/// );
/// ```
///
/// Throws a [JsonCastException] naming [field] when [value] is not a JSON
/// object.
Map<String, T> asMapOf<T>(
  Object? value, {
  required String field,
  required T Function(Object? value, String field) entry,
}) {
  final Map<String, dynamic> raw = asMap(value, field: field);
  return <String, T>{
    for (final MapEntry<String, dynamic> e in raw.entries)
      e.key: entry(e.value, '$field.${e.key}'),
  };
}

/// Casts a raw JSON value to a map with [String] keys, mapping `null` to
/// `null`.
///
/// See [asMapOf].
Map<String, T>? asNullableMapOf<T>(
  Object? value, {
  required String field,
  required T Function(Object? value, String field) entry,
}) {
  if (value == null) return null;
  return asMapOf<T>(value, field: field, entry: entry);
}

/// Runs [cast] and returns `null` instead of throwing when it fails.
///
/// The escape hatch for the field that really is allowed a default. Keeping
/// the fallback at the call site leaves it visible, unlike a cast that
/// swallows the failure internally:
///
/// ```dart
/// final double fee = tryCast(() => json.asDouble('fee')) ?? 0;
/// ```
///
/// Only a [FormatException] — which every cast here throws — is caught.
/// Anything else propagates.
T? tryCast<T>(T Function() cast) {
  try {
    return cast();
  } on FormatException {
    return null;
  }
}

/// How a numeric value should be read by [asDuration].
enum DurationUnit {
  /// Read the number as whole seconds.
  seconds,

  /// Read the number as milliseconds.
  milliseconds,

  /// Read the number as microseconds.
  microseconds,

  /// Read the number as whole minutes.
  minutes,
}

/// Casts a raw JSON value to a non-null [String], rejecting anything that is
/// not already one.
///
/// The strict counterpart to [asString], which renders any non-null value with
/// `toString()` and so cannot catch a type drift on its own. Use this one where
/// a number arriving in place of a string is a bug worth hearing about rather
/// than something to paper over.
///
/// Throws a [JsonCastException] naming [field] when [value] is not a [String].
String asStrictString(Object? value, {required String field}) {
  if (value is String) return value;
  throw JsonCastException.wrongType(
    field: field,
    value: value,
    expectedType: 'String',
  );
}

/// Casts a raw JSON value to a [String] without coercion, mapping `null` to
/// `null`.
///
/// See [asStrictString].
String? asNullableStrictString(Object? value, {required String field}) {
  if (value == null) return null;
  return asStrictString(value, field: field);
}

/// Casts a raw JSON value to a [String] that is not empty once trimmed.
///
/// An API that sends `""` for a missing id is claiming to have sent one, and
/// the empty string then travels as far as any other bad value would. This
/// rejects it where it arrives. The returned string is the original, trimmed
/// only if [trim] is set.
///
/// See [asString] for how non-null values are converted.
///
/// Throws a [JsonCastException] naming [field] when the value is `null`, or is
/// empty or whitespace-only.
String asNonEmptyString(
  Object? value, {
  required String field,
  bool trim = false,
}) {
  final String text = asString(value, field: field);
  if (text.trim().isEmpty) {
    throw JsonCastException(
      field: field,
      value: value,
      expectedType: 'a non-empty String',
      message: 'Field "$field" is empty, expected a non-empty String.',
    );
  }
  return trim ? text.trim() : text;
}

/// Casts a raw JSON value to a non-empty [String], mapping `null` to `null`.
///
/// An empty string is still rejected rather than folded into `null`, since the
/// two say different things about the payload. Reach for
/// `tryCast(() => asNonEmptyString(...))` when you would rather have the
/// `null`.
///
/// See [asNonEmptyString].
String? asNullableNonEmptyString(
  Object? value, {
  required String field,
  bool trim = false,
}) {
  if (value == null) return null;
  return asNonEmptyString(value, field: field, trim: trim);
}

/// Casts a raw JSON value to a non-null [String] that matches [pattern].
///
/// For fields whose shape is part of the contract — a symbol, a currency
/// code, an id with a known format — where a value that converts but doesn't
/// match is as wrong as one that doesn't convert at all.
///
/// Throws a [JsonCastException] naming [field] when the value is `null` or
/// does not match [pattern] once converted with [asString].
String asMatchingString(
  Object? value, {
  required String field,
  required RegExp pattern,
}) {
  final String text = asString(value, field: field);
  if (!pattern.hasMatch(text)) {
    throw JsonCastException(
      field: field,
      value: value,
      expectedType: 'a String matching $pattern',
      message: 'Field "$field"="$text" does not match $pattern.',
    );
  }
  return text;
}

/// Casts a raw JSON value to a [String] matching [pattern], mapping `null` to
/// `null`.
///
/// See [asMatchingString].
String? asNullableMatchingString(
  Object? value, {
  required String field,
  required RegExp pattern,
}) {
  if (value == null) return null;
  return asMatchingString(value, field: field, pattern: pattern);
}

/// Casts a raw JSON value to a non-null [Duration].
///
/// A [Duration] passes through. A [num] is read in [unit], which defaults to
/// seconds — the unit an API means by `expiresIn` or `ttl` — and a numeric
/// [String] is parsed the same way, so `"3600"` and `3600` agree. Fractional
/// values are kept to microsecond precision, so `1.5` seconds is 1500ms.
///
/// There is no guess here of the kind [asDateTime] makes: a duration carries
/// no magnitude that would give its unit away, so the caller states it.
///
/// `NaN`, the infinities and anything past 2^53 microseconds — about 285 years,
/// the most a JavaScript number holds exactly — are rejected rather than
/// wrapped or clamped.
///
/// Throws a [JsonCastException] naming [field] and quoting the value when it
/// cannot be parsed.
Duration asDuration(
  Object? value, {
  required String field,
  DurationUnit unit = DurationUnit.seconds,
}) {
  if (value is Duration) return value;
  final num? amount = value is num
      ? value
      : value is String
          ? num.tryParse(_normalizeNumber(value))
          : null;
  if (amount != null && amount.isFinite) {
    final double micros = switch (unit) {
      DurationUnit.microseconds => amount.toDouble(),
      DurationUnit.milliseconds => amount * 1000,
      DurationUnit.seconds => amount * 1000000,
      DurationUnit.minutes => amount * 60000000,
    };
    if (micros.abs() <= _maxDurationMicros) {
      return Duration(microseconds: micros.round());
    }
  }
  throw JsonCastException.unparsable(
    field: field,
    value: value,
    expectedType: 'Duration',
  );
}

/// Casts a raw JSON value to a [Duration], mapping `null` to `null`.
///
/// See [asDuration].
Duration? asNullableDuration(
  Object? value, {
  required String field,
  DurationUnit unit = DurationUnit.seconds,
}) {
  if (value == null) return null;
  return asDuration(value, field: field, unit: unit);
}

/// Casts a raw JSON value to a non-null [Set], converting each element with
/// [element].
///
/// For the arrays an API uses as a set — permissions, enabled features, tags —
/// where membership is the only question ever asked of them. Element order is
/// preserved, since the result is a [LinkedHashSet].
///
/// A repeated element collapses silently by default, which is usually what the
/// payload meant. Set [allowDuplicates] to `false` to treat one as the
/// contradiction it is and throw instead, naming the entry that repeated.
///
/// Throws a [JsonCastException] naming [field] when [value] is not a list.
Set<T> asSet<T>(
  Object? value, {
  required String field,
  required T Function(Object? element, String field) element,
  bool allowDuplicates = true,
}) {
  if (value is! List) {
    throw JsonCastException.wrongType(
      field: field,
      value: value,
      expectedType: 'a JSON array',
    );
  }
  // One pass straight into the set: no intermediate list per call.
  final Set<T> unique = <T>{};
  for (int index = 0; index < value.length; index++) {
    final T converted = element(value[index], '$field[$index]');
    if (!unique.add(converted) && !allowDuplicates) {
      throw JsonCastException(
        field: '$field[$index]',
        value: converted,
        expectedType: 'a unique entry',
        message: 'Field "$field[$index]"="$converted" repeats an earlier '
            'entry.',
      );
    }
  }
  return unique;
}

/// Casts a raw JSON value to a [Set], mapping `null` to `null`.
///
/// See [asSet].
Set<T>? asNullableSet<T>(
  Object? value, {
  required String field,
  required T Function(Object? element, String field) element,
  bool allowDuplicates = true,
}) {
  if (value == null) return null;
  return asSet<T>(
    value,
    field: field,
    element: element,
    allowDuplicates: allowDuplicates,
  );
}

/// Walks [path] through nested JSON [root] and returns the raw value it lands
/// on.
///
/// [path] is dot-separated, with bracketed indices for arrays:
/// `'data.orders[0].price'`. A segment that is absent — a key the object does
/// not have, an index past the end of an array — resolves to `null`, exactly
/// as a missing key does everywhere else in this package, so the cast applied
/// afterwards decides whether that is an error.
///
/// A segment that is *present but unwalkable* is a different matter: reading
/// `'user.name'` when `user` is a string means the payload is not shaped the
/// way the caller thinks, and that throws a [JsonCastException] naming the
/// part of the path that was consumed before the shape gave out. So does a
/// bracket that is not closed, or that has text after it.
///
/// Prefer [SafeJsonMap.castAt], which pairs this with a cast and reports the
/// whole path as the field name.
Object? valueAtPath(Object? root, String path) => _walkPath(root, path).value;

/// Applies [cast] to every value a wildcard [path] matches in [root].
///
/// `[*]` stands for every entry of an array, and may appear more than once;
/// the results come back flattened, in order. A failure names the concrete
/// path, as in `data.orders[3].price`:
///
/// ```dart
/// castEach(json, 'data.orders[*].price', asDouble); // List<double>
/// ```
///
/// An absent value after the last `[*]` reaches [cast] as `null`, as in
/// [valueAtPath]. A missing or non-array value where `[*]` expects an array
/// throws a [JsonCastException].
List<T> castEach<T>(Object? root, String path, JsonCast<T> cast) {
  final List<String> segments = _cachedSegments(path);
  final List<T> out = <T>[];
  void walk(Object? current, int i, String at) {
    if (i == segments.length) {
      out.add(cast(current, field: at));
      return;
    }
    final String segment = segments[i];
    if (segment == '[*]') {
      if (current is! List) {
        throw JsonCastException.wrongType(
          field: at,
          value: current,
          expectedType: 'a JSON array',
        );
      }
      for (int k = 0; k < current.length; k++) {
        walk(current[k], i + 1, '$at[$k]');
      }
      return;
    }
    walk(
      current == null ? null : _step(current, segments, i, path).value,
      i + 1,
      i == 0 || segment.startsWith('[') ? '$at$segment' : '$at.$segment',
    );
  }

  walk(root, 0, '');
  return out;
}

/// What [_walkPath] found: the value a path landed on, and whether its final
/// step was there at all.
class _PathResult {
  const _PathResult(this.value, this.present);

  final Object? value;
  final bool present;
}

/// Whether [path] resolves to anything in nested JSON [root], whatever its
/// value.
///
/// Tells a path that is absent from one that is present and explicitly `null`,
/// the way [SafeJsonMap.hasKey] does for a single key. Throws for the same
/// unwalkable middle as [valueAtPath].
bool pathExists(Object? root, String path) => _walkPath(root, path).present;

/// Walks [path] through [root], reporting both the value and whether the final
/// step was actually there.
_PathResult _walkPath(Object? root, String path) {
  Object? current = root;
  bool present = true;
  final List<String> segments = _cachedSegments(path);

  for (int i = 0; i < segments.length; i++) {
    if (!present || (current == null && i > 0)) {
      return const _PathResult(null, false);
    }
    final _PathResult step = _step(current, segments, i, path);
    current = step.value;
    present = step.present;
  }
  return _PathResult(current, present);
}

/// Takes the `i`th step of [path] from [current], which must be the right shape
/// for it.
_PathResult _step(Object? current, List<String> segments, int i, String path) {
  final String segment = segments[i];
  if (segment.startsWith('[')) {
    final int? index = int.tryParse(segment.substring(1, segment.length - 1));
    if (index == null) {
      throw JsonCastException(
        field: _joinSegments(segments, i + 1),
        value: segment,
        expectedType: 'an array index',
        message: 'Path segment "$segment" of "$path" is not an array index.',
      );
    }
    if (current is! List) {
      throw JsonCastException.wrongType(
        field: _joinSegments(segments, i),
        value: current,
        expectedType: 'a JSON array',
      );
    }
    final bool present = index >= 0 && index < current.length;
    return _PathResult(present ? current[index] : null, present);
  }
  if (current is! Map) {
    throw JsonCastException.wrongType(
      field: _joinSegments(segments, i),
      value: current,
      expectedType: 'a JSON object',
    );
  }
  return _PathResult(current[segment], current.containsKey(segment));
}

/// Rebuilds the first [count] path [segments] into the dotted-and-bracketed
/// form the caller wrote, for a failure message. Only the error path pays for
/// it; a walk that succeeds never builds a string at all.
String _joinSegments(List<String> segments, int count) {
  final StringBuffer out = StringBuffer();
  for (int i = 0; i < count; i++) {
    final String segment = segments[i];
    if (i > 0 && !segment.startsWith('[')) out.write('.');
    out.write(segment);
  }
  return out.toString();
}

/// The segments of each path [_walkPath] has been given.
///
/// Paths are string literals at the call site in practice, so a handful of
/// entries serves a whole program and the split-and-match runs once each.
///
/// ponytail: capped and cleared wholesale rather than evicted by use, which
/// would need a linked map for a table this small. Swap in an LRU if a caller
/// ever generates enough distinct paths for the clearing to show up.
final Map<String, List<String>> _segmentCache = <String, List<String>>{};

/// How many distinct paths [_segmentCache] holds before it is cleared.
const int _maxCachedPaths = 512;

List<String> _cachedSegments(String path) {
  final List<String>? hit = _segmentCache[path];
  if (hit != null) return hit;
  if (_segmentCache.length >= _maxCachedPaths) _segmentCache.clear();
  return _segmentCache[path] = _pathSegments(path).toList(growable: false);
}

/// Splits `'data.orders[0].price'` into `data`, `orders`, `[0]`, `price`.
Iterable<String> _pathSegments(String path) sync* {
  for (final String part in path.split('.')) {
    final int bracket = part.indexOf('[');
    if (bracket == -1) {
      yield part;
      continue;
    }
    if (bracket > 0) yield part.substring(0, bracket);
    int end = bracket;
    while (end < part.length) {
      final Match? match = _indexSegment.matchAsPrefix(part, end);
      if (match == null) {
        throw JsonCastException(
          field: path,
          value: part,
          expectedType: 'an array index',
          message: 'Path "$path" has a malformed bracket in "$part".',
        );
      }
      yield match.group(0)!;
      end = match.end;
    }
  }
}

/// One bracketed array index in a path, compiled once rather than per call.
final RegExp _indexSegment = RegExp(r'\[[^\]]*\]');

final RegExp _isoDuration = RegExp(
  r'^(-)?P(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+(?:\.\d+)?)S)?)?$',
);

/// Casts a raw JSON value to a [Duration] read as an ISO 8601 duration such as
/// `PT1H30M` or `P1DT2.5S`.
///
/// A [Duration] passes through. Years and months are rejected because their
/// length in time is not fixed, and anything past 2^53 microseconds is rejected
/// as it is by [asDuration].
///
/// Throws a [JsonCastException] naming [field] when [value] is not one.
Duration asIsoDuration(Object? value, {required String field}) {
  if (value is Duration) return value;
  final RegExpMatch? m =
      value is String ? _isoDuration.firstMatch(value) : null;
  final bool hasPart =
      m != null && <int>[2, 3, 4, 5].any((int g) => m.group(g) != null);
  // A bare "T" with no time part, as in "P1DT", is not valid either.
  if (!hasPart || (value as String).endsWith('T')) {
    throw JsonCastException.unparsable(
      field: field,
      value: value,
      expectedType: 'ISO 8601 duration',
    );
  }
  // Summed as doubles: an int would wrap, or fail to parse, on a huge part.
  double part(int group) => double.parse(m.group(group) ?? '0');
  final double micros = part(2) * Duration.microsecondsPerDay +
      part(3) * Duration.microsecondsPerHour +
      part(4) * Duration.microsecondsPerMinute +
      (part(5) * Duration.microsecondsPerSecond).roundToDouble();
  if (micros > _maxDurationMicros) {
    throw JsonCastException.unparsable(
      field: field,
      value: value,
      expectedType: 'ISO 8601 duration',
    );
  }
  final Duration total = Duration(microseconds: micros.toInt());
  return m.group(1) == null ? total : -total;
}

/// Casts a raw JSON value to an ISO 8601 [Duration], mapping `null` to `null`.
///
/// See [asIsoDuration].
Duration? asNullableIsoDuration(Object? value, {required String field}) {
  if (value == null) return null;
  return asIsoDuration(value, field: field);
}

/// Casts a raw JSON value to the entry of [values] at that index.
///
/// For APIs that send an enum as its ordinal. Accepts an integral `num` or an
/// integer `String`.
///
/// Throws a [JsonCastException] naming [field] when no entry has that index.
T asEnumByIndex<T extends Enum>(
  Object? value, {
  required String field,
  required List<T> values,
}) {
  final int? index = value is int
      ? value
      : value is num
          ? (value.isFinite && value == value.truncateToDouble()
              ? value.toInt()
              : null)
          : value is String
              ? int.tryParse(value.trim())
              : null;
  if (index == null || index < 0 || index >= values.length) {
    throw JsonCastException(
      field: field,
      value: value,
      expectedType: 'an index 0..${values.length - 1}',
      message:
          'Field "$field"="$value" is not an index into [${values.map((T v) => v.name).join(', ')}].',
    );
  }
  return values[index];
}

/// Casts a raw JSON value to an enum entry by index, mapping `null` to `null`.
///
/// See [asEnumByIndex].
T? asNullableEnumByIndex<T extends Enum>(
  Object? value, {
  required String field,
  required List<T> values,
}) {
  if (value == null) return null;
  return asEnumByIndex<T>(value, field: field, values: values);
}

/// Casts a raw JSON value to a list of lists, converting each leaf with
/// [element]. Failures name the full path, as in `grid[1][2]`.
List<List<T>> asNestedList<T>(
  Object? value, {
  required String field,
  required T Function(Object? element, String field) element,
  bool growable = false,
}) =>
    asList<List<T>>(
      value,
      field: field,
      growable: growable,
      element: (Object? row, String rowField) =>
          asList<T>(row, field: rowField, element: element, growable: growable),
    );

/// Casts a raw JSON value to a list, dropping each element [element] rejects.
///
/// The lenient twin of [asList]: one bad entry does not sink the payload. Each
/// dropped element is handed to [onSkip] so it need not vanish silently. A
/// [value] that is not a list at all still throws.
List<T> asLenientList<T>(
  Object? value, {
  required String field,
  required T Function(Object? element, String field) element,
  void Function(JsonCastException error)? onSkip,
}) {
  if (value is! List) {
    throw JsonCastException.wrongType(
      field: field,
      value: value,
      expectedType: 'a JSON array',
    );
  }
  final List<T> out = <T>[];
  for (int index = 0; index < value.length; index++) {
    try {
      out.add(element(value[index], '$field[$index]'));
    } on JsonCastException catch (error) {
      onSkip?.call(error);
    }
  }
  return out;
}

/// Casts a raw JSON object to a `Map<String, String>`, rendering each value
/// with [asString] semantics. A `null` value fails naming `field.key`.
Map<String, String> asStringMap(Object? value, {required String field}) =>
    asMapOf<String>(
      value,
      field: field,
      entry: (Object? raw, String entryField) =>
          asString(raw, field: entryField),
    );
