# swift-json

RFC 8259 JSON parser + serializer — Sendable, Foundation-free, non-Codable.

Part of the [bare-swift](https://github.com/bare-swift) ecosystem.

## Install

Add to your `Package.swift`:

```swift
.package(url: "https://github.com/bare-swift/swift-json.git", from: "0.2.0")
```

Then depend on the `JSON` product:

```swift
.product(name: "JSON", package: "swift-json")
```

## Usage

```swift
import JSON

let value = try JSON.parse(#"""
{
  "id": 42,
  "name": "alice",
  "tags": ["admin", "user"],
  "score": 95.5,
  "active": true,
  "meta": null
}
"""#)

if case .object(let members) = value,
   let name = members.first(where: { $0.key == "name" })?.value,
   case .string(let s) = name {
    print("Name: \(s)")
}

let compact = JSON.serialize(value)
// → {"id":42,"name":"alice","tags":["admin","user"],"score":95.5,"active":true,"meta":null}
```

## Scope

`swift-json` ships v0.1 with:

- `JSONValue` — Sendable, Equatable enum covering all 7 RFC 8259 value types: `null`, `bool`, `integer`, `double`, `string`, `array`, `object`.
- `JSONValue.Member` — ordered key/value pair preserving insertion order across parse → serialize.
- `JSON.parse(_:) throws(JSONError) -> JSONValue` — strict RFC 8259 parser:
  - Numbers split into `Int64` (whole, in-range) and `Double` (fractional / exponent / over-range).
  - Strict number grammar: leading-zero rejected, `.5` rejected, `1.` rejected, `1e` rejected.
  - Full `\uXXXX` escape support including surrogate-pair detection.
  - Strings reject unescaped control characters per the spec.
  - Trailing commas, unquoted keys, and comments rejected (no JSON5 leniency).
  - Nesting limited to 128 levels of arrays and objects by default (`JSON.parse(_:maxDepth:)` to change it), so hostile input throws instead of overflowing the stack.
- `JSON.serialize(_:) -> String` — compact RFC 8259 output:
  - Insertion order preserved (deliberately non-canonical).
  - Standard escapes for `"`, `\`, `\b`, `\f`, `\n`, `\r`, `\t`; other control chars as `\u00XX`.
  - `NaN` / `Infinity` emit as `null` (RFC 8259 disallows them; pragmatic fallback).
- `JSONError` typed-throws enum with line/column metadata.
- `JSON.parse(_:maxDepth:)` and `JSON.defaultMaxDepth`.

Out of scope for v0.1:

- `Codable` bridging — deliberately excluded; the entire bare-swift format tier opts out.
- Streaming / partial parse. v0.1 takes a single full input.
- JSON5 / relaxed JSON. Strict RFC 8259 only.
- Pretty-printing. Round-trip is compact form; v0.2 may add indented output.
- Bignum / decimal precision beyond `Int64` / `Double`. Over-range integers fall back to `Double` with IEEE 754 precision.
- Date semantics. JSON has no date type; pair with [swift-time](https://github.com/bare-swift/swift-time) at the application layer.

## Documentation

Full DocC documentation: <https://bare-swift.github.io/swift-json/>

## Source

No upstream Rust crate; this is a native bare-swift package implementing RFC 8259 directly.

## License

Apache 2.0 with LLVM exception. See [LICENSE](./LICENSE) and [NOTICE](./NOTICE).
