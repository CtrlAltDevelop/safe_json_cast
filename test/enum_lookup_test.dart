import 'package:safe_json_cast/safe_json_cast.dart';
import 'package:test/test.dart';

enum _Status { open, filled }

enum _Other { alpha, beta }

void main() {
  group('asEnum lookup order', () {
    test('matches an exact enum name', () {
      expect(asEnum('open', field: 's', values: _Status.values), _Status.open);
    });

    test('still matches a name in another case', () {
      expect(
        asEnum('  FILLED ', field: 's', values: _Status.values),
        _Status.filled,
      );
    });

    test('lets a wire name outrank an enum name it collides with', () {
      // 'OPEN' folds onto the `open` entry, but the wire map claims it, and
      // the fast path must not steal the match back.
      expect(
        asEnum(
          'open',
          field: 's',
          values: _Status.values,
          wireNames: const <String, _Status>{'OPEN': _Status.filled},
        ),
        _Status.filled,
      );
    });

    test('keeps each enum its own lookup table', () {
      expect(asEnum('alpha', field: 's', values: _Other.values), _Other.alpha);
      expect(
        () => asEnum('alpha', field: 's', values: _Status.values),
        throwsFormatException,
      );
    });

    test('names every accepted spelling when nothing matches', () {
      expect(
        () => asEnum('closed', field: 'status', values: _Status.values),
        throwsA(
          isA<JsonCastException>().having(
            (JsonCastException e) => e.message,
            'message',
            'Field "status"="closed" is not one of [open, filled].',
          ),
        ),
      );
    });
  });
}
