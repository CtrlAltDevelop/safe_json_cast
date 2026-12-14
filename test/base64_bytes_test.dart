import 'dart:typed_data';

import 'package:safe_json_cast/safe_json_cast.dart';
import 'package:test/test.dart';

void main() {
  group('asBase64Bytes', () {
    test('decodes standard base64', () {
      expect(asBase64Bytes('aGVsbG8=', field: 'b'), <int>[
        104,
        101,
        108,
        108,
        111,
      ]);
    });

    test('decodes url-safe and unpadded input', () {
      expect(asBase64Bytes('-_8', field: 'b'), <int>[251, 255]);
      expect(asBase64Bytes('+/8=', field: 'b'), <int>[251, 255]);
    });

    test('passes bytes and int lists through', () {
      final Uint8List bytes = Uint8List.fromList(<int>[1, 2]);
      expect(identical(asBase64Bytes(bytes, field: 'b'), bytes), isTrue);
    });

    test('rejects invalid text and wrong types naming the field', () {
      for (final Object? bad in <Object?>[
        '@@@',
        'a',
        5,
        <int>[1],
      ]) {
        expect(
          () => asBase64Bytes(bad, field: 'blob'),
          throwsA(
            isA<JsonCastException>().having((e) => e.field, 'field', 'blob'),
          ),
          reason: '$bad',
        );
      }
    });

    test('nullable twin maps null to null', () {
      expect(asNullableBase64Bytes(null, field: 'b'), isNull);
      expect(asNullableBase64Bytes('AQ==', field: 'b'), <int>[1]);
    });
  });
}
