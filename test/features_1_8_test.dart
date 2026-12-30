import 'dart:convert';
import 'dart:typed_data';

import 'package:safe_json_cast/safe_json_cast.dart';
import 'package:test/test.dart';

/// A [JsonCastException] for [field].
Matcher failsOn(String field) =>
    throwsA(isA<JsonCastException>().having((e) => e.field, 'field', field));

JsonCastException failure(void Function() run) {
  try {
    run();
  } on JsonCastException catch (error) {
    return error;
  }
  fail('did not throw');
}

int age(Map<String, dynamic> json) => json.asInt('age');

void main() {
  group('asObject', () {
    test('builds a model and re-paths its failure', () {
      final json = <String, dynamic>{
        'user': {'age': '3'},
        'bad': {'age': 'x'},
        'list': [
          {'age': 1},
          {'age': null},
        ],
      };
      expect(json.asObject('user', fromJson: age), 3);
      expect(json.asNullableObject('none', fromJson: age), isNull);
      final error = failure(() => json.asObject('bad', fromJson: age));
      expect(error.field, 'bad.age');
      expect(error.message, 'Field "bad.age"="x" cannot be parsed as int.');
      expect(() => json.asObjectList('list', fromJson: age),
          failsOn('list[1].age'));
      expect(json.asNullableObjectList('none', fromJson: age), isNull);
      expect(() => json.asObject('list', fromJson: age), failsOn('list'));
    });

    test('nests', () {
      expect(
        () => asObject({'in': <String, dynamic>{}},
            field: 'a', fromJson: (j) => j.asObject('in', fromJson: age)),
        failsOn('a.in.age'),
      );
    });
  });

  group('exception report', () {
    test('under keeps messages that do not quote the field', () {
      final error = failure(() => valueAtPath({}, 'a[0'));
      expect(error.under('root').message, startsWith('In "root": Path'));
    });

    test('under redacts by the new path', () {
      JsonCastException.redactKeys = const {'auth'};
      addTearDown(() => JsonCastException.redactKeys = const {});
      final error = failure(() => asInt('hunter2', field: 'pin')).under('auth');
      expect(error.message, isNot(contains('hunter2')));
      expect(error.value, JsonCastException.redacted);
    });

    test('jsonPointer and toReport', () {
      final error = failure(() => asInt('x', field: 'data.a/b~[0][1].n'));
      expect(error.jsonPointer, '/data/a~1b~0/0/1/n');
      expect(failure(() => asInt('x', field: '[2].n')).jsonPointer, '/2/n');
      expect(failure(() => asInt('x', field: '')).jsonPointer, '');
      expect(jsonDecode(jsonEncode(error.toReport())), {
        'field': 'data.a/b~[0][1].n',
        'pointer': '/data/a~1b~0/0/1/n',
        'expected': 'int',
        'message': error.message,
      });
    });
  });

  test('tuples', () {
    final (double price, int qty) =
        asTuple2(['1.5', '2'], field: 'l', first: asDouble, second: asInt);
    expect((price, qty), (1.5, 2));
    final json = <String, dynamic>{
      't': [1, 'a', true]
    };
    expect(json.asTuple3('t', first: asInt, second: asString, third: asBool),
        (1, 'a', true));
    expect(json.asNullableTuple2('n', first: asInt, second: asInt), isNull);
    expect(
        json.asNullableTuple3('n', first: asInt, second: asInt, third: asInt),
        isNull);
    expect(
        () => json.asTuple2('t', first: asInt, second: asString), failsOn('t'));
    expect(() => asTuple2(1, field: 'x', first: asInt, second: asInt),
        failsOn('x'));
    expect(() => asTuple2([1, 'z'], field: 'x', first: asInt, second: asInt),
        failsOn('x[1]'));
  });

  test('asKeyedMap', () {
    double entry(Object? raw, String f) => asDouble(raw, field: f);
    final json = <String, dynamic>{
      'm': {'7': '1.5'},
      'dup': {'1': 1, '01': 2},
      'bad': {'k': 1},
    };
    expect(json.asKeyedMap('m', key: asInt, entry: entry), {7: 1.5});
    expect(json.asNullableKeyedMap('n', key: asInt, entry: entry), isNull);
    expect(() => json.asKeyedMap('dup', key: asInt, entry: entry),
        failsOn('dup.01'));
    expect(() => json.asKeyedMap('bad', key: asInt, entry: entry),
        failsOn('bad.k'));
  });

  test('asLenientMapOf drops and reports', () {
    final skipped = <String>[];
    final json = <String, dynamic>{
      'm': {'a': 1, 'b': 'x'}
    };
    expect(
      json.asLenientMapOf('m',
          entry: (r, f) => asInt(r, field: f),
          onSkip: (e) => skipped.add(e.field)),
      {'a': 1},
    );
    expect(skipped, ['m.b']);
    expect(
        () => asLenientMapOf([], field: 'm', entry: (r, f) => r), failsOn('m'));
  });

  test('asDelimitedList', () {
    int element(Object? raw, String f) => asInt(raw, field: f);
    final json = <String, dynamic>{
      's': ' 1, 2,,3 ',
      'e': '',
      'l': [4]
    };
    expect(json.asDelimitedList('s', element: element), [1, 2, 3]);
    expect(json.asDelimitedList('e', element: element), isEmpty);
    expect(json.asDelimitedList('l', element: element), [4]);
    expect(json.asNullableDelimitedList('n', element: element), isNull);
    expect(
        () => asDelimitedList('1|x',
            field: 'd', element: element, separator: '|'),
        failsOn('d[1]'));
    expect(
        () => asDelimitedList(3, field: 'd', element: element), failsOn('d'));
    expect(
        () => asDelimitedList('a', field: 'd', element: element, separator: ''),
        throwsArgumentError);
  });

  test('asJsonArray', () {
    final json = <String, dynamic>{'a': '[1,2]', 'o': '{}', 'x': '['};
    expect(json.asJsonArray('a'), [1, 2]);
    expect(asJsonArray(utf8.encode('[3]'), field: 'b'), [3]);
    expect(asJsonArray(<int>[4], field: 'c'), [4]);
    expect(json.asNullableJsonArray('n'), isNull);
    expect(() => json.asJsonArray('o'), failsOn('o'));
    expect(() => json.asJsonArray('x'), failsOn('x'));
  });

  test('asHexBytes', () {
    expect(asHexBytes('0x0aFF', field: 'h'), [10, 255]);
    expect(<String, dynamic>{'h': ''}.asHexBytes('h'), isEmpty);
    expect(asHexBytes(Uint8List(1), field: 'h'), [0]);
    expect(asNullableHexBytes(null, field: 'h'), isNull);
    for (final bad in <Object?>['abc', 'zz', 1, null]) {
      expect(() => asHexBytes(bad, field: 'h'), failsOn('h'));
    }
  });

  test('asHexColor', () {
    expect(asHexColor('#1e90ff', field: 'c'), 0xFF1E90FF);
    expect(asHexColor('1E90FF80', field: 'c'), 0x801E90FF);
    expect(asHexColor('#fff', field: 'c'), 0xFFFFFFFF);
    expect(asHexColor('#f008', field: 'c'), 0x88FF0000);
    expect(<String, dynamic>{}.asNullableHexColor('c'), isNull);
    for (final bad in <Object?>['#12345', 'red', '', 0xFFFFFF]) {
      expect(() => asHexColor(bad, field: 'c'), failsOn('c'));
    }
  });

  test('asWebUrl', () {
    expect(
        <String, dynamic>{'u': ' https://a.io/x '}.asWebUrl('u').host, 'a.io');
    expect(asNullableWebUrl(null, field: 'u'), isNull);
    for (final bad in [
      '',
      '/x',
      'javascript:alert(1)',
      'https://',
      'ftp://a'
    ]) {
      expect(() => asWebUrl(bad, field: 'u'), failsOn('u'));
    }
  });

  test('asTimeOfDay', () {
    expect(asTimeOfDay('09:30', field: 't'),
        const Duration(hours: 9, minutes: 30));
    expect(<String, dynamic>{'t': '23:59:59.5'}.asTimeOfDay('t'),
        const Duration(hours: 23, minutes: 59, seconds: 59, milliseconds: 500));
    expect(asNullableTimeOfDay(null, field: 't'), isNull);
    for (final bad in ['24:00', '9:30', '12:60', '12:00Z', '']) {
      expect(() => asTimeOfDay(bad, field: 't'), failsOn('t'));
    }
  });

  test('asDecimalString', () {
    expect(asDecimalString(' +1,234.500 ', field: 'd'), '1234.500');
    expect(asDecimalString('-.5', field: 'd'), '-0.5');
    expect(asDecimalString('007', field: 'd'), '7');
    expect(<String, dynamic>{'d': '0.123456789012345678'}.asDecimalString('d'),
        '0.123456789012345678');
    expect(asNullableDecimalString(null, field: 'd'), isNull);
    for (final bad in <Object?>['1,5', '1e3', '', '.', 1e21, true]) {
      expect(() => asDecimalString(bad, field: 'd'), failsOn('d'));
    }
  });

  test('blankAsNull', () {
    final cast = blankAsNull(asDouble, also: {'N/A'});
    for (final blank in <Object?>[null, '', '  ', ' n/a ']) {
      expect(cast(blank, field: 'p'), isNull);
    }
    expect(cast('2', field: 'p'), 2.0);
    expect(() => cast('x', field: 'p'), failsOn('p'));
    expect(<String, dynamic>{'p': ''}.castAt('p', blankAsNull(asInt)), isNull);
  });
}
