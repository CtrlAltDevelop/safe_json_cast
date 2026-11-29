import 'package:safe_json_cast/safe_json_cast.dart';
import 'package:test/test.dart';

void main() {
  group('collectErrors', () {
    test('returns nothing when every field casts cleanly', () {
      final Map<String, dynamic> json = <String, dynamic>{
        'symbol': 'BTC',
        'price': '42.5',
      };

      final List<JsonCastException> errors = json.collectErrors(
        <String, JsonCast<Object?>>{'symbol': asString, 'price': asDouble},
      );

      expect(errors, isEmpty);
    });

    test('reports every bad field, not just the first', () {
      final Map<String, dynamic> json = <String, dynamic>{
        'symbol': 'BTC',
        'price': 'n/a',
        'qty': <String>['nope'],
      };

      final List<JsonCastException> errors = json.collectErrors(
        <String, JsonCast<Object?>>{
          'symbol': asString,
          'price': asDouble,
          'qty': asInt,
          'missing': asString,
        },
      );

      expect(errors.map((JsonCastException e) => e.field), <String>[
        'price',
        'qty',
        'missing',
      ]);
      expect(errors.first.expectedType, 'double');
    });

    test('reads nested paths the way castAt does', () {
      final Map<String, dynamic> json = <String, dynamic>{
        'data': <String, dynamic>{
          'orders': <dynamic>[
            <String, dynamic>{'qty': 'x'},
          ],
        },
      };

      final List<JsonCastException> errors = json.collectErrors(
        <String, JsonCast<Object?>>{'data.orders[0].qty': asInt},
      );

      expect(errors.single.field, 'data.orders[0].qty');
    });

    test('collects the failure of an unwalkable path instead of throwing', () {
      final Map<String, dynamic> json = <String, dynamic>{'user': 'alice'};

      final List<JsonCastException> errors = json.collectErrors(
        <String, JsonCast<Object?>>{'user.name': asString},
      );

      expect(errors, hasLength(1));
    });

    test('returns an unmodifiable list', () {
      final List<JsonCastException> errors = <String, dynamic>{}.collectErrors(
        <String, JsonCast<Object?>>{'a': asString},
      );

      expect(() => errors.clear(), throwsA(isA<UnsupportedError>()));
    });
  });

  group('rejectUnknownKeys', () {
    test('passes when every key is allowed', () {
      final Map<String, dynamic> json = <String, dynamic>{'a': 1, 'b': 2};

      expect(
        () => json.rejectUnknownKeys(<String>{'a', 'b', 'c'}),
        returnsNormally,
      );
    });

    test('names the single unexpected key', () {
      final Map<String, dynamic> json = <String, dynamic>{
        'a': 1,
        'lastPrice': 2,
      };

      expect(
        () => json.rejectUnknownKeys(<String>{'a'}),
        throwsA(
          isA<JsonCastException>()
              .having((JsonCastException e) => e.field, 'field', 'lastPrice')
              .having(
                (JsonCastException e) => e.message,
                'message',
                'Unexpected field "lastPrice", expected one of a.',
              ),
        ),
      );
    });

    test('names every unexpected key in one message', () {
      final Map<String, dynamic> json = <String, dynamic>{
        'a': 1,
        'x': 2,
        'y': 3,
      };

      expect(
        () => json.rejectUnknownKeys(<String>{'a', 'b'}),
        throwsA(
          isA<JsonCastException>().having(
            (JsonCastException e) => e.message,
            'message',
            'Unexpected fields "x", "y", expected one of a, b.',
          ),
        ),
      );
    });

    test('is a FormatException, like every other failure here', () {
      expect(
        () => <String, dynamic>{'x': 1}.rejectUnknownKeys(<String>{}),
        throwsFormatException,
      );
    });
  });

  group('nullable collection shorthands', () {
    test('map a missing or null field to null', () {
      final Map<String, dynamic> json = <String, dynamic>{'tags': null};

      expect(json.asNullableStringList('tags'), isNull);
      expect(json.asNullableIntList('absent'), isNull);
      expect(json.asNullableDoubleList('absent'), isNull);
      expect(json.asNullableMapList('absent'), isNull);
      expect(json.asNullableStringSet('tags'), isNull);
    });

    test('cast through to the non-null shorthand when present', () {
      final Map<String, dynamic> json = <String, dynamic>{
        'tags': <dynamic>['a', 'b', 'a'],
        'ids': <dynamic>['1', 2],
        'prices': <dynamic>['1.5', 2],
        'rows': <dynamic>[
          <String, dynamic>{'k': 1},
        ],
      };

      expect(json.asNullableStringList('tags'), <String>['a', 'b', 'a']);
      expect(json.asNullableIntList('ids'), <int>[1, 2]);
      expect(json.asNullableDoubleList('prices'), <double>[1.5, 2.0]);
      expect(json.asNullableMapList('rows'), <Map<String, dynamic>>[
        <String, dynamic>{'k': 1},
      ]);
      expect(json.asNullableStringSet('tags'), <String>{'a', 'b'});
    });

    test('still reject a duplicate when asNullableStringSet forbids one', () {
      final Map<String, dynamic> json = <String, dynamic>{
        'tags': <dynamic>['a', 'a'],
      };

      expect(
        () => json.asNullableStringSet('tags', allowDuplicates: false),
        throwsFormatException,
      );
    });

    test('still name the failing element of a present list', () {
      final Map<String, dynamic> json = <String, dynamic>{
        'ids': <dynamic>[1, 'nope'],
      };

      expect(
        () => json.asNullableIntList('ids'),
        throwsA(
          isA<JsonCastException>().having(
            (JsonCastException e) => e.field,
            'field',
            'ids[1]',
          ),
        ),
      );
    });
  });
}
