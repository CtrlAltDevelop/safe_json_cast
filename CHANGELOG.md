## 1.8.0 - 2026-12-30

- **New: `asObject` / `asObjectList`**, building models from nested objects
  with the whole path in errors (`orders[2].price`).
- **New: `JsonCastException.under`, `jsonPointer` and `toReport`** (an
  extension), to re-path a failure and render it for logs or API responses.
- **New: `asTuple2` / `asTuple3`** for fixed-size arrays such as
  `[price, quantity]`.
- **New: `asKeyedMap`**, converting a dictionary's keys as well as its values.
- **New: `asLenientMapOf`**, dropping and reporting bad dictionary entries.
- **New: `asDelimitedList`** for lists sent as `'a,b,c'`.
- **New: `asJsonArray`**, an array that may still be encoded as text or bytes.
- **New: `asHexBytes`, `asHexColor`, `asDecimalString`, `asWebUrl` and
  `asTimeOfDay`.**
- **New: `blankAsNull`**, wrapping any cast so `""` (and chosen sentinels)
  read as `null`.
- The new casts have `Map` methods, and `asNullable…` twins except for
  `asLenientMapOf` and `blankAsNull`.
- Perf: `parsePartialJson` no longer re-decodes strings that have no escapes,
  about 1.8x faster on a 113 kB string-heavy document (AOT).
- **Fix:** `asLocalizedNum(..., decimalSeparator: ',')` read `'1,5'` as 15,
  because the default group separator stripped the comma. It is now 1.5. Grouped text such as `'1.234,5'` now
  throws unless `groupSeparator: '.'` is passed.
- **Fix:** `groupSeparator: ' '` also accepts no-break spaces.
- **Fix:** `castEach` named `orders[*]` rather than `orders[1]` when an entry
  had the wrong shape.
- **Fix:** `asLocalizedNum` and `asEpochDateTime` errors carry the value as it
  arrived, not the normalized one.
- **Fix (web):** `asInt` returned `1e300` instead of throwing.
- **Fix (web):** `asMinorUnits` accepted 2^53 + 1 minor units as 2^53.

## 1.7.0

- **New: `parsePartialJson`**, reading JSON that stops anywhere, such as a
  language model's reply while it is still being generated. Unfinished numbers
  and literals are left out, and malformed text still throws.
- **New: `Stream<String>.partialJson()`**, emitting everything received so far
  for each fragment.
- The example and the web demo show both.
- Search engines: canonical URL, clearer title, description and introduction on the published web page.

## 1.6.0

- Lowered the minimum Dart SDK from 3.12 to 3.4.
- **New: `asUnion`** (and nullable twin), picking a variant by a discriminator
  key.
- **New: `castEach`** for wildcard paths such as `data.orders[*].price`.
- **New: `castFirstOf`**, reading the first of several keys that has a value.
- **New: `asOneOf`, `asDateOnly`, `asMinorUnits`, `asJsonObject` and `asUuid`**,
  each with a nullable twin. `asMinorUnits` accepts commas only as three-digit
  grouping, so a decimal comma (`'1,5'`) is rejected.
- **New: `lengthBetween`** validator.
- **New: `JsonCastException.redactKeys`** keeps secret values out of errors.
  Empty by default.
- Perf: `asEnum` no longer lowercases names whose length cannot match.
- **Fix (behaviour change):** `asDateTime` rejects dates and times that do not
  exist instead of rolling them over (`2026-02-30` used to read as March 2).
- **Fix (behaviour change):** `asInt` rejects numbers outside the 64-bit range
  instead of clamping them.
- **Fix (behaviour change):** `asIsoDuration` rejects anything past 2^53
  microseconds instead of wrapping.
- **Fix (behaviour change):** an unclosed bracket, or text after one, in a path
  throws instead of being ignored.
- **Fix:** `MissingZone.utc` no longer shifts a time that falls in the local
  DST gap.
- **Fix:** `asEnumByIndex` throws `JsonCastException`, not `UnsupportedError`,
  for `NaN` and the infinities.

## 1.5.0

- **New: `castOr`.** Returns a fallback when the value at a path is absent or
  `null`, and still throws when it is present but malformed.
- **New: `castLenient`.** Returns a fallback on any failure, with an optional
  `onError` to observe what was swallowed.
- **New: `asIsoDuration`** (and `asNullableIsoDuration`) for ISO 8601 durations
  such as `PT1H30M`.
- **New: `asEnumByIndex`** (and nullable twin) for enums sent as ordinals.
- **New: `asNestedList`**, a list of lists with full-path errors (`grid[1][2]`).
- **New: `asLenientList`**, which drops elements that fail to cast and reports
  each through `onSkip`.
- **New: `asStringMap`** for `Map<String, String>` objects.
- Perf: `asSet` converts in a single pass without an intermediate list.
- **New: `asLocalizedNum`** (and nullable twin) with explicit group and decimal
  separators, for `'1.234.567,89'`, `"1'234.5"` or `'1 234'`. `asDouble`
  already strips commas; this covers every other convention.
