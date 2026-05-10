# ``JSON``

RFC 8259 JSON parser + serializer — Sendable, Foundation-free, non-Codable.

## Overview

`JSON` parses and serializes [RFC 8259](https://www.rfc-editor.org/rfc/rfc8259.html)
documents without relying on Foundation or `Codable`. The result is a
``JSONValue`` enum — exhaustively switchable at compile time, no runtime
casts to `Any`, no `NSNumber`-like ambiguity.

Numbers split into ``JSONValue/integer(_:)`` (whole numbers fitting in
`Int64`) and ``JSONValue/double(_:)`` (numbers with fractional / exponent
parts). Object members are ordered (``JSONValue/Member``); insertion
order survives the parse → serialize round-trip.

```swift
import JSON

let value = try JSON.parse(#"{"name": "alice", "age": 30, "tags": ["a", "b"]}"#)
// value is .object([.init(key: "name", value: .string("alice")), …])

let text = JSON.serialize(value)
// → {"name":"alice","age":30,"tags":["a","b"]}
```

The parser is strict: trailing commas, unquoted keys, and JavaScript-style
comments are all rejected. UTF-8 escape sequences (`\uXXXX`) and
surrogate pairs are handled per the spec; lone surrogates surface as
``JSONError/invalidSurrogatePair(line:)``.

`Codable` bridging is deliberately excluded. Foundation-free + non-Codable
+ value-type-first is the differentiator from `JSONSerialization`.

## Topics

### Essentials

- ``JSONValue``
- ``JSONError``
