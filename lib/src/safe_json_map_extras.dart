import 'dart:typed_data';

import 'casts.dart';
import 'collection_casts.dart' as col;
import 'exception.dart';
import 'format_casts.dart' as fmt;
import 'more_casts.dart' as more;
import 'object_casts.dart' as obj;
import 'tuple_casts.dart' as tup;

/// The [Map] form of the casts added in 1.8, on the same terms as
/// [SafeJsonMap]: the key is the field name.
extension SafeJsonMapExtras on Map<String, dynamic> {
  /// Reads [field] with [obj.asObject].
  T asObject<T>(
    String field, {
    required T Function(Map<String, dynamic> json) fromJson,
  }) =>
      obj.asObject<T>(this[field], field: field, fromJson: fromJson);

  /// Reads [field] with [obj.asNullableObject].
  T? asNullableObject<T>(
    String field, {
    required T Function(Map<String, dynamic> json) fromJson,
  }) =>
      obj.asNullableObject<T>(this[field], field: field, fromJson: fromJson);

  /// Reads [field] with [obj.asObjectList].
  List<T> asObjectList<T>(
    String field, {
    required T Function(Map<String, dynamic> json) fromJson,
    bool growable = false,
  }) =>
      obj.asObjectList<T>(this[field],
          field: field, fromJson: fromJson, growable: growable);

  /// Reads [field] with [obj.asNullableObjectList].
  List<T>? asNullableObjectList<T>(
    String field, {
    required T Function(Map<String, dynamic> json) fromJson,
    bool growable = false,
  }) =>
      obj.asNullableObjectList<T>(this[field],
          field: field, fromJson: fromJson, growable: growable);

  /// Reads [field] with [tup.asTuple2].
  (A, B) asTuple2<A, B>(
    String field, {
    required JsonCast<A> first,
    required JsonCast<B> second,
  }) =>
      tup.asTuple2<A, B>(this[field],
          field: field, first: first, second: second);

  /// Reads [field] with [tup.asNullableTuple2].
  (A, B)? asNullableTuple2<A, B>(
    String field, {
    required JsonCast<A> first,
    required JsonCast<B> second,
  }) =>
      tup.asNullableTuple2<A, B>(this[field],
          field: field, first: first, second: second);

  /// Reads [field] with [tup.asTuple3].
  (A, B, C) asTuple3<A, B, C>(
    String field, {
    required JsonCast<A> first,
    required JsonCast<B> second,
    required JsonCast<C> third,
  }) =>
      tup.asTuple3<A, B, C>(this[field],
          field: field, first: first, second: second, third: third);

  /// Reads [field] with [tup.asNullableTuple3].
  (A, B, C)? asNullableTuple3<A, B, C>(
    String field, {
    required JsonCast<A> first,
    required JsonCast<B> second,
    required JsonCast<C> third,
  }) =>
      tup.asNullableTuple3<A, B, C>(this[field],
          field: field, first: first, second: second, third: third);

  /// Reads [field] with [col.asKeyedMap].
  Map<K, V> asKeyedMap<K, V>(
    String field, {
    required JsonCast<K> key,
    required V Function(Object? value, String field) entry,
  }) =>
      col.asKeyedMap<K, V>(this[field], field: field, key: key, entry: entry);

  /// Reads [field] with [col.asNullableKeyedMap].
  Map<K, V>? asNullableKeyedMap<K, V>(
    String field, {
    required JsonCast<K> key,
    required V Function(Object? value, String field) entry,
  }) =>
      col.asNullableKeyedMap<K, V>(this[field],
          field: field, key: key, entry: entry);

  /// Reads [field] with [col.asDelimitedList].
  List<T> asDelimitedList<T>(
    String field, {
    required T Function(Object? element, String field) element,
    String separator = ',',
  }) =>
      col.asDelimitedList<T>(this[field],
          field: field, element: element, separator: separator);

  /// Reads [field] with [col.asNullableDelimitedList].
  List<T>? asNullableDelimitedList<T>(
    String field, {
    required T Function(Object? element, String field) element,
    String separator = ',',
  }) =>
      col.asNullableDelimitedList<T>(this[field],
          field: field, element: element, separator: separator);

  /// Reads [field] with [more.asJsonArray].
  List<dynamic> asJsonArray(String field) =>
      more.asJsonArray(this[field], field: field);

  /// Reads [field] with [more.asNullableJsonArray].
  List<dynamic>? asNullableJsonArray(String field) =>
      more.asNullableJsonArray(this[field], field: field);

  /// Reads [field] with [more.asDecimalString].
  String asDecimalString(String field) =>
      more.asDecimalString(this[field], field: field);

  /// Reads [field] with [more.asNullableDecimalString].
  String? asNullableDecimalString(String field) =>
      more.asNullableDecimalString(this[field], field: field);

  /// Reads [field] with [fmt.asHexBytes].
  Uint8List asHexBytes(String field) =>
      fmt.asHexBytes(this[field], field: field);

  /// Reads [field] with [fmt.asNullableHexBytes].
  Uint8List? asNullableHexBytes(String field) =>
      fmt.asNullableHexBytes(this[field], field: field);

  /// Reads [field] with [fmt.asHexColor].
  int asHexColor(String field) => fmt.asHexColor(this[field], field: field);

  /// Reads [field] with [fmt.asNullableHexColor].
  int? asNullableHexColor(String field) =>
      fmt.asNullableHexColor(this[field], field: field);

  /// Reads [field] with [fmt.asWebUrl].
  Uri asWebUrl(String field) => fmt.asWebUrl(this[field], field: field);

  /// Reads [field] with [fmt.asNullableWebUrl].
  Uri? asNullableWebUrl(String field) =>
      fmt.asNullableWebUrl(this[field], field: field);

  /// Reads [field] with [fmt.asTimeOfDay].
  Duration asTimeOfDay(String field) =>
      fmt.asTimeOfDay(this[field], field: field);

  /// Reads [field] with [fmt.asNullableTimeOfDay].
  Duration? asNullableTimeOfDay(String field) =>
      fmt.asNullableTimeOfDay(this[field], field: field);

  /// Reads [field] with [col.asLenientMapOf].
  Map<String, T> asLenientMapOf<T>(
    String field, {
    required T Function(Object? value, String field) entry,
    void Function(JsonCastException error)? onSkip,
  }) =>
      col.asLenientMapOf<T>(
        this[field],
        field: field,
        entry: entry,
        onSkip: onSkip,
      );
}
