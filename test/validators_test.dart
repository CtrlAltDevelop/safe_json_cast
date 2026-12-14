import 'package:safe_json_cast/safe_json_cast.dart';
import 'package:test/test.dart';

void main() {
  group('validators', () {
    test('required rejects null, blank text and empty collections', () {
      final Validator<Object?> check = required();
      expect(check('x'), isNull);
      expect(check(0), isNull);
      expect(check(null), isNotNull);
      expect(check('  '), isNotNull);
      expect(check(<int>[]), isNotNull);
    });

    test('inRange checks inclusive bounds', () {
      final Validator<num> check = inRange(1, 10);
      expect(check(1), isNull);
      expect(check(10), isNull);
      expect(check(11), contains('1..10'));
      expect(check(0), isNotNull);
    });

    test('matches checks a pattern', () {
      final Validator<String> check = matchesPattern(RegExp(r'^[A-Z]{3}$'));
      expect(check('USD'), isNull);
      expect(check('usd'), isNotNull);
    });

    test('allValid returns the first failure and skips none passing', () {
      final Validator<String> check = allValid(<Validator<String>>[
        required(),
        matchesPattern(RegExp(r'^\d+$')),
      ]);
      expect(check('42'), isNull);
      expect(check(''), contains('required'));
      expect(check('x'), contains('match'));
    });
  });

  group('asValidated', () {
    test('returns the cast value when every validator passes', () {
      expect(
        asValidated<int>(
          '5',
          field: 'qty',
          cast: asInt,
          validators: <Validator<int>>[inRange(1, 10)],
        ),
        5,
      );
    });

    test('throws a JsonCastException naming field and reason', () {
      expect(
        () => asValidated<int>(
          '50',
          field: 'qty',
          cast: asInt,
          validators: <Validator<int>>[inRange(1, 10)],
        ),
        throwsA(
          isA<JsonCastException>()
              .having((e) => e.field, 'field', 'qty')
              .having((e) => e.value, 'value', '50')
              .having((e) => e.message, 'message', contains('qty')),
        ),
      );
    });

    test('cast failures still surface unchanged', () {
      expect(
        () => asValidated<int>('x', field: 'qty', cast: asInt),
        throwsA(isA<JsonCastException>()),
      );
    });
  });
}
