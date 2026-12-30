import 'exception.dart';

final RegExp _indexBrackets = RegExp(r'\[([^\]]*)\]');

/// Re-paths a [JsonCastException] and renders it for a log or an API response.
///
/// An extension rather than members, so a class that implements
/// [JsonCastException] keeps compiling.
extension JsonCastExceptionReport on JsonCastException {
  /// This failure as seen from one level up: [field] and [message] gain
  /// [prefix], so `price` under `data.orders[0]` is `data.orders[0].price`.
  ///
  /// For a hand-written parser of a nested object; [asObject] does it for you.
  /// [JsonCastException.redactKeys] applies to the new path too.
  JsonCastException under(String prefix) {
    final String path = field.isEmpty
        ? prefix
        : field.startsWith('[')
            ? '$prefix$field'
            : '$prefix.$field';
    final String quoted = 'Field "$field"';
    return JsonCastException(
      field: path,
      value: value,
      expectedType: expectedType,
      message: message.contains(quoted)
          ? message.replaceFirst(quoted, 'Field "$path"')
          : 'In "$prefix": $message',
    );
  }

  /// [field] as an RFC 6901 JSON Pointer: `data.orders[0].price` is
  /// `/data/orders/0/price`.
  ///
  /// A field path does not escape keys, so a key containing `.` or `[` is read
  /// as a path.
  String get jsonPointer {
    if (field.isEmpty) return '';
    final String dotted = field.replaceAllMapped(
      _indexBrackets,
      (Match m) => '.${m[1]}',
    );
    return <String>[
      for (final String part
          in (dotted.startsWith('.') ? dotted.substring(1) : dotted).split('.'))
        '/${part.replaceAll('~', '~0').replaceAll('/', '~1')}',
    ].join();
  }

  /// The failure as a JSON-encodable map with the keys `field`, `pointer`,
  /// `expected` and `message`.
  ///
  /// [message] may quote the raw value; set [JsonCastException.redactKeys] for
  /// the fields that must not leave the process.
  Map<String, String> toReport() => <String, String>{
        'field': field,
        'pointer': jsonPointer,
        'expected': expectedType,
        'message': message,
      };
}
