# json

JSON for support Mond, backed by Erlang/OTP's built-in JSON implementation.
Requires **OTP 29 or newer** and Mond/Bahn **0.0.21 or newer**. Depends on
`mond-std` tag `0.0.12`.

Import with `(use json)`. For a local checkout, add this dependency to the
consumer's `bahn.toml`:

```toml
[dependencies]
json = { path = "../json" }
std = { git = "https://github.com/benjaminjellis/mond-std.git", tag = "0.0.12" }
```

## Values and readers

`Json` has public variants `Null`, `Boolean Bool`, `Integer Int`, `Float Float`,
`String String`, `Array (List Json)`, and `Object (Map String Json)`.

Build values using `null`, `bool`, `int`, `float`, `string`, `array`, and `object`.
`null` takes no arguments. `object` takes a list of pairs built with `field`:

```mond
(use json)

(pub let example {}
  (json/stringify
    (json/object
      [(json/field "name" (json/string "Ben"))
       (json/field "active" (json/bool True))])))
```

`from_bytes` accepts a `BitArray`; `from_string` (also named `parse`) accepts
a `String`. `to_bytes` produces UTF-8 `BitArray` bytes; `to_string` is an alias
for `stringify`. The byte decoder validates UTF-8.

`parse` returns `Result Json DecodeError`. `stringify` returns a compact `String`
for valid typed JSON values. Strings and keys must contain valid UTF-8.

| Reader | Successful value |
| --- | --- |
| `get_field name value` | `Json` |
| `as_string value` / `string_field name value` | `String` |
| `as_int value` / `int_field name value` | `Int` |
| `as_float value` / `float_field name value` | `Float` |
| `as_bool value` / `bool_field name value` | `Bool` |
| `as_array value` / `array_field name value` | `List Json` |
| `as_object value` / `object_field name value` | `Map String Json` |

Every reader returns `Result ... DecodeError`. Readers never coerce values;
`1`, `1.0`, and a JSON string containing `1` are distinct. Field readers ignore
unrelated fields.

## Errors and nested codecs

`DecodeError` contains `:path (List PathSegment)` and `:reason DecodeReason`.
Paths are ordered outermost to innermost, using `Field String` and `Index Int`.
Reasons are `InvalidJson String`, `MissingField`, or
`TypeMismatch expected actual`. Kind names are `null`, `boolean`, `integer`,
`float`, `string`, `array`, and `object`. Parser diagnostic text is supplied by
OTP and is not a stable message format.

A missing field or invalid field value points to the requested field. Calling
a field reader on a non-object points to the object itself. Explicit null is
present and is never treated as missing. `at_field` prefixes a field to an error
path and preserves successful results:

```mond
(use std/result [Result])
(use json)

(pub let city_from_json {value}
  (let? [address (json/get_field "address" value)
         city (json/at_field "address" (json/string_field "city" address))]
    (Ok city)))
```

Use `at_field` around the nested decode after lookup. The lookup already adds
its own field segment for a missing key. All errors share one type, so `let?`
propagates the first error without conversion.

## Consumer example and checks

[examples/user_req](examples/user_req/src/lib.mond) is a separate package with a
path dependency on this library. It imports `(use json)` and implements:

```text
user_req_to_json   : UserReq -> String
user_req_from_json : String -> Result UserReq DecodeError
```

Run in both the repository root and `examples/user_req`:

```sh
bahn format --check
bahn build
bahn test
```

CI runs both packages' checks on OTP 29.1.2 for pull requests targeting `main`.
Tests use a test-only byte constructor
for exact wire fixtures, including invalid UTF-8 and control characters, because
Mond 0.0.21 preserves string-literal backslash escapes literally.
