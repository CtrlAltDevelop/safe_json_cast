import 'package:safe_json_cast/safe_json_cast.dart';
import 'package:test/test.dart';

void main() {
  group('collectListErrors', () {
    test('returns all values and no errors for a clean list', () {
      final result = collectListErrors<int>(
        <Object?>[1, '2', 3],
        field: 'qty',
        element: asInt,
      );
      expect(result.values, <int>[1, 2, 3]);
      expect(result.errors, isEmpty);
      expect(result.isValid, isTrue);
    });

    test('reports every bad element with its indexed path', () {
      final result = collectListErrors<int>(
        <Object?>[1, 'x', 3, null, 5],
        field: 'trades',
        element: asInt,
      );
      expect(result.values, <int>[1, 3, 5]);
      expect(result.errors.map((e) => e.field), <String>[
        'trades[1]',
        'trades[3]',
      ]);
      expect(result.isValid, isFalse);
    });

    test('keeps deeper paths raised by the element cast', () {
      final result = collectListErrors<int>(
        <Object?>[
          <String, Object?>{'p': 1},
          <String, Object?>{'p': 'bad'},
        ],
        field: 'rows',
        element: (Object? v, {required String field}) =>
            asMap(v, field: field).asInt('p'),
      );
      expect(result.errors, hasLength(1));
      expect(result.errors.single.field, 'p');
    });

    test('a non-list yields one error and no values', () {
      final result = collectListErrors<int>(
        'nope',
        field: 'qty',
        element: asInt,
      );
      expect(result.values, isEmpty);
      expect(result.errors.single.field, 'qty');
    });

    test('result lists are unmodifiable', () {
      final result = collectListErrors<int>(
        <Object?>[1],
        field: 'q',
        element: asInt,
      );
      expect(() => result.values.add(2), throwsUnsupportedError);
    });
  });
}
