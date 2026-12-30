import 'package:safe_json_cast/safe_json_cast.dart';
import 'package:test/test.dart';

void main() {
  test('castEach names the concrete path when an entry has the wrong shape',
      () {
    final Map<String, dynamic> json = {
      'a': [
        {'b': 1},
        'oops',
      ],
    };
    expect(
      () => json.castEach('a[*].b', asInt),
      throwsA(isA<JsonCastException>().having((e) => e.field, 'field', 'a[1]')),
    );
    expect(
      () => json.castEach('a[*][0]', asInt),
      throwsA(isA<JsonCastException>().having((e) => e.field, 'field', 'a[0]')),
    );
  });

  test('a comma decimal separator alone is not stripped as grouping', () {
    expect(asLocalizedNum('1,5', field: 'p', decimalSeparator: ','), 1.5);
    expect(
      () => asLocalizedNum('1.234,5', field: 'p', decimalSeparator: ','),
      throwsFormatException,
    );
  });

  test('a dot group separator alone still groups', () {
    expect(asLocalizedNum('1.234', field: 'p', groupSeparator: '.'), 1234);
    expect(
        asLocalizedNum('1.234.567', field: 'p', groupSeparator: '.'), 1234567);
  });

  test('asInt keeps the whole native int range', () {
    for (final String text in [
      '9223372036854775807',
      '-9223372036854775808',
    ]) {
      expect(asInt(int.parse(text), field: 'id'), int.parse(text));
    }
  }, testOn: 'vm');

  test('asMinorUnits stops exactly after 2^53', () {
    expect(asMinorUnits('90071992547409.92', field: 'a'),
        int.parse('9007199254740992'));
    for (final String text in ['90071992547409.93', '9' * 40]) {
      expect(() => asMinorUnits(text, field: 'a'), throwsFormatException);
    }
  });

  test('asWebUrl rejects a blank or control character in the host', () {
    for (final String text in ['http://exa mple.com', 'https://a.com\nx']) {
      expect(() => asWebUrl(text, field: 'u'), throwsFormatException);
    }
    expect(asWebUrl('https://a.io/my file', field: 'u').host, 'a.io');
  });

  test('space grouping accepts no-break spaces', () {
    expect(
      asLocalizedNum('1\u00A0234\u202F567,5',
          field: 'p', groupSeparator: ' ', decimalSeparator: ','),
      1234567.5,
    );
  });

  test('out of range and overflow quote the value as it arrived', () {
    Matcher carries(Object value) => throwsA(
        isA<JsonCastException>().having((e) => e.value, 'value', value));
    expect(
      () => asLocalizedNum('9,5',
          field: 'p', decimalSeparator: ',', groupSeparator: '.', max: 1),
      carries('9,5'),
    );
    expect(() => asLocalizedNum('9' * 400, field: 'p'), carries('9' * 400));
    expect(() => asEpochDateTime('9999999999999999', field: 't'),
        carries('9999999999999999'));
  });

  test('partial parsing of plain, escaped and control-character strings', () {
    expect(parsePartialJson(r'["ab", "a\nb", "é"]').value, ['ab', 'a\nb', 'é']);
    expect(() => parsePartialJson('["a\nb"]'), throwsFormatException);
  });
}
