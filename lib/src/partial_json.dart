import 'dart:async';
import 'dart:convert';
import 'dart:math';

/// What a possibly unfinished JSON text holds so far.
///
/// Returned by [parsePartialJson] and emitted by
/// [PartialJsonStream.partialJson].
class PartialJson {
  /// Creates a result holding [value].
  const PartialJson(this.value, {required this.isComplete});

  /// The decoded value so far, in the types `jsonDecode` produces.
  ///
  /// `null` until the first value starts. Every parse builds new maps and
  /// lists, so an earlier result never changes under you.
  final Object? value;

  /// Whether the text is a whole JSON document rather than a prefix of one.
  ///
  /// A stream whose last result is not complete was cut off.
  final bool isComplete;

  @override
  String toString() => 'PartialJson($value, isComplete: $isComplete)';
}

/// Parses JSON that may stop anywhere, such as a language model's reply while
/// it is still being generated.
///
/// Only what is certain is kept. A number, `true`, `false` or `null` that the
/// text ends in the middle of is left out, because `12` may yet become `123`,
/// and so is a key whose value has not started. An unfinished string is
/// returned as far as it goes; pass [keepPartialStrings] as false to leave it
/// out too, for fields such as enums and ids that mean nothing in part.
///
/// ```dart
/// parsePartialJson('{"title": "Hel').value;              // {title: Hel}
/// parsePartialJson('{"done": true, "count": 12').value;  // {done: true}
/// ```
///
/// A Markdown code fence around the JSON is skipped, along with any text after
/// the closing fence. Text that no continuation could make valid throws a
/// [FormatException] carrying the offset but not the text, which may hold
/// secrets.
PartialJson parsePartialJson(String source, {bool keepPartialStrings = true}) =>
    _PartialJsonParser(source, keepPartialStrings).parse();

/// Parses a stream of JSON fragments as they arrive.
extension PartialJsonStream on Stream<String> {
  /// Emits, for each non-empty fragment, everything received so far.
  ///
  /// See [parsePartialJson] for what is kept and for [keepPartialStrings].
  /// Malformed text emits one [FormatException], after which later fragments
  /// are ignored.
  ///
  /// ```dart
  /// await for (final reply in tokens.partialJson()) {
  ///   final json = asNullableMap(reply.value, field: 'reply') ?? const {};
  ///   showTitle(json.asNullableString('title') ?? '');
  /// }
  /// ```
  Stream<PartialJson> partialJson({bool keepPartialStrings = true}) =>
      Stream<PartialJson>.eventTransformed(
        this,
        (EventSink<PartialJson> out) =>
            _PartialJsonSink(out, keepPartialStrings),
      );
}

// shortcut: re-parses the whole text for every fragment, which is quadratic.
// Make the parser resumable if replies reach hundreds of kilobytes.
class _PartialJsonSink implements EventSink<String> {
  _PartialJsonSink(this._out, this._keepPartialStrings);

  final EventSink<PartialJson> _out;
  final bool _keepPartialStrings;
  final StringBuffer _text = StringBuffer();
  bool _failed = false;

  @override
  void add(String fragment) {
    if (_failed || fragment.isEmpty) return;
    _text.write(fragment);
    try {
      _out.add(
        parsePartialJson(
          _text.toString(),
          keepPartialStrings: _keepPartialStrings,
        ),
      );
    } on FormatException catch (error, stackTrace) {
      _failed = true;
      _out.addError(error, stackTrace);
    }
  }

  @override
  void addError(Object error, [StackTrace? stackTrace]) =>
      _out.addError(error, stackTrace);

  @override
  void close() => _out.close();
}

/// Stands for a value the text ends too early to know.
const Object _unknown = Object();

const int _quote = 0x22;
const int _comma = 0x2C;
const int _colon = 0x3A;
const int _openBracket = 0x5B;
const int _backslash = 0x5C;
const int _closeBracket = 0x5D;
const int _openBrace = 0x7B;
const int _closeBrace = 0x7D;

class _PartialJsonParser {
  _PartialJsonParser(this._source, this._keepPartialStrings);

  /// Nesting past this throws, rather than overflowing the stack.
  static const int _maxDepth = 512;

  static const String _fence = '```';
  static final RegExp _infoEnd = RegExp(r'[\n{\[]');
  static final RegExp _hexPrefix = RegExp(r'^[0-9a-fA-F]{0,4}$');
  static final RegExp _scalarEnd = RegExp(r'[\s,:\[\]{}"`]');
  static final RegExp _numberPrefix =
      RegExp(r'^-?(?:(?:0|[1-9]\d*)(?:\.\d*|(?:\.\d+)?[eE][+-]?\d*)?)?$');

  final String _source;
  final bool _keepPartialStrings;
  int _at = 0;

  /// Whether the text ended inside the value being read.
  bool _truncated = false;

  bool get _atEnd => _at >= _source.length;

  PartialJson parse() {
    _skipWhitespace();
    final bool fenced = !_atEnd && _source[_at] == '`';
    if (fenced && !_skipOpeningFence()) {
      return const PartialJson(null, isComplete: false);
    }
    _skipWhitespace();
    if (_atEnd) return const PartialJson(null, isComplete: false);

    final Object? value = _readValue(0);
    _skipWhitespace();
    final String rest = fenced ? _source.substring(_at) : '';
    final bool closesFence =
        fenced && (rest.startsWith(_fence) || _fence.startsWith(rest));
    if (!_atEnd && !closesFence) {
      _fail('Unexpected text after the JSON value');
    }
    return PartialJson(
      identical(value, _unknown) ? null : value,
      isComplete: !_truncated,
    );
  }

