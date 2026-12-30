# safe_json_cast

<p align="center">
  <a href="https://ctrlaltdev.me/safe_json_cast/">
    <img src="https://img.shields.io/badge/%E2%96%B6_LIVE_DEMO-Try_it_in_your_browser-0175C2?style=for-the-badge&logo=dart&logoColor=white&labelColor=0F172A" alt="Live demo: try it in your browser" height="44">
  </a>
</p>

The demo runs the [example model](example/safe_json_cast_example.dart)
against a payload you can edit. Break a field and the message follows it. Below
it, a simulated LLM reply fills its fields while the JSON is still arriving.

[![pub package](https://img.shields.io/pub/v/safe_json_cast.svg)](https://pub.dev/packages/safe_json_cast)
[![pub points](https://img.shields.io/pub/points/safe_json_cast)](https://pub.dev/packages/safe_json_cast/score)
[![pub likes](https://img.shields.io/pub/likes/safe_json_cast)](https://pub.dev/packages/safe_json_cast/score)
[![CI](https://github.com/CtrlAltDevelop/safe_json_cast/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/CtrlAltDevelop/safe_json_cast/actions/workflows/ci.yml?query=branch%3Amain)
[![license: BSD-3-Clause](https://img.shields.io/badge/license-BSD--3--Clause-blue.svg)](https://github.com/CtrlAltDevelop/safe_json_cast/blob/main/LICENSE)
[![live demo](https://img.shields.io/badge/demo-live-brightgreen)](https://ctrlaltdev.me/safe_json_cast/)
[![Dart](https://img.shields.io/badge/Dart-%5E3.4-0175C2?logo=dart&logoColor=white)](https://dart.dev)
[![last commit](https://img.shields.io/github/last-commit/CtrlAltDevelop/safe_json_cast/main)](https://github.com/CtrlAltDevelop/safe_json_cast/commits/main)

Typed casts for decoded JSON that **fail loudly and name the field**, so a
malformed payload surfaces at the parse site instead of as a `NaN` in a chart
or a blank row three screens later.

No code generation, no build step, no dependencies. Pure Dart, so it works in
Flutter apps, server code, CLIs and shared domain packages alike.

```dart
factory Ticker.fromJson(Map<String, dynamic> json) => Ticker(
  symbol: json.asString('symbol'),
  lastPrice: json.asDouble('lastPrice'),      // accepts "64,120.55"
  tradable: json.asBool('tradable'),          // accepts 1, "yes", true
  updatedAt: json.asDateTime('updateTime'),   // accepts epoch ms or ISO 8601
  note: json.asNullableString('note'),        // absent or null -> null
);
```

## Why

`json['lastPrice'] as double` throws a `TypeError` that names neither the field
nor the value, and the moment the server sends `"64120.55"` as a string it
throws at all. The usual retreat is `(json['lastPrice'] as num?)?.toDouble() ?? 0`,
which silently substitutes a zero and pushes the bug into the UI, where it
reads as a rendering fault rather than a parse one.

These casts do neither. Each one takes the field's name alongside its value and
throws a `FormatException` that quotes both:

```
FormatException: Field "lastPrice"="n/a" cannot be parsed as double.
```

That message names the contract that broke, which is usually enough to file the
bug against the right side of it.

## Install

```yaml
dependencies:
  safe_json_cast: ">=1.7.0 <2.0.0"
```

Requires Dart 3.4.0 or newer — Flutter 3.22.0 or newer, if you are on
Flutter. There is no `flutter` constraint in `pubspec.yaml`, so the package
still resolves in server and CLI projects with no Flutter SDK installed.

## The casts

Every cast comes in two forms: a strict one that throws on `null`, and an
`asNullable…` one that maps `null` to `null`.

| Cast          | Accepts                                                                          |
| ------------- | -------------------------------------------------------------------------------- |
| `asString`    | any non-null value; anything but a `String` is rendered with `toString()`         |
| `asStrictString` | a `String` and nothing else — no coercion                                     |
| `asNonEmptyString` | as `asString`, rejecting one that is empty once trimmed                     |
| `asCleanUrl`  | as `asString`, with one leading and one trailing `/` removed                      |
| `asDouble`    | any finite `num`; a decimal `String`, with grouping commas and whitespace stripped |
| `asInt`       | any finite `num`, truncated toward zero; a numeric `String`, likewise             |
| `asBool`      | a `bool`; a `num`, true when non-zero; `true/t/1/yes/y` and `false/f/0/no/n`      |
| `asDateTime`  | a `DateTime`; an ISO 8601 `String`; a `num` epoch, in seconds or milliseconds     |
| `asNum`       | any `num`, subtype intact; a numeric `String`                                     |
| `asBigInt`    | an integral `num`; an integer `String` — a fraction is rejected, not truncated    |
| `asUri`       | a `Uri`; a parseable `String`                                                     |
| `asEnum<T>`   | a `String` matching an enum name case-insensitively, or a `wireNames` key         |
| `asDuration`  | a `Duration`; a `num` or numeric `String`, read in a unit you state               |
| `asMap`       | a `Map` whose keys are all `String`s                                              |
| `asMapOf<T>`  | as `asMap`, with each value converted by a callback                               |
| `asList<T>`   | a `List`, with each element converted by a callback                               |
| `asSet<T>`    | as `asList`, collapsing repeats — or rejecting them                               |

The string forms are the point of the exercise. Exchange and payment APIs send
prices as strings to preserve precision, booleans as `0`/`1`, and timestamps as
epoch integers — often all three in one payload, and not always consistently
between endpoints.

## Two ways to call

The bare functions take the value and its field name:

```dart
asDouble(json['lastPrice'], field: 'lastPrice');
```

The `SafeJsonMap` extension reads off the map and uses the key as the field
name, which removes the second mention:

```dart
json.asDouble('lastPrice');
```

Prefer the extension for whole-object parsing. Reach for the bare functions
when the value did not come from a map — an element inside a list, or a field
whose reported name should differ from its key.

## Lists

`asList` converts each element with a callback that receives an **indexed**
field name, so a failure inside a list says which entry broke:

```dart
json.asList(
  'changeLogs',
  element: (raw, field) => ChangeLog.fromJson(asMap(raw, field: field)),
);
```

Build the child's field name from the one you are given to carry the whole path
into the message:

```dart
json.asList(
  'levels',
  element: (raw, field) =>
      asDouble(asMap(raw, field: field)['price'], field: '$field.price'),
);
// FormatException: Field "levels[1].price"="oops" cannot be parsed as double.
```

`asStringList`, `asIntList`, `asDoubleList` and `asMapList` are shorthands for
the common cases, each with an `asNullable…` twin for a list that may be
absent. Lists come back fixed-length; pass `growable: true` when you need to
add to one.

## Enums and dictionaries

`asEnum` matches an enum entry by name, case-insensitively. When the wire
spelling differs from Dart's, map it:

```dart
json.asEnum(
  'status',
  values: OrderStatus.values,
  wireNames: const {'PARTIALLY_FILLED': OrderStatus.partiallyFilled},
);
// FormatException: Field "status"="CANCELED" is not one of [PARTIALLY_FILLED, newOrder, filled, partiallyFilled].
```

`asMapOf` is for the objects an API uses as a dictionary, where the keys are
data and cannot be spelled out in a model. It names the failing entry by key:

```dart
json.asMapOf<double>(
  'balances',
  entry: (raw, field) => asDouble(raw, field: field),
);
// FormatException: Field "balances.BTC"="n/a" cannot be parsed as double.
```

## Handling the failure

Every cast throws a `JsonCastException`, which **is** a `FormatException` — so
catching the latter works as it always did. Catch the former when you want the
parts rather than the sentence:

```dart
try {
  return Ticker.fromJson(json);
} on JsonCastException catch (e) {
  logger.warn('bad ticker', {'field': e.field, 'expected': e.expectedType});
  rethrow;
}
```

When a field genuinely is allowed a default, `tryCast` keeps that decision at
the call site instead of burying it in the cast:

```dart
final fee = tryCast(() => json.asDouble('fee')) ?? 0;
```

## Bounds

`asDouble`, `asInt` and `asNum` take inclusive `min` and `max`, for the values
that convert cleanly but cannot be right:

```dart
json.asDouble('sharePct', min: 0, max: 100);
// FormatException: Field "sharePct"="150" is outside the range 0..100.
```

## Nested fields

`castAt` reaches a leaf through nested objects and arrays, and keeps the whole
path in the failure rather than the leaf's own name:

```dart
json.castAt('data.orders[0].price', asDouble);
// FormatException: Field "data.orders[0].price"="n/a" cannot be parsed as double.
```

Any cast fits, including the `asNullable…` ones — `JsonCast<T>` is that shape,
named, for when one has to be stored or passed on. An absent step along the way
resolves to `null`, so the cast decides whether that is an error; a step that
is *present but unwalkable* — indexing into a string — throws, naming the part
of the path that did work. `valueAt` returns the raw value and `hasPath` is the
path-shaped `hasKey`.

Prefer unpacking object by object when you are reading many fields out of the
same node; `castAt` is for the one leaf buried in an envelope.

## Defaults and lenient mode

`castOr` supplies a default only when the field is absent or `null`; a present
but malformed value still throws. `castLenient` falls back on any failure and
can report it:

```dart
json.castOr('fee', asDouble, 0);
json.castLenient('fee', asDouble, 0, onError: log.warn);
asLenientList(json['ids'], field: 'ids', element: (r, f) => asInt(r, field: f));
```

Also new in 1.5: `asIsoDuration` (`PT1H30M`), `asEnumByIndex`,
`asNestedList` (`grid[1][2]` in errors) and `asStringMap`.

## Non-finite and out-of-range values

`NaN`, `Infinity` and their string spellings (`'NaN'`, `'1e999'`) parse cleanly
and then slip past every `min` and `max`, so `asDouble`, `asInt` and `asNum`
reject them outright. `asDateTime` and `asDuration` do the same for a number
their result type cannot hold, and every one of these fails as a
`JsonCastException` — never a stray `RangeError` — so `tryCast` and
`on FormatException` catch it. `asInt` reads a string of plain digits as an
integer directly, so a 17-digit id keeps every digit.

## Absent keys

A missing key reads as `null`, so it behaves exactly like an explicit `null` —
the strict casts throw, the nullable ones return `null`. When a
present-but-null field has to be told apart from an absent one, ask first:

```dart
if (json.hasKey('memo')) { /* the server sent the field, possibly as null */ }
```

That cuts the other way too: a field the server *renames* reads as `null`
rather than as an error, so a payload that quietly changed shape looks merely
incomplete. `rejectUnknownKeys` makes the rename loud, naming every key it did
not expect:

```dart
json.rejectUnknownKeys({'symbol', 'lastPrice', 'updateTime'});
// FormatException: Unexpected field "last_price", expected one of symbol,
// lastPrice, updateTime.
```

## Reporting every bad field at once

The casts throw on the first failure, which is what you want inside a
`fromJson`. At a boundary where the point is to *report* a bad payload, that
means one round trip per broken field. `collectErrors` applies a set of casts
and hands back every failure instead:

```dart
final errors = json.collectErrors({
  'symbol': asString,
  'lastPrice': asDouble,
  'data.orders[0].qty': asInt,
});
if (errors.isNotEmpty) {
  log.warn(errors.map((e) => '${e.field}: ${e.message}').join('\n'));
}
```

Each key is read the way `castAt` reads one, so a plain name and a nested path
both work. The converted values are discarded — this validates a payload, it
does not build one.

## More casts (1.6)

```dart
asLocalizedNum('1.234,56', field: 'p', groupSeparator: '.', decimalSeparator: ',');
asBase64Bytes('aGVsbG8=', field: 'blob');          // Uint8List
asEpochDateTime('1700000000', field: 'at');        // seconds or millis, UTC

asValidated('USD',
    field: 'ccy',
    cast: asString,
    validators: [required(), matchesPattern(RegExp(r'^[A-Z]{3}$'))]);
asValidated(5, field: 'qty', cast: asInt, validators: [inRange(1, 10)]);

final report = collectListErrors(json['trades'], field: 'trades', element: asInt);
report.errors.map((e) => e.field); // trades[1], trades[3]
```

`asEpochDateTime` rejects ISO text, unlike `asDateTime`. `collectListErrors`
is the list counterpart of `collectErrors`: it keeps going after a bad element.

Also new in 1.6:

```dart
json.asUnion('payment', variants: {'card': parseCard, 'cash': parseCash});
json.castEach('data.orders[*].price', asDouble);   // List<double>
json.castFirstOf(['userId', 'user_id'], asString); // renamed keys
json.asOneOf('size', asInt, {10, 25, 50});
json.asDateOnly('birthday');                       // 'YYYY-MM-DD', UTC
json.asMinorUnits('price');                        // '19.99' -> 1999
json.asJsonObject('meta');                         // map, JSON text or bytes
json.asUuid('id');                                 // lowercased
asValidated('AB', field: 'code', cast: asString,
    validators: [lengthBetween(2, 3)]);

// Once, at startup: these values never appear in a JsonCastException.
JsonCastException.redactKeys = const {'password', 'token'};
```

`asMinorUnits` never rounds: extra non-zero decimal places are an error, and so
is a comma that is not three-digit grouping (`'1,5'`).

Input that cannot mean what it says is rejected: a date such as `2026-02-30`,
a number too big for an `int`, an overflowing ISO 8601 duration and a path with
an unclosed bracket all throw `JsonCastException`.

## Models, arrays and formats (1.8)

`asObject` and `asObjectList` build nested models and keep the whole path in
the failure, which `fromJson(asMap(...))` loses:

```dart
final user = json.asObject('user', fromJson: User.fromJson);
final orders = json.asObjectList('orders', fromJson: Order.fromJson);
// FormatException: Field "orders[2].price"="x" cannot be parsed as double.
```

Shapes that are not plain objects and lists:

```dart
final (price, qty) = json.asTuple2('bid', first: asDouble, second: asDouble);
json.asTuple3('rgb', first: asInt, second: asInt, third: asInt);
json.asKeyedMap('qtyById', key: asInt,
    entry: (raw, field) => asDouble(raw, field: field)); // Map<int, double>
json.asLenientMapOf('rates',
    entry: (raw, field) => asDouble(raw, field: field),
    onSkip: log.warn);
json.asDelimitedList('symbols',                           // 'btc, eth'
    element: (raw, field) => asString(raw, field: field));
json.asJsonArray('tags');                                 // list, or '["a"]'
```

Formats:

| Cast | Accepts | Returns |
| --- | --- | --- |
| `asDecimalString` | `'+1,234.500'` | `'1234.500'`, never through a `double` |
| `asHexColor` | `#RGB`, `#RGBA`, `#RRGGBB`, `#RRGGBBAA` | `0xAARRGGBB` |
| `asHexBytes` | `'0aff'`, `'0x0AFF'` | `Uint8List` |
| `asWebUrl` | absolute `http` / `https` with a host | `Uri` |
| `asTimeOfDay` | `'09:30'`, `'23:59:59.5'` | `Duration` since midnight |

`blankAsNull` wraps any cast for APIs that send `""` to mean nothing:

```dart
json.castAt('price', blankAsNull(asDouble, also: {'N/A', '-'})); // double?
```

A caught failure can be re-pathed or reported as data:

```dart
on JsonCastException catch (e) {
  e.under('response').field; // response.orders[2].price
  e.jsonPointer;             // /orders/2/price
  e.toReport();              // {field, pointer, expected, message}
}
```

## Streaming JSON from an LLM

A model's structured output arrives a few characters at a time, and
`jsonDecode` throws on all of it but the last. `partialJson()` turns a stream
of text fragments into everything received so far, ready for the same casts:

```dart
await for (final reply in tokens.partialJson()) {
  final json = asNullableMap(reply.value, field: 'reply') ?? const {};
  showTitle(json.asNullableString('title') ?? '');
}
```

`parsePartialJson(text)` does the same for one string:

```dart
parsePartialJson('{"title": "Hel').value;              // {title: Hel}
parsePartialJson('{"done": true, "count": 12').value;  // {done: true}
```

- **Only what is certain is kept.** `12` may yet become `123`, so a number,
  `true`, `false` or `null` the text ends in is left out until it is finished.
- **Strings grow**, which is what a UI wants. Pass `keepPartialStrings: false`
  to wait for the closing quote, for enums and ids that mean nothing in part.
- **Use the `asNullable…` casts until `isComplete` is true**, then the strict
  ones: a field that has not arrived is an absent field. A stream that ends
  with `isComplete` false was cut off.
- **Malformed is not the same as unfinished.** `{"a": nope` throws a
  `FormatException` with the offset. A Markdown code fence around the JSON is
  skipped; prose before it is not.

Every fragment re-parses the text so far. That is unnoticeable for ordinary
replies and starts to matter in the hundreds of kilobytes.

## Timestamps with no time zone

`DateTime.parse` reads `'2026-08-23T09:15:00'` — no `Z`, no offset — in the
**machine's** zone, so the same payload becomes a different instant on a laptop
in Tehran and a server in UTC, with nothing thrown to say so. A bare
`'2026-08-23'` is the same problem.

`missingZone` says what that text is allowed to mean. Only the zone-less case
is affected; a timestamp carrying `Z` or an offset is read as it always was.

```dart
json.asDateTime('updateTime', missingZone: MissingZone.utc);
// the API means UTC and just omits the Z

json.asDateTime('updateTime', missingZone: MissingZone.reject);
// FormatException: Field "updateTime"="2026-08-23T09:15:00" names no time
// zone, so the instant it means depends on where this code runs.
```

The default is `MissingZone.local`, which is what Dart already does — the
ambiguity is the API's, and silently changing which instant an existing caller
gets would be a worse failure than the one it fixes.

## Two heuristics worth knowing

**`asDateTime` guesses the epoch unit.** A `num` of 1e12 or more is read as
milliseconds, anything smaller as seconds. That misreads second-precision
timestamps after the year 33658 and millisecond-precision ones before
2001-09-09. When the unit is known, say so and the guess is skipped:

```dart
json.asDateTime('updateTime', unit: EpochUnit.seconds);
```

**`asString` never rejects a non-null value.** A number arriving where a string
was promised becomes `'12'` rather than an error, which is usually what you
want for ids but does mean `asString` will not catch a type drift on its own.
Reach for `asStrictString` where that drift is worth hearing about, or
`asNonEmptyString` where `""` is.

## License

BSD-3-Clause — see [LICENSE](LICENSE).
