import 'package:safe_json_cast/safe_json_cast.dart';
import 'package:test/test.dart';

void main() {
  group('asDateTime time zones', () {
    test('keeps a zoned timestamp whatever missingZone says', () {
      for (final MissingZone zone in MissingZone.values) {
        expect(
          asDateTime('2026-08-23T09:15:00Z', field: 'at', missingZone: zone),
          DateTime.utc(2026, 8, 23, 9, 15),
        );
      }
    });

    test('keeps an explicit offset, which names a zone just as well', () {
      final DateTime parsed = asDateTime(
        '2026-08-23T09:15:00+03:30',
        field: 'at',
        missingZone: MissingZone.reject,
      );

      expect(parsed.toUtc(), DateTime.utc(2026, 8, 23, 5, 45));
    });

    test('reads a zone-less timestamp locally by default, as Dart does', () {
      expect(
        asDateTime('2026-08-23T09:15:00', field: 'at'),
        DateTime(2026, 8, 23, 9, 15),
      );
    });

    test('reads a zone-less timestamp as UTC when told to', () {
      final DateTime parsed = asDateTime(
        '2026-08-23T09:15:00',
        field: 'at',
        missingZone: MissingZone.utc,
      );

      expect(parsed.isUtc, isTrue);
      expect(parsed, DateTime.utc(2026, 8, 23, 9, 15));
    });

    test('carries sub-second precision into the UTC reinterpretation', () {
      expect(
        asDateTime(
          '2026-08-23T09:15:00.123456',
          field: 'at',
          missingZone: MissingZone.utc,
        ),
        DateTime.utc(2026, 8, 23, 9, 15, 0, 123, 456),
      );
    });

    test('rejects a zone-less timestamp, naming the field', () {
      expect(
        () => asDateTime(
          '2026-08-23T09:15:00',
          field: 'updateTime',
          missingZone: MissingZone.reject,
        ),
        throwsA(
          isA<JsonCastException>()
              .having((JsonCastException e) => e.field, 'field', 'updateTime')
              .having(
                (JsonCastException e) => e.message,
                'message',
                contains('names no time zone'),
              ),
        ),
      );
    });

    test('treats a date with no time part as zone-less too', () {
      expect(
        asDateTime('2026-08-23', field: 'at', missingZone: MissingZone.utc),
        DateTime.utc(2026, 8, 23),
      );
      expect(
        () => asDateTime(
          '2026-08-23',
          field: 'at',
          missingZone: MissingZone.reject,
        ),
        throwsFormatException,
      );
    });

    test('leaves a numeric epoch alone, which is UTC by definition', () {
      expect(
        asDateTime(
          1766500000000,
          field: 'at',
          missingZone: MissingZone.reject,
        ).isUtc,
        isTrue,
      );
    });

    test('reads a space-separated timestamp the same way', () {
      expect(
        asDateTime(
          '2026-08-23 09:15:00',
          field: 'at',
          missingZone: MissingZone.utc,
        ),
        DateTime.utc(2026, 8, 23, 9, 15),
      );
      expect(
        asDateTime(
          '2026-08-23 09:15:00Z',
          field: 'at',
          missingZone: MissingZone.reject,
        ),
        DateTime.utc(2026, 8, 23, 9, 15),
      );
    });

    test('asNullableDateTime carries the setting and maps null to null', () {
      expect(
        asNullableDateTime(null, field: 'at', missingZone: MissingZone.reject),
        isNull,
      );
      expect(
        () => asNullableDateTime(
          '2026-08-23T09:15:00',
          field: 'at',
          missingZone: MissingZone.reject,
        ),
        throwsFormatException,
      );
    });

    test('SafeJsonMap passes the setting through', () {
      final Map<String, dynamic> json = <String, dynamic>{
        'at': '2026-08-23T09:15:00',
      };

      expect(
        json.asDateTime('at', missingZone: MissingZone.utc),
        DateTime.utc(2026, 8, 23, 9, 15),
      );
      expect(
        () => json.asNullableDateTime('at', missingZone: MissingZone.reject),
        throwsFormatException,
      );
    });
  });
}
