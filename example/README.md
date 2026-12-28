# safe_json_cast example

```bash
dart run example/safe_json_cast_example.dart
```

Parses a well-formed payload and then a broken one with the same model, so the
output shows what each failure reads like — a bad field, a bad element inside a
list, a value outside a bound, and a leaf reached through a nested path. It ends
with a reply read while its fragments are still arriving.

## The browser version

`web/` is the same `Ticker` model wired to an editable payload, and a simulated
LLM reply read with `partialJson()` as it streams in. It is compiled with
`dart compile js` and published to
[ctrlaltdev.me/safe_json_cast](https://ctrlaltdev.me/safe_json_cast/)
by `.github/workflows/pages.yml` on every push to `main`.

Run it locally with:

```bash
mkdir -p site && cp example/web/index.html site/ && dart compile js example/web/main.dart -o site/main.dart.js -O2 && dart pub global run dhttpd --path site
```
