import 'casts.dart';
import 'exception.dart';
import 'exception_report.dart';

/// Casts a nested JSON object and builds a model from it with [fromJson].
///
/// Unlike `fromJson(asMap(...))`, a failure inside names the whole path:
///
/// ```dart
/// asObject(json['user'], field: 'user', fromJson: User.fromJson);
/// // FormatException: Field "user.age"="x" cannot be parsed as int.
/// ```
///
/// Only a [JsonCastException] thrown by [fromJson] is re-pathed; anything else
/// propagates unchanged.
T asObject<T>(
  Object? value, {
  required String field,
  required T Function(Map<String, dynamic> json) fromJson,
}) {
  final Map<String, dynamic> json = asMap(value, field: field);
  try {
    return fromJson(json);
  } on JsonCastException catch (error, stackTrace) {
    Error.throwWithStackTrace(error.under(field), stackTrace);
  }
}

/// Casts like [asObject], mapping `null` to `null`.
T? asNullableObject<T>(
  Object? value, {
  required String field,
  required T Function(Map<String, dynamic> json) fromJson,
}) {
  if (value == null) return null;
  return asObject<T>(value, field: field, fromJson: fromJson);
}

/// Casts an array of JSON objects to models, naming failures as in
/// `orders[2].price`. See [asObject].
List<T> asObjectList<T>(
  Object? value, {
  required String field,
  required T Function(Map<String, dynamic> json) fromJson,
  bool growable = false,
}) =>
    asList<T>(
      value,
      field: field,
      growable: growable,
      element: (Object? raw, String at) =>
          asObject<T>(raw, field: at, fromJson: fromJson),
    );

/// Casts like [asObjectList], mapping `null` to `null`.
List<T>? asNullableObjectList<T>(
  Object? value, {
  required String field,
  required T Function(Map<String, dynamic> json) fromJson,
  bool growable = false,
}) {
  if (value == null) return null;
  return asObjectList<T>(
    value,
    field: field,
    fromJson: fromJson,
    growable: growable,
  );
}