- **New: `asBase64Bytes`** (and nullable twin) returning `Uint8List`. Accepts
  standard and URL-safe alphabets, optional padding and whitespace.
- **New: `asEpochDateTime`** (and nullable twin). Strict epoch seconds or
  milliseconds from a number or numeric string; never parses ISO text.
- **New: composable validators** `required`, `inRange`, `matchesPattern`,
  `allValid`, and `asValidated` to cast then validate, naming the field.
- **New: `collectListErrors`**, which casts every list element and returns a
  `ListCastReport` of all values and all failures with `field[index]` paths.
- Lowers the Dart SDK floor to 3.12.

## 1.4.1

- Licensed under BSD-3-Clause. Requires a newer Dart SDK; dependencies upgraded. No change to the public API.

## 1.4.0

- **Relicensed from MIT to AGPL-3.0-only.** Code that depends on 1.3.0 or
  earlier under MIT is unaffected; upgrading to 1.4.0 means taking the AGPL
  terms.
- **New: `collectErrors`.** Applies a map of field (or path) to cast and
  returns every `JsonCastException` instead of stopping at the first, so a bad
  payload is reported in one pass rather than one round trip per broken field.
- **New: `rejectUnknownKeys`.** Throws when a decoded object carries a key
  outside an allowed set, naming all of them. A field the server renames
  otherwise reads as `null` and the payload looks merely incomplete.
- **New: `MissingZone`, for an ISO 8601 timestamp that names no zone.**
  `DateTime.parse` reads `'2026-08-23T09:15:00'` in the machine's zone, so the
  same payload means a different instant on a laptop in Tehran and a server in
  UTC. `asDateTime` and `asNullableDateTime` now take `missingZone`:
  `MissingZone.utc` reads the wall clock as UTC, `MissingZone.reject` refuses
  it naming the field, and the default `MissingZone.local` keeps the previous
  behaviour, so nothing changes under an existing caller. A timestamp that
  does carry `Z` or an offset is untouched.
- **New: the `asNullable…` twins of the collection shorthands** —
  `asNullableStringList`, `asNullableIntList`, `asNullableDoubleList`,
  `asNullableMapList` and `asNullableStringSet`.
- **New: the `JsonCast<T>` typedef** for the shape every cast here has, so one
  can be passed to `castAt` or `collectErrors` without respelling it.
