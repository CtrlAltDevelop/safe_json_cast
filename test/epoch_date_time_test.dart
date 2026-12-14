import 'package:safe_json_cast/safe_json_cast.dart';
import 'package:test/test.dart';

void main() {
  final DateTime expected = DateTime.utc(2023, 11, 14, 22, 13, 20);

  group('asEpochDateTime', () {
    test('reads seconds and milliseconds, numeric or string', () {
      expect(asEpochDateTime(1700000000, field: 't'), expected);
      expect(asEpochDateTime(1700000000000, field: 't'), expected);
      expect(asEpochDateTime('1700000000', field: 't'), expected);
      expect(asEpochDateTime(' 1700000000000 ', field: 't'), expected);
      expect(asEpochDateTime('1700000000.5', field: 't').second, 20);
    });

    test('honours an explicit unit', () {
      expect(
        asEpochDateTime(
          1700000000000,
          field: 't',
          unit: EpochUnit.milliseconds,
        ),
        expected,
      );
      expect(
        asEpochDateTime(
          1700000000000000,
          field: 't',
          unit: EpochUnit.microseconds,
        ),
        expected,
      );
    });

    test('never parses ISO text, and rejects junk naming the field', () {
      for (final Object? bad in <Object?>[
        '2023-11-14T22:13:20Z',
        'soon',
        '',
        true,
        double.nan,
      ]) {
        expect(
          () => asEpochDateTime(bad, field: 'at'),
          throwsA(
            isA<JsonCastException>().having((e) => e.field, 'field', 'at'),
          ),
          reason: '$bad',
        );
      }
    });

    test('nullable twin maps null to null', () {
      expect(asNullableEpochDateTime(null, field: 't'), isNull);
      expect(asNullableEpochDateTime(1700000000, field: 't'), expected);
    });
  });
}
