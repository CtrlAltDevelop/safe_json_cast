import 'casts.dart';
import 'exception.dart';

List<Object?> _fixed(Object? value, String field, int length) {
  if (value is List && value.length == length) return value;
  throw JsonCastException(
    field: field,
    value: value,
    expectedType: 'an array of $length',
    message: value is List
        ? 'Field "$field" has ${value.length} entries, expected $length.'
        : 'Field "$field" is ${value.runtimeType}, expected an array of '
            '$length.',
  );
}

/// Casts a two-element array, such as a `[price, quantity]` order book level,
/// to a record.
///
/// ```dart
/// final (double price, double qty) = asTuple2(['64120.5', '0.3'],
///     field: 'bid', first: asDouble, second: asDouble);
/// ```
///
/// Throws a [JsonCastException] naming [field] when [value] is not an array of
/// exactly two, or `field[i]` when an entry fails.
(A, B) asTuple2<A, B>(
  Object? value, {
  required String field,
  required JsonCast<A> first,
  required JsonCast<B> second,
}) {
  final List<Object?> items = _fixed(value, field, 2);
  return (
    first(items[0], field: '$field[0]'),
    second(items[1], field: '$field[1]'),
  );
}

/// Casts like [asTuple2], mapping `null` to `null`.
(A, B)? asNullableTuple2<A, B>(
  Object? value, {
  required String field,
  required JsonCast<A> first,
  required JsonCast<B> second,
}) {
  if (value == null) return null;
  return asTuple2<A, B>(value, field: field, first: first, second: second);
}

/// Casts a three-element array to a record. See [asTuple2].
(A, B, C) asTuple3<A, B, C>(
  Object? value, {
  required String field,
  required JsonCast<A> first,
  required JsonCast<B> second,
  required JsonCast<C> third,
}) {
  final List<Object?> items = _fixed(value, field, 3);
  return (
    first(items[0], field: '$field[0]'),
    second(items[1], field: '$field[1]'),
    third(items[2], field: '$field[2]'),
  );
}

/// Casts like [asTuple3], mapping `null` to `null`.
(A, B, C)? asNullableTuple3<A, B, C>(
  Object? value, {
  required String field,
  required JsonCast<A> first,
  required JsonCast<B> second,
  required JsonCast<C> third,
}) {
  if (value == null) return null;
  return asTuple3<A, B, C>(
    value,
    field: field,
    first: first,
    second: second,
    third: third,
  );
}
