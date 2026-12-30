import 'dart:typed_data';

import 'exception.dart';

final RegExp _hexDigits = RegExp(r'^[0-9a-fA-F]*$');

/// Casts hexadecimal text, with or without a `0x` prefix, to bytes. A
/// [Uint8List] passes through.
///
/// Throws a [JsonCastException] naming [field] for anything else, including an
/// odd number of digits.
Uint8List asHexBytes(Object? value, {required String field}) {
  if (value is Uint8List) return value;
  if (value is String) {
    String text = value.trim();
    if (text.startsWith('0x') || text.startsWith('0X')) {
      text = text.substring(2);
    }
    if (text.length.isEven && _hexDigits.hasMatch(text)) {
      final Uint8List out = Uint8List(text.length ~/ 2);
      for (int i = 0; i < out.length; i++) {
        out[i] = int.parse(text.substring(i * 2, i * 2 + 2), radix: 16);
      }
      return out;
    }
  }
  throw JsonCastException.unparsable(
    field: field,
    value: value,
    expectedType: 'hex bytes',
  );
}

/// Casts like [asHexBytes], mapping `null` to `null`.
Uint8List? asNullableHexBytes(Object? value, {required String field}) {
  if (value == null) return null;
  return asHexBytes(value, field: field);
}

/// Casts a CSS hex color to a 32-bit `0xAARRGGBB` value, the form Flutter's
/// `Color` constructor takes.
///
/// Accepts `#RGB`, `#RGBA`, `#RRGGBB` and `#RRGGBBAA`, alpha last as in CSS,
/// with the `#` optional. Without an alpha the color is opaque.
///
/// ```dart
/// asHexColor('#1e90ff', field: 'tint'); // 0xFF1E90FF
/// ```
///
/// Throws a [JsonCastException] naming [field] when [value] is not one.
int asHexColor(Object? value, {required String field}) {
  if (value is String) {
    String text = value.trim();
    if (text.startsWith('#')) text = text.substring(1);
    if (_hexDigits.hasMatch(text)) {
      if (text.length == 3 || text.length == 4) {
        text =
            <String>[for (int i = 0; i < text.length; i++) text[i] * 2].join();
      }
      if (text.length == 6) text = '${text}ff';
      if (text.length == 8) {
        return int.parse(
          '${text.substring(6)}${text.substring(0, 6)}',
          radix: 16,
        );
      }
    }
  }
  throw JsonCastException.unparsable(
    field: field,
    value: value,
    expectedType: 'hex color',
  );
}

/// Casts like [asHexColor], mapping `null` to `null`.
int? asNullableHexColor(Object? value, {required String field}) {
  if (value == null) return null;
  return asHexColor(value, field: field);
}

/// An encoded space or control character, which [Uri] lets into a host.
final RegExp _encodedBlank = RegExp(r'%(?:[01][0-9A-F]|20|7F)');

/// Casts an absolute `http` or `https` URL with a host.
///
/// Stricter than [asUri], which also accepts `''`, relative paths and
/// `javascript:` — none of which belong behind a link or an image. A [Uri] is
/// held to the same rule.
///
/// Throws a [JsonCastException] naming [field] when [value] is not one.
Uri asWebUrl(Object? value, {required String field}) {
  final Uri? url = value is Uri
      ? value
      : value is String
          ? Uri.tryParse(value.trim())
          : null;
  if (url != null &&
      (url.isScheme('http') || url.isScheme('https')) &&
      url.host.isNotEmpty &&
      !_encodedBlank.hasMatch(url.host)) {
    return url;
  }
  throw JsonCastException.unparsable(
    field: field,
    value: value,
    expectedType: 'http(s) URL',
  );
}

/// Casts like [asWebUrl], mapping `null` to `null`.
Uri? asNullableWebUrl(Object? value, {required String field}) {
  if (value == null) return null;
  return asWebUrl(value, field: field);
}

final RegExp _timeOfDay = RegExp(
  r'^([01]\d|2[0-3]):([0-5]\d)(?::([0-5]\d)(?:\.(\d{1,6}))?)?$',
);

/// Casts a wall-clock time such as `'09:30'` or `'23:59:59.5'` to the
/// [Duration] since midnight, for opening hours and schedules.
///
/// The hour is two digits from `00` to `23`. A date or a time zone is
/// rejected.
///
/// Throws a [JsonCastException] naming [field] when [value] is not one.
Duration asTimeOfDay(Object? value, {required String field}) {
  final RegExpMatch? m =
      value is String ? _timeOfDay.firstMatch(value.trim()) : null;
  if (m != null) {
    return Duration(
      hours: int.parse(m[1]!),
      minutes: int.parse(m[2]!),
      seconds: int.parse(m[3] ?? '0'),
      microseconds: int.parse((m[4] ?? '').padRight(6, '0')),
    );
  }
  throw JsonCastException.unparsable(
    field: field,
    value: value,
    expectedType: 'time of day (HH:mm)',
  );
}

/// Casts like [asTimeOfDay], mapping `null` to `null`.
Duration? asNullableTimeOfDay(Object? value, {required String field}) {
  if (value == null) return null;
  return asTimeOfDay(value, field: field);
}
