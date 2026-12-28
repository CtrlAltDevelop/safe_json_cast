// The browser half of the example: the same `Ticker.fromJson` the console
// example parses with, wired to an editable payload so a reader can break a
// field and watch the message name it.
import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

import 'package:safe_json_cast/safe_json_cast.dart';
import 'package:web/web.dart' as web;

import '../safe_json_cast_example.dart' show Ticker;
import 'streaming.dart';

/// The casts `Ticker.fromJson` applies, as data, so [SafeJsonMap.collectErrors]
/// can report every bad field in one pass rather than the first one only.
final Map<String, JsonCast<Object?>> _tickerFields =
    <String, JsonCast<Object?>>{
  'symbol': asString,
  'lastPrice': asDouble,
  'priceChangePercent': asDouble,
  'tradable': asBool,
  'updateTime': asDateTime,
  'tags': _stringList,
  'note': asNullableString,
};

List<String> _stringList(Object? value, {required String field}) =>
    asList<String>(
      value,
      field: field,
      element: (Object? raw, String elementField) =>
          asString(raw, field: elementField),
    );

web.HTMLElement _byId(String id) =>
    web.document.getElementById(id)! as web.HTMLElement;

void main() {
  final web.HTMLTextAreaElement payload =
      _byId('payload') as web.HTMLTextAreaElement;
  payload.addEventListener('input', ((web.Event _) => _render(payload)).toJS);
  _render(payload);

  _byId('replay').addEventListener(
    'click',
    ((web.Event _) => unawaited(replayReply())).toJS,
  );
  unawaited(replayReply());
}

void _render(web.HTMLTextAreaElement payload) {
  final Map<String, dynamic>? json = _decode(payload.value);
  if (json == null) {
    _write('parsed', 'That is not a JSON object.', ok: false);
    _write('errors', '', ok: true);
    return;
  }

  try {
    _write('parsed', Ticker.fromJson(json).toString(), ok: true);
  } on JsonCastException catch (error) {
    _write('parsed', error.toString(), ok: false);
  }

  final List<JsonCastException> errors = json.collectErrors(_tickerFields);
  _write(
    'errors',
    errors.isEmpty
        ? 'No bad fields.'
        : errors.map((JsonCastException e) => e.message).join('\n'),
    ok: errors.isEmpty,
  );
}

/// Decodes [source], returning `null` when it is not a JSON object — the one
/// failure this page handles itself, since it happens before any cast runs.
Map<String, dynamic>? _decode(String source) {
  try {
    final Object? decoded = jsonDecode(source);
    return decoded is Map<String, dynamic> ? decoded : null;
  } on FormatException {
    return null;
  }
}

void _write(String id, String text, {required bool ok}) {
  final web.HTMLElement target = _byId(id);
  target.textContent = text;
  target.className = ok ? 'out ok' : 'out bad';
}
