// The streaming half of the demo: a simulated LLM reply, read with
// `partialJson()` while it arrives.
import 'dart:async';
import 'dart:math';

import 'package:safe_json_cast/safe_json_cast.dart';
import 'package:web/web.dart' as web;

const String _reply = '''
{
  "title": "Saffron rice with barberries",
  "servings": 12,
  "vegetarian": true,
  "steps": [
    "Rinse and soak the rice",
    "Parboil it, then steam it for 40 minutes",
    "Stir in the saffron and barberries"
  ]
}''';

const int _fragmentLength = 4;
const Duration _fragmentGap = Duration(milliseconds: 60);

StreamSubscription<PartialJson>? _current;

/// Streams the reply from the start, dropping a run still in progress.
Future<void> replayReply() async {
  await _current?.cancel();
  final StringBuffer received = StringBuffer();
  final Stream<String> tokens = _fragments().map((String fragment) {
    received.write(fragment);
    return fragment;
  });
  _current = tokens.partialJson().listen(
        (PartialJson reply) => _show(reply, received.toString()),
      );
}

Stream<String> _fragments() => Stream<String>.periodic(
      _fragmentGap,
      (int i) => _reply.substring(
        i * _fragmentLength,
        min((i + 1) * _fragmentLength, _reply.length),
      ),
    ).take((_reply.length / _fragmentLength).ceil());

void _show(PartialJson reply, String received) {
  final Map<String, dynamic> json =
      asNullableMap(reply.value, field: 'reply') ?? const <String, dynamic>{};
  _write('raw', received);
  _write('progress', reply.isComplete ? 'Complete.' : 'Arriving…');
  _write('reply-title', json.asNullableString('title'));
  _write('reply-servings', json.asNullableInt('servings'));
  _write('reply-vegetarian', json.asNullableBool('vegetarian'));
  _write('reply-steps', (json['steps'] as List<dynamic>?)?.join(' · '));
}

void _write(String id, Object? value) =>
    web.document.getElementById(id)!.textContent = '${value ?? '—'}';