  /// Moves past "```json"; false if the text ends first.
  bool _skipOpeningFence() {
    final String opening = _source.substring(_at);
    if (!opening.startsWith(_fence) && !_fence.startsWith(opening)) {
      _fail('Unexpected character');
    }
    final int end = _source.indexOf(_infoEnd, _at);
    if (end < 0) return false;
    _at = end;
    return true;
  }

  Object? _readValue(int depth) {
    if (depth > _maxDepth) _fail('Nesting deeper than $_maxDepth levels');
    switch (_source.codeUnitAt(_at)) {
      case _openBrace:
        return _readObject(depth);
      case _openBracket:
        return _readArray(depth);
      case _quote:
        final String text = _readString();
        return _truncated && !_keepPartialStrings ? _unknown : text;
      default:
        return _readScalar(depth);
    }
  }

  Map<String, dynamic> _readObject(int depth) {
    final Map<String, dynamic> object = <String, dynamic>{};
    _at++;
    if (_skipToNext() == _closeBrace) {
      _at++;
      return object;
    }
    while (!_truncated) {
      if (_source.codeUnitAt(_at) != _quote) _fail('Expected a quoted key');
      final String key = _readString();
      if (_truncated || _skipToNext() == null) break;
      if (_source.codeUnitAt(_at) != _colon) _fail('Expected ":"');
      _at++;
      if (_skipToNext() == null) break;
      final Object? value = _readValue(depth + 1);
      if (!identical(value, _unknown)) object[key] = value;
      if (_truncated || !_hasMore(_closeBrace)) break;
    }
    return object;
  }

  List<dynamic> _readArray(int depth) {
    final List<dynamic> array = <dynamic>[];
    _at++;
    if (_skipToNext() == _closeBracket) {
      _at++;
      return array;
    }
    while (!_truncated) {
      final Object? value = _readValue(depth + 1);
      if (!identical(value, _unknown)) array.add(value);
      if (_truncated || !_hasMore(_closeBracket)) break;
    }
    return array;
  }

  /// Moves past a comma to the next member, or past [close].
  bool _hasMore(int close) {
    final int? next = _skipToNext();
    if (next == null) return false;
    if (next != _comma && next != close) {
      _fail('Expected "," or "${String.fromCharCode(close)}"');
    }
    _at++;
    return next == _comma && _skipToNext() != null;
  }

  String _readString() {
    final int start = _at++;
    // Where the text can be cut without splitting an escape.
    int safeEnd = _at;
    // No escape and no control character: the text is the source slice, and
    // jsonDecode has nothing to do.
    bool plain = true;
    while (!_atEnd) {
      final int unit = _source.codeUnitAt(_at);
      if (unit == _quote) {
        _at++;
        return plain
            ? _source.substring(start + 1, _at - 1)
            : _decode(_source.substring(start, _at), start) as String;
      }
      if (unit == _backslash || unit < 0x20) plain = false;
      if (unit != _backslash) {
        _at++;
      } else if (_source.startsWith('u', _at + 1)) {
        final int end = min(_at + 6, _source.length);
        if (!_hexPrefix.hasMatch(_source.substring(_at + 2, end))) {
          _fail('Invalid unicode escape');
        }
        _at += 6;
      } else {
        _at += 2;
      }
      if (_at <= _source.length) safeEnd = _at;
    }
    _at = _source.length;
    _truncated = true;
    final String text =
        _decode('${_source.substring(start, safeEnd)}"', start) as String;
    // Half of an emoji is not text yet.
    final bool endsInHalfPair = text.isNotEmpty &&
        (text.codeUnitAt(text.length - 1) & 0xFC00) == 0xD800;
    return endsInHalfPair ? text.substring(0, text.length - 1) : text;
  }

  Object? _readScalar(int depth) {
    final int start = _at;
    final int end = _source.indexOf(_scalarEnd, _at);
    _at = end < 0 ? _source.length : end;
    final String token = _source.substring(start, _at);
    if (token.isEmpty) _fail('Unexpected character');
    if (!_atEnd) return _decode(token, start);

    final bool isLiteralPrefix = const <String>['true', 'false', 'null']
        .any((String literal) => literal.startsWith(token));
    if (!isLiteralPrefix && !_numberPrefix.hasMatch(token)) {
      _fail('Unexpected character', start);
    }
    // A bare `12` or `true` is a whole document, as it is to jsonDecode.
    if (depth == 0) {
      try {
        return jsonDecode(token);
      } on FormatException {
        // Still a prefix, such as `tru` or `-`.
      }
    }
    _truncated = true;
    return _unknown;
  }

  /// Decodes one string or scalar, so its rules are exactly the SDK's.
  Object? _decode(String token, int start) {
    try {
      return jsonDecode(token);
    } on FormatException catch (error) {
      _fail(error.message, start);
    }
  }

  /// The next significant character, or `null` when the text ends first.
  int? _skipToNext() {
    _skipWhitespace();
    if (!_atEnd) return _source.codeUnitAt(_at);
    _truncated = true;
    return null;
  }

  void _skipWhitespace() {
    while (!_atEnd) {
      final int unit = _source.codeUnitAt(_at);
      if (unit != 0x20 && unit != 0x0A && unit != 0x0D && unit != 0x09) return;
      _at++;
    }
  }

  Never _fail(String message, [int? offset]) =>
      throw FormatException(message, null, offset ?? _at);
}
