import 'package:safe_json_cast/safe_json_cast.dart';
import 'package:test/test.dart';

final Matcher throwsCast = throwsA(isA<JsonCastException>());

enum Side { buy, sell }

void main() {
  test('rejects dates and times that would roll over', () {
    for (final String text in <String>[
      '2026-02-30',
      '2025-02-29',
      '2026-13-01',
      '2026-00-10',
      '2026-01-00',
      '20260230',
      '2026-01-01T25:00:00Z',
      '2026-01-01T10:61:00Z',
      '2026-01-01T10:00:61Z',
      '2026-01-01T24:30:00Z',
    ]) {
      expect(() => asDateTime(text, field: 'at'), throwsCast, reason: text);
    }
    expect(asDateTime('2028-02-29', field: 'at'), DateTime(2028, 2, 29));
    expect(
      asDateTime('2026-01-01T24:00:00Z', field: 'at'),
      DateTime.utc(2026, 1, 2),
    );
  });

  // Only bites in a zone with DST: run with TZ=America/New_York to see it.
  test('MissingZone.utc keeps the wall clock inside a DST gap', () {
    for (final (String text, DateTime expected) in <(String, DateTime)>[
      ('2026-03-08T02:30:00', DateTime.utc(2026, 3, 8, 2, 30)),
      ('2026-03-29T03:30:00', DateTime.utc(2026, 3, 29, 3, 30)),
    ]) {
      expect(
        asDateTime(text, field: 'at', missingZone: MissingZone.utc),
        expected,
      );
    }
  });

  test('asInt rejects what an int cannot hold instead of clamping', () {
    for (final Object value in <Object>[1e300, -1e300, '1e300', 1e19]) {
      expect(() => asInt(value, field: 'n'), throwsCast, reason: '$value');
    }
    expect(() => asDateTime(-1e300, field: 'at'), throwsCast);
  });

  test('asEnumByIndex rejects non-finite numbers with a cast error', () {
    for (final double value in <double>[
      double.nan,
      double.infinity,
      double.negativeInfinity,
    ]) {
      expect(
        () => asEnumByIndex(value, field: 'side', values: Side.values),
        throwsCast,
      );
    }
  });

  test('asIsoDuration rejects overflow instead of wrapping or crashing', () {
    for (final String text in <String>[
      'P999999999999999999999D',
      'P999999999999D',
      'PT999999999999999H',
      '-P200000D',
    ]) {
      expect(() => asIsoDuration(text, field: 'ttl'), throwsCast, reason: text);
    }
    expect(
      asIsoDuration('P100000D', field: 'ttl'),
      const Duration(days: 100000),
    );
  });

  test('a malformed bracket in a path throws instead of being dropped', () {
    final Map<String, dynamic> json = <String, dynamic>{
      'a': <Object?>[1],
    };
    for (final String path in <String>['a[0', 'a[0]x', 'a[0]]', 'a[']) {
      expect(() => json.valueAt(path), throwsCast, reason: path);
    }
    expect(json.valueAt('a[0]'), 1);
  });
}
