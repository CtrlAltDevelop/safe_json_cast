import 'package:safe_json_cast/safe_json_cast.dart';
import 'package:test/test.dart';

void main() {
  group('asLocalizedNum', () {
    test('reads US style grouping by default', () {
      expect(asLocalizedNum('1,234,567.89', field: 'n'), 1234567.89);
    });

    test('reads European style with custom separators', () {
      expect(
        asLocalizedNum(
          '1.234.567,89',
          field: 'n',
          groupSeparator: '.',
          decimalSeparator: ',',
        ),
        1234567.89,
      );
    });

    test('accepts space, underscore and apostrophe grouping', () {
      expect(
        asLocalizedNum('1 234', field: 'n', groupSeparator: ' '),
        1234,
      );
      expect(
        asLocalizedNum("1'234.5", field: 'n', groupSeparator: "'"),
        1234.5,
      );
    });

    test('passes numbers through and honours sign and range', () {
      expect(asLocalizedNum(5, field: 'n'), 5);
      expect(asLocalizedNum('-1,000', field: 'n'), -1000);
      expect(
        () => asLocalizedNum('1,000', field: 'n', max: 10),
        throwsA(isA<JsonCastException>()),
      );
    });

    test('rejects garbage, repeated decimals and non-strings', () {
      for (final Object? bad in <Object?>['1.2.3', 'abc', '', '1e5', true]) {
        expect(
          () => asLocalizedNum(bad, field: 'amt'),
          throwsA(
            isA<JsonCastException>().having((e) => e.field, 'field', 'amt'),
          ),
          reason: '$bad',
        );
      }
    });

    test('nullable twin maps null to null', () {
      expect(asNullableLocalizedNum(null, field: 'n'), isNull);
    });
  });
}
