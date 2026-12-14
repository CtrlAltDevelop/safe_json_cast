import 'dart:convert';
import 'dart:typed_data';

import 'exception.dart';

final RegExp _whitespace = RegExp(r'\s+');

/// Casts a raw JSON value to [Uint8List] from base64 text.
///
/// Accepts the standard and the URL-safe alphabets, with or without `=`
/// padding, and ignores whitespace (MIME-style line breaks). A [Uint8List]
/// passes through untouched.
///
/// Throws a [JsonCastException] naming [field] for any other type or for text
/// that is not valid base64.
Uint8List asBase64Bytes(Object? value, {required String field}) {
  if (value is Uint8List) return value;
  if (value is String) {
    final String text = value.replaceAll(_whitespace, '');
    try {
      return base64.decode(
        base64.normalize(text.replaceAll('-', '+').replaceAll('_', '/')),
      );
    } on FormatException {
      // Falls through to the uniform field-naming error below.
    }
  }
  throw JsonCastException.unparsable(
    field: field,
    value: value,
    expectedType: 'base64 bytes',
  );
}

/// Casts base64 text to [Uint8List], mapping `null` to `null`.
///
/// See [asBase64Bytes].
Uint8List? asNullableBase64Bytes(Object? value, {required String field}) {
  if (value == null) return null;
  return asBase64Bytes(value, field: field);
}
