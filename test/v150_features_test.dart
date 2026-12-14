import 'package:safe_json_cast/safe_json_cast.dart';
import 'package:test/test.dart';

enum Level { low, mid, high }

void main() {
  group('asIsoDuration', () {
    test('parses days, hours, minutes and fractional seconds', () {
      expect(
        asIsoDuration('P1DT2H3M4.5S', field: 'd'),
        const Duration(
          days: 1,
          hours: 2,
          minutes: 3,
          seconds: 4,
          milliseconds: 500,
        ),
      );
      expect(asIsoDuration('PT90M', field: 'd'), const Duration(minutes: 90));
    });

    test('passes a Duration through and maps null to null', () {
      expect(
        asIsoDuration(const Duration(seconds: 1), field: 'd'),
        const Duration(seconds: 1),
      );
      expect(asNullableIsoDuration(null, field: 'd'), isNull);
    });

    test('rejects years, months, empty and garbage naming the field', () {
      for (final Object? bad in <Object?>['P1Y', 'P1M', 'P', 'PT', '1h', 5]) {
        expect(
          () => asIsoDuration(bad, field: 'ttl'),
          throwsA(
            isA<JsonCastException>().having((e) => e.field, 'field', 'ttl'),
          ),
          reason: '$bad',
        );
      }
    });
  });

  group('asEnumByIndex', () {
    test('maps an int or integral string to the entry', () {
      expect(asEnumByIndex(1, field: 'l', values: Level.values), Level.mid);
      expect(asEnumByIndex('2', field: 'l', values: Level.values), Level.high);
    });

    test('rejects out-of-range and non-integer values', () {
      expect(
        () => asEnumByIndex(3, field: 'l', values: Level.values),
        throwsA(isA<JsonCastException>()),
      );
      expect(
        () => asEnumByIndex(1.5, field: 'l', values: Level.values),
        throwsA(isA<JsonCastException>()),
      );
      expect(
        asNullableEnumByIndex(null, field: 'l', values: Level.values),
        isNull,
      );
    });
  });

  group('asNestedList', () {
    test('casts a list of lists with a full index path in errors', () {
      expect(
        asNestedList<int>(
          <Object?>[
            <Object?>[1, '2'],
            <Object?>[],
          ],
          field: 'm',
          element: (raw, field) => asInt(raw, field: field),
        ),
        <List<int>>[
          <int>[1, 2],
          <int>[],
        ],
      );
      expect(
        () => asNestedList<int>(
          <Object?>[
            <Object?>[1],
            <Object?>[2, 'x'],
          ],
          field: 'm',
          element: (raw, field) => asInt(raw, field: field),
        ),
        throwsA(
          isA<JsonCastException>().having((e) => e.field, 'field', 'm[1][1]'),
        ),
      );
    });

    test('rejects a non-list row', () {
      expect(
        () => asNestedList<int>(
          <Object?>[1],
          field: 'm',
          element: (raw, field) => asInt(raw, field: field),
        ),
        throwsA(
          isA<JsonCastException>().having((e) => e.field, 'field', 'm[0]'),
        ),
      );
    });
  });

  group('asLenientList', () {
    test('skips bad elements and reports each one', () {
      final List<JsonCastException> skipped = <JsonCastException>[];
      final List<int> out = asLenientList<int>(
        <Object?>[1, 'x', '3', null],
        field: 'ids',
        element: (raw, field) => asInt(raw, field: field),
        onSkip: skipped.add,
      );
      expect(out, <int>[1, 3]);
      expect(skipped.map((e) => e.field), <String>['ids[1]', 'ids[3]']);
    });

    test('still throws when the value is not a list', () {
      expect(
        () => asLenientList<int>(
          'x',
          field: 'ids',
          element: (raw, field) => asInt(raw, field: field),
        ),
        throwsA(isA<JsonCastException>()),
      );
    });
  });

  group('asStringMap', () {
    test('converts values to strings and names bad entries', () {
      expect(
        asStringMap(<String, Object?>{'a': 1, 'b': 'x'}, field: 'm'),
        <String, String>{'a': '1', 'b': 'x'},
      );
      expect(
        () => asStringMap(<String, Object?>{'a': null}, field: 'm'),
        throwsA(
          isA<JsonCastException>().having((e) => e.field, 'field', 'm.a'),
        ),
      );
    });
  });

  group('castOr and castLenient', () {
    final Map<String, dynamic> json = <String, dynamic>{
      'fee': 'n/a',
      'nul': null,
      'ok': '2.5',
      'a': <Object?>[
        <String, Object?>{'p': '1'},
      ],
    };

    test('castOr falls back only when absent or null', () {
      expect(json.castOr('missing', asDouble, 7), 7);
      expect(json.castOr('nul', asDouble, 7), 7);
      expect(json.castOr('ok', asDouble, 7), 2.5);
      expect(
        () => json.castOr('fee', asDouble, 7),
        throwsA(isA<JsonCastException>()),
      );
      expect(json.castOr('a[0].p', asInt, 0), 1);
    });

    test('castLenient falls back on any cast failure', () {
      expect(json.castLenient('fee', asDouble, 0), 0);
      expect(json.castLenient('ok', asDouble, 0), 2.5);
      expect(json.castLenient('ok.deeper', asDouble, 0), 0);
    });

    test('castLenient reports the swallowed failure', () {
      JsonCastException? seen;
      json.castLenient('fee', asDouble, 0, onError: (e) => seen = e);
      expect(seen?.field, 'fee');
    });
  });

  group('asSet single pass', () {
    test('keeps order, collapses repeats, and names a repeat when strict', () {
      expect(
        asSet<int>(
          <Object?>[3, 1, 3],
          field: 's',
          element: (raw, field) => asInt(raw, field: field),
        ),
        <int>{3, 1},
      );
      expect(
        () => asSet<int>(
          <Object?>[3, 1, 3],
          field: 's',
          allowDuplicates: false,
          element: (raw, field) => asInt(raw, field: field),
        ),
        throwsA(
          isA<JsonCastException>().having((e) => e.field, 'field', 's[2]'),
        ),
      );
    });
  });
}
