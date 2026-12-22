import 'dart:convert';

import 'package:safe_json_cast/safe_json_cast.dart';
import 'package:test/test.dart';

Matcher throwsCastFor(String field) =>
    throwsA(isA<JsonCastException>().having((e) => e.field, 'field', field));

void main() {
  group('asUnion', () {
    final Map<String, String Function(Map<String, dynamic>, String)> variants =
        <String, String Function(Map<String, dynamic>, String)>{
          'card': (json, field) => 'card ${json.asString('last4')}',
          'cash': (json, field) => 'cash at $field',
        };

    test('picks the variant named by the discriminator', () {
      final Map<String, dynamic> json = <String, dynamic>{
        'pay': <String, dynamic>{'type': 'card', 'last4': '4242'},
      };
      expect(json.asUnion('pay', variants: variants), 'card 4242');
      expect(
        asUnion(
          <String, dynamic>{'kind': 'cash'},
          field: 'pay',
          discriminator: 'kind',
          variants: variants,
        ),
        'cash at pay',
      );
      expect(json.asNullableUnion('none', variants: variants), isNull);
    });

    test('names the discriminator when it is unknown or missing', () {
      for (final Map<String, dynamic> raw in <Map<String, dynamic>>[
        <String, dynamic>{'type': 'gold'},
        <String, dynamic>{},
      ]) {
        expect(
          () => asUnion(raw, field: 'pay', variants: variants),
          throwsCastFor('pay.type'),
        );
      }
    });
  });

  group('castEach', () {
    final Map<String, dynamic> json = <String, dynamic>{
      'data': <String, dynamic>{
        'orders': <Object?>[
          <String, dynamic>{
            'fills': <Object?>[1, 2],
            'price': '5',
          },
          <String, dynamic>{
            'fills': <Object?>[3],
          },
        ],
      },
    };

    test('casts every match, across nested wildcards', () {
      expect(json.castEach('data.orders[*].fills[*]', asInt), <int>[1, 2, 3]);
      expect(json.castEach('data.orders[*].price', asNullableInt), <int?>[
        5,
        null,
      ]);
    });

    test('names the concrete path that failed', () {
      expect(
        () => json.castEach('data.orders[*].price', asInt),
        throwsCastFor('data.orders[1].price'),
      );
      expect(
        () => json.castEach('data.missing[*].price', asInt),
        throwsCastFor('data.missing'),
      );
      expect(() => json.castEach('data[*]', asInt), throwsCastFor('data'));
    });
  });

  group('castFirstOf', () {
    test('takes the first path that has a value', () {
      final Map<String, dynamic> json = <String, dynamic>{'a': null, 'b': '2'};
      expect(json.castFirstOf(<String>['a', 'b', 'c'], asInt), 2);
    });

    test('lets the cast decide when none has one', () {
      final Map<String, dynamic> json = <String, dynamic>{};
      expect(json.castFirstOf(<String>['a', 'b'], asNullableInt), isNull);
      expect(
        () => json.castFirstOf(<String>['a', 'b'], asInt),
        throwsCastFor('a | b'),
      );
      expect(() => json.castFirstOf(<String>[], asInt), throwsArgumentError);
    });
  });

  test('asOneOf accepts only an allowed value, after casting', () {
    final Map<String, dynamic> json = <String, dynamic>{'n': '2', 's': 'x'};
    expect(json.asOneOf('n', asInt, <int>{1, 2}), 2);
    expect(json.asNullableOneOf('gone', asInt, <int>{1}), isNull);
    expect(
      () => json.asOneOf('s', asString, <String>{'y'}),
      throwsCastFor('s'),
    );
  });

  group('asDateOnly', () {
    test('reads a calendar date as UTC midnight', () {
      expect(asDateOnly('2026-02-28', field: 'd'), DateTime.utc(2026, 2, 28));
      expect(
        asDateOnly(DateTime(2026, 3, 1, 23, 59), field: 'd'),
        DateTime.utc(2026, 3, 1),
      );
      expect(<String, dynamic>{}.asNullableDateOnly('d'), isNull);
    });

    test('rejects times and dates that do not exist', () {
      for (final Object? value in <Object?>[
        '2026-02-30',
        '2026-02-01T00:00:00Z',
        '20260201',
        20260201,
        null,
      ]) {
        expect(() => asDateOnly(value, field: 'd'), throwsCastFor('d'));
      }
    });
  });

  group('asMinorUnits', () {
    test('converts exactly, without floating point', () {
      expect(asMinorUnits('19.99', field: 'p'), 1999);
      expect(asMinorUnits(19.99, field: 'p'), 1999);
      expect(asMinorUnits(' 1,234.5 ', field: 'p'), 123450);
      expect(asMinorUnits('-.05', field: 'p'), -5);
      expect(asMinorUnits('1.2300', field: 'p'), 123);
      expect(asMinorUnits(7, field: 'p', decimals: 0), 7);
      expect(<String, dynamic>{'p': '0.001'}.asMinorUnits('p', decimals: 3), 1);
      expect(<String, dynamic>{}.asNullableMinorUnits('p'), isNull);
    });

    test('accepts a comma only as three-digit grouping', () {
      expect(asMinorUnits('1,234,567.89', field: 'p'), 123456789);
      expect(asMinorUnits('-12,000', field: 'p'), -1200000);
      for (final String value in <String>[
        '1,5',
        '1,50',
        '12,34.5',
        '1,2345',
        '1234,567',
        ',500',
        '0,500',
        '1,,000',
        '1,000,',
        '1.000,5',
        '0.0,01',
      ]) {
        expect(
          () => asMinorUnits(value, field: 'p'),
          throwsCastFor('p'),
          reason: value,
        );
      }
    });

    test('rejects rather than rounds or overflows', () {
      for (final Object? value in <Object?>[
        '1.005',
        '.',
        '',
        '1e3',
        '90071992547409.93',
        double.nan,
        true,
      ]) {
        expect(
          () => asMinorUnits(value, field: 'p'),
          throwsCastFor('p'),
          reason: '$value',
        );
      }
      expect(
        () => asMinorUnits('1', field: 'p', decimals: -1),
        throwsArgumentError,
      );
    });
  });

  group('asJsonObject', () {
    test('decodes text, bytes and maps', () {
      expect(asJsonObject('{"a":1}', field: 'j'), <String, dynamic>{'a': 1});
      expect(
        asJsonObject(utf8.encode('{"a":"é"}'), field: 'j'),
        <String, dynamic>{'a': 'é'},
      );
      expect(
        <String, dynamic>{
          'j': <String, dynamic>{'a': 1},
        }.asJsonObject('j'),
        <String, dynamic>{'a': 1},
      );
      expect(<String, dynamic>{}.asNullableJsonObject('j'), isNull);
    });

    test('fails as a cast error without echoing the payload', () {
      for (final Object? value in <Object?>[
        '{"secret": ',
        '[1]',
        <int>[0xff],
        <int>[256],
        3,
      ]) {
        expect(
          () => asJsonObject(value, field: 'j'),
          throwsA(
            isA<JsonCastException>().having(
              (e) => e.message,
              'message',
              isNot(contains('secret')),
            ),
          ),
          reason: '$value',
        );
      }
    });
  });

  test('asUuid validates the shape and lowercases', () {
    const String id = '123E4567-E89B-12D3-A456-426614174000';
    expect(asUuid(id, field: 'id'), id.toLowerCase());
    expect(<String, dynamic>{}.asNullableUuid('id'), isNull);
    expect(
      () => <String, dynamic>{'id': '123e4567'}.asUuid('id'),
      throwsCastFor('id'),
    );
    expect(() => asUuid('${id}0', field: 'id'), throwsCastFor('id'));
  });

  test('lengthBetween bounds strings, lists and maps', () {
    final Validator<Object?> check = lengthBetween(2, 3);
    expect(check('ab'), isNull);
    expect(check('\u{1F600}\u{1F600}'), isNull);
    expect(check(<int>[1, 2, 3]), isNull);
    expect(check(<int, int>{1: 1}), contains('2..3'));
    expect(check('abcd'), contains('2..3'));
    expect(check(5), isNotNull);
    expect(
      asValidated(
        'abc',
        field: 'c',
        cast: asString,
        validators: <Validator<String>>[lengthBetween(3, 3)],
      ),
      'abc',
    );
    expect(() => lengthBetween(3, 2), throwsArgumentError);
  });

  group('redactKeys', () {
    tearDown(() => JsonCastException.redactKeys = const <String>{});

    JsonCastException failure(void Function() cast) {
      try {
        cast();
      } on JsonCastException catch (error) {
        return error;
      }
      fail('expected a throw');
    }

    test('keeps the value of a redacted field out of the error', () {
      JsonCastException.redactKeys = const <String>{'Token'};
      for (final String path in <String>['token', 'auth.token[0]']) {
        final JsonCastException e = failure(() => asInt('s3cret', field: path));
        expect(e.toString(), isNot(contains('s3cret')));
        expect(e.value, JsonCastException.redacted);
        expect(e.field, path);
        expect(e.message, contains('expected int'));
      }
    });

    test('covers a failing value that holds a redacted key', () {
      JsonCastException.redactKeys = const <String>{'token'};
      final JsonCastException e = failure(
        () => asInt(<Object?>[
          <String, dynamic>{'token': 's3cret'},
        ], field: 'auth'),
      );
      expect(e.toString(), isNot(contains('s3cret')));
    });

    test('leaves other fields, nulls and the default alone', () {
      expect(failure(() => asInt('x', field: 'token')).value, 'x');
      JsonCastException.redactKeys = const <String>{'token'};
      expect(failure(() => asInt('x', field: 'tokens')).value, 'x');
      expect(
        failure(() => asInt(null, field: 'token')).message,
        contains('null'),
      );
    });
  });
}
