import 'casts.dart';
import 'exception.dart';

/// Casts a JSON object used as a dictionary, converting the keys as well as
/// the values: ids to [int], dates to [DateTime], names to an enum.
///
/// ```dart
/// asKeyedMap({'7': '1.5'}, field: 'qty', key: asInt,
///     entry: (raw, field) => asDouble(raw, field: field)); // {7: 1.5}
/// ```
///
/// Throws a [JsonCastException] naming `field.key` when a key or value fails,
/// or when two keys convert to the same one, such as `'1'` and `'01'`.
Map<K, V> asKeyedMap<K, V>(
  Object? value, {
  required String field,
  required JsonCast<K> key,
  required V Function(Object? value, String field) entry,
}) {
  final Map<String, dynamic> raw = asMap(value, field: field);
  final Map<K, V> out = <K, V>{};
  for (final MapEntry<String, dynamic> e in raw.entries) {
    final String at = '$field.${e.key}';
    final K converted = key(e.key, field: at);
    if (out.containsKey(converted)) {
      throw JsonCastException(
        field: at,
        value: e.key,
        expectedType: 'a unique key',
        message: 'Field "$at" repeats the key $converted.',
      );
    }
    out[converted] = entry(e.value, at);
  }
  return out;
}

/// Casts like [asKeyedMap], mapping `null` to `null`.
Map<K, V>? asNullableKeyedMap<K, V>(
  Object? value, {
  required String field,
  required JsonCast<K> key,
  required V Function(Object? value, String field) entry,
}) {
  if (value == null) return null;
  return asKeyedMap<K, V>(value, field: field, key: key, entry: entry);
}

/// Casts a JSON object used as a dictionary, dropping each entry [entry]
/// rejects and handing its failure to [onSkip].
///
/// The dictionary twin of [asLenientList]. A [value] that is not an object
/// still throws.
Map<String, T> asLenientMapOf<T>(
  Object? value, {
  required String field,
  required T Function(Object? value, String field) entry,
  void Function(JsonCastException error)? onSkip,
}) {
  final Map<String, dynamic> raw = asMap(value, field: field);
  final Map<String, T> out = <String, T>{};
  for (final MapEntry<String, dynamic> e in raw.entries) {
    try {
      out[e.key] = entry(e.value, '$field.${e.key}');
    } on JsonCastException catch (error) {
      onSkip?.call(error);
    }
  }
  return out;
}

/// Casts delimited text such as `'btc, eth,sol'`, or an array, to a list.
///
/// For APIs that send a list as one string. Each part of a string is trimmed
/// and empty parts are dropped, so `''` is an empty list; the entries of an
/// array reach [element] untouched. Indices in `field[i]` count what was kept.
///
/// Throws a [JsonCastException] naming [field] for any other value, and an
/// [ArgumentError] when [separator] is empty.
List<T> asDelimitedList<T>(
  Object? value, {
  required String field,
  required T Function(Object? element, String field) element,
  String separator = ',',
}) {
  if (separator.isEmpty) {
    throw ArgumentError.value(separator, 'separator', 'must not be empty');
  }
  if (value is String) {
    return asList<T>(
      <String>[
        for (final String part in value.split(separator))
          if (part.trim().isNotEmpty) part.trim(),
      ],
      field: field,
      element: element,
    );
  }
  return asList<T>(value, field: field, element: element);
}

/// Casts like [asDelimitedList], mapping `null` to `null`.
List<T>? asNullableDelimitedList<T>(
  Object? value, {
  required String field,
  required T Function(Object? element, String field) element,
  String separator = ',',
}) {
  if (value == null) return null;
  return asDelimitedList<T>(
    value,
    field: field,
    element: element,
    separator: separator,
  );
}

/// Wraps [cast] so that blank text reads as `null`, for APIs that send `""`
/// where they mean "no value".
///
/// [also] adds other spellings of nothing, matched ignoring case and
/// surrounding whitespace. `null` stays `null`; everything else goes to [cast].
///
/// ```dart
/// json.castAt('price', blankAsNull(asDouble, also: {'N/A', '-'}));
/// ```
JsonCast<T?> blankAsNull<T>(
  JsonCast<T> cast, {
  Set<String> also = const <String>{},
}) {
  final Set<String> blanks = <String>{
    '',
    for (final String text in also) text.trim().toLowerCase(),
  };
  return (Object? value, {required String field}) {
    if (value == null ||
        (value is String && blanks.contains(value.trim().toLowerCase()))) {
      return null;
    }
    return cast(value, field: field);
  };
}