- **New: a browser example.** `example/web` compiles the example's `Ticker`
  model to JavaScript against an editable payload, published to
  [ctrlaltdevelop.github.io/safe_json_cast](https://ctrlaltdevelop.github.io/safe_json_cast/)
  by a new Pages workflow. `web` is a dev dependency only; the package itself
  still has none.
- Path walking is six to nine times faster. `castAt`, `valueAt` and `hasPath`
  parse each distinct path string once and reuse the segments rather than
  splitting and regex-matching on every call, and no longer build the
  walked-so-far path string at every step — only a failure pays for that. The
  segment cache is capped at 512 paths and cleared wholesale past that, which
  costs nothing for the string literals real call sites use.
- Faster numeric strings. The comma-stripping pass is skipped when there is no
  comma to strip, taking about 25% off `asDouble`, `asInt`, `asNum` and
  `asBigInt` reading a plain numeric string.

## 1.3.0

- **New: `asMatchingString`/`asNullableMatchingString`.** Casts a value to a
  `String` and rejects it unless it matches a given `RegExp` — for fields
  whose format is part of the contract, such as a symbol or currency code.
- Added `.github/workflows/publish.yml`, publishing to pub.dev from a GitHub
  release tag (`vX.Y.Z`) via OIDC, mirroring the other packages' release flow.

## 1.2.0

Bug fixes that tighten what the numeric casts accept, plus the move to the
shared CI and a Dart 3 floor. No signature changed.

- **Non-finite numbers are rejected.** `asDouble` and `asNum` no longer return
  `NaN` or an infinity — from a number, from `'NaN'` / `'Infinity'`, or from
  `'1e999'` overflowing — and `NaN` can no longer slip past `min` / `max`,
  where every comparison is false. This is the failure the package exists to
  stop; a payload that relied on receiving one now throws.
- **No more stray `UnsupportedError` or `RangeError`.** `asInt`, `asDateTime`
  and `asDuration` used to throw those for `NaN`, infinities and out-of-range
  numbers, which `tryCast` and `on FormatException` did not catch. They now
  throw `JsonCastException` naming the field.
- `asDateTime` rejects an epoch outside the ±100,000,000 days `DateTime` can
  hold. A second-precision value near 9.2e15 used to wrap around in the
  multiplication and could land on a plausible date; it now throws.
- `asDuration` rejects a magnitude past 2^53 microseconds (about 285 years)
  instead of clamping it silently, so a value reads the same on the web.
- `asInt` reads a string of plain digits as an integer rather than through a
  `double`, so `'9007199254740993'` keeps its last digit.
- `asBool` rejects `NaN` instead of reading it as `true`.
- **The SDK floor moves to Dart 3.12.0**, from Dart 2.15.0 — the floor every
  package here is gated on. The source now uses switch patterns and switch
  expressions in `asBool`, `asDateTime` and `asDuration`.
- CI moved to the shared reusable workflow in CtrlAltDevelop/ci-workflows:
  formatting, `analyze --fatal-infos`, the tests, the example, a changelog
  entry per version, and a pana score with no points lost.
- Dependency bounds are explicit ranges rather than carets, so a consumer
  already on an older version in the same major is not forced to move.
- The README carries the pub, pub points, CI and licence badges the other
  packages here carry.
- 35 new tests, 155 in all.

## 1.1.1

- The SDK floor drops to Dart 2.15 — Flutter 2.8 — from 3.12, widening who can
  depend on this without changing anything about what it does. That is as low
  as the code allows: 2.15 is where `Enum` and `Enum.name` arrived, and
  `asEnum` is built on them.
- The three constructs that had been holding the floor at Dart 3 were rewritten
  in terms that predate it — a record in the path walker, a switch expression
  in `asDuration`, an unnamed `library` directive. None was load-bearing, and
  no behaviour changed with them: the same 120 tests pass.

## 1.1.0

Additive throughout — every 1.0.0 call site compiles unchanged, and the
exception messages are byte-for-byte what they were.

- `JsonCastException`, thrown by every cast. It extends `FormatException`, so
  existing `on FormatException` handlers and message assertions keep working,
  and it exposes the same information as data — `field`, `value` and
  `expectedType` — for code that reports a bad payload rather than printing it.
- **Paths.** `castAt` reads a nested leaf in one step and reports the whole
  path as the field name: `json.castAt('data.orders[0].price', asDouble)` fails
  as `Field "data.orders[0].price"="n/a"`. `valueAt` returns the raw value,
  `hasPath` answers for a path what `hasKey` answers for a key, and both are
  available as the bare `valueAtPath` / `pathExists` for a non-map root. An
  absent step resolves to `null`; a step that is present but not walkable —
  indexing into a string — throws, naming the part of the path that worked.
- **Bounds.** `asDouble`, `asInt` and `asNum` take `min` and `max`, so a
  negative quantity or a percentage above 100 fails at the parse site rather
  than wherever it is first used. Inclusive, checked after conversion.
- `asNum`, for a field that is honestly either an `int` or a `double` and
  should not be rounded through one of them.
- `asBigInt`, for ids and balances that overflow a Dart `int` on the web. A
  fractional value is rejected rather than truncated.
- `asUri`, so a malformed URL fails at the parse site instead of at the request
  that would have used it.
- `asStrictString`, the counterpart to `asString` for fields where a number
  arriving in place of a string is a bug rather than something to coerce, and
  `asNonEmptyString`, because an API that sends `""` for an id is claiming to
  have sent one.
- `asDuration` with `DurationUnit` — seconds by default, since that is what
  `expiresIn` and `ttl` usually mean. No unit guessing: a duration carries no
  magnitude that would give its unit away, so the caller states it.
- `asEnum`, matching an enum by name case-insensitively, with a `wireNames` map
  for the spellings that differ — `PARTIALLY_FILLED` to `partiallyFilled`. The
  failure lists the accepted names.
- `asMapOf<T>`, for the objects an API uses as a dictionary — a balance per
  asset, a label per locale. Names the failing entry by key: `"balances.BTC"`.
- `asSet<T>` and the `asStringSet` shorthand, for the arrays an API uses as a
  set. Order preserved; a repeat collapses by default, or throws under
  `allowDuplicates: false`, naming the entry that repeated.
- `asIntList` and `asDoubleList`, alongside the existing list shorthands.
- `EpochUnit` on `asDateTime`, to read a numeric timestamp in a known unit —
  including microseconds — rather than the magnitude guess, which stays the
  default.
- `growable` on `asList`, for the callers that were copying the result.
- `tryCast`, which turns a failed cast into `null` so a deliberate default
  stays visible at the call site: `tryCast(() => json.asDouble('fee')) ?? 0`.
- 120 tests, up from 58.

## 1.0.0

Initial release, extracted from an internal application module where these
casts back roughly seventy request and response models.

- Strict and nullable casts for the JSON primitives — `asString`, `asCleanUrl`,
  `asDouble`, `asInt`, `asBool` and `asDateTime` — each taking the field's name
  and throwing a `FormatException` that quotes both the name and the offending
  value.
- Lenient input by design: numeric strings with grouping commas, `0`/`1` and
  `yes`/`no` booleans, and epoch timestamps in seconds or milliseconds, since
  these are what financial APIs actually send.
- `asMap` and `asList<T>` for nested structures, replacing unchecked
  `as Map<String, dynamic>` and `as List<dynamic>` casts. `asList` names the
  failing entry by index — `"trades[3]"` — and its element callback receives
  that indexed name, so a whole path can be built up.
- `asStringList` and `asMapList` shorthands.
- A `SafeJsonMap` extension on `Map<String, dynamic>` mirroring every cast, so
  a field is named once (`json.asDouble('lastPrice')`) rather than twice.
- `hasKey`, to tell an absent field from one present and null — the casts treat
  the two alike.
- Dartdoc across the public API, a runnable `example/`, and 58 tests.
