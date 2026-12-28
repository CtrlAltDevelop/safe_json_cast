import 'dart:async';
import 'dart:convert';

import 'package:safe_json_cast/safe_json_cast.dart';
import 'package:test/test.dart';

Object? valueOf(String source) => parsePartialJson(source).value;

void main() {
  const document = r'''
 {"title": "Caf\u00e9 \ud83d\ude00 \"q\" 😀\n", "n": [0, -1.5e+3, 12, []],
  "o": {"t": true, "f": false, "z": null, "e": {}}, "last": "x\\"} ''';

  group('parsePartialJson', () {
    test('agrees with jsonDecode on whole documents', () {
      for (final source in [
        document,
        '[]',
        '{}',
        '"a"',
        '12',
        '-0',
        '99999999999999999999',
        'null',
        '{"a":1,"a":2}',
      ]) {
        final result = parsePartialJson(source);
        expect(result.value, jsonDecode(source), reason: source);
        expect(result.isComplete, isTrue, reason: source);
      }
    });

    test('reads every prefix of a document without throwing', () {
      final end = document.trimRight().length;
      for (var i = 0; i < end; i++) {
        final result = parsePartialJson(document.substring(0, i));
        expect(result.isComplete, isFalse, reason: 'prefix $i');
        expect(() => utf8.encode(jsonEncode(result.value)), returnsNormally);
        expect(jsonEncode(result.value), isNot(contains(r'\ud83d')));
      }
    });

    test('only ever reports scalars the finished document has', () {
      final whole = jsonDecode(document) as Map<String, dynamic>;
      for (var i = 0; i < document.length; i++) {
        final value = valueOf(document.substring(0, i));
        final numbers = value is Map ? value['n'] as List? : null;
        final expected = whole['n'] as List;
        expect(numbers ?? const [], expected.take(numbers?.length ?? 0));
      }
    });

    test('leaves out unfinished numbers, literals and keys', () {
      expect(valueOf('{"a": 1, "b": 12'), {'a': 1});
      expect(valueOf('{"a": 1, "b": tr'), {'a': 1});
      expect(valueOf('{"a": 1, "b": true'), {'a': 1});
      expect(valueOf('{"a": 1, "b":'), {'a': 1});
      expect(valueOf('{"a": 1, "b'), {'a': 1});
      expect(valueOf('{"a": 1,'), {'a': 1});
      expect(valueOf('[1, 2, -'), [1, 2]);
      expect(valueOf('[1, 2.'), [1]);
      expect(valueOf('[1, 2e'), [1]);
      expect(valueOf('tru'), isNull);
    });

    test('keeps an unfinished string up to a split escape', () {
      expect(valueOf(r'{"a": "Hel'), {'a': 'Hel'});
      expect(valueOf(r'{"a": "Hel\'), {'a': 'Hel'});
      expect(valueOf(r'{"a": "Hel\u00'), {'a': 'Hel'});
      expect(valueOf(r'{"a": "Hel\ud83d'), {'a': 'Hel'});
      expect(valueOf(r'{"a": "Hel\ud83d\ude0'), {'a': 'Hel'});
      expect(valueOf(r'{"a": "Hel\ud83d\ude00'), {'a': 'Hel😀'});
    });

    test('drops an unfinished string when asked', () {
      Object? strict(String source) =>
          parsePartialJson(source, keepPartialStrings: false).value;

      expect(strict('{"a": 1, "status": "fil'), {'a': 1});
      expect(strict('["x", "y'), ['x']);
      expect(strict('"x'), isNull);
      expect(strict('{"status": "filled"'), {'status': 'filled'});
    });

    test('has no value before one starts', () {
      for (final source in ['', '  \n', '`', '```', '```json', '```json\n']) {
        final result = parsePartialJson(source);
        expect(result.value, isNull, reason: source);
        expect(result.isComplete, isFalse, reason: source);
      }
    });

    test('skips a Markdown fence and what follows it', () {
      final whole = parsePartialJson('```json\n{"a": 1}\n```\nHope it helps!');
      expect(whole.value, {'a': 1});
      expect(whole.isComplete, isTrue);
      expect(valueOf('```\n{"a": "b'), {'a': 'b'});
      expect(parsePartialJson('```json{"a": 1}```').isComplete, isTrue);
      expect(valueOf('```json\n{"a": 1}\n``'), {'a': 1});
    });

    test('throws on text no continuation could fix', () {
      for (final source in [
        '{a',
        '{"a" 1',
        '{"a": nope',
        '{"a": 01',
        '{"a": 1.e',
        '{"a": 1 "b"',
        '{"a": 1,}',
        '[1,]',
        '[,',
        '[1}',
        ']',
        '{} x',
        'Here is the JSON: {',
        r'"\q',
        '"\n',
        '`{',
        '```\n{} `x',
        r'{"a":"\u1"}',
        r'{"a":"\uZZ',
      ]) {
        expect(
          () => parsePartialJson(source),
          throwsFormatException,
          reason: source,
        );
      }
    });

    test('names the offset but not the text', () {
      expect(
        () => parsePartialJson('{"token": "s3cret", nope'),
        throwsA(
          isFormatException
              .having((e) => e.offset, 'offset', 20)
              .having((e) => '$e', 'text', isNot(contains('s3cret'))),
        ),
      );
    });

    test('rejects hostile nesting instead of overflowing', () {
      expect(() => parsePartialJson('[' * 100000), throwsFormatException);
      expect(() => parsePartialJson('[' * 500), returnsNormally);
    });
  });

  group('partialJson', () {
    test('emits what has arrived so far, as separate snapshots', () async {
      final results =
          await Stream.fromIterable(['{"a": "x', '', 'y", "b": 1', '}'])
              .partialJson()
              .toList();

      expect(results.map((r) => r.value), [
        {'a': 'x'},
        {'a': 'xy'},
        {'a': 'xy', 'b': 1},
      ]);
      expect(results.map((r) => r.isComplete), [false, false, true]);
    });

    test('feeds the casts', () async {
      final last = await Stream.fromIterable(['{"price": "64,', '120.55"}'])
          .partialJson()
          .last;

      expect(asMap(last.value, field: 'reply').asDouble('price'), 64120.55);
    });

    test('reports malformed text once', () async {
      final errors = <Object>[];
      final done = Completer<void>();
      Stream.fromIterable(['{', 'x', 'y', 'z'])
          .partialJson()
          .listen((_) {}, onError: errors.add, onDone: done.complete);
      await done.future;

      expect(errors, [isFormatException]);
    });

    test('forwards source errors and cancels the source', () async {
      var cancelled = false;
      final source = StreamController<String>(onCancel: () => cancelled = true);
      final errors = <Object>[];
      final subscription =
          source.stream.partialJson().listen((_) {}, onError: errors.add);
      source.addError('offline');
      await pumpEventQueue();
      await subscription.cancel();

      expect(errors, ['offline']);
      expect(cancelled, isTrue);
    });

    test('keeps the text of each broadcast listener apart', () async {
      final source = StreamController<String>.broadcast();
      final parsed = source.stream.partialJson();
      final both = Future.wait([parsed.last, parsed.last]);
      source
        ..add('[1')
        ..add(']');
      await source.close();

      expect((await both).map((r) => r.value), [
        [1],
        [1],
      ]);
    });
  });
}
