# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/).

## [0.2.0] - 2026-12-20

### Security
- `JSON.parse` limits nesting to `JSON.defaultMaxDepth` (128) levels of arrays and objects, the same default as `serde_json`. Before, the parser recursed once per level with no limit, so input such as 200,000 `[` crashed the process with a stack overflow. Deeper input now throws `JSONError.nestingTooDeep(line:)`.

### Added
- `JSON.parse(_:maxDepth:)` for a different limit, and `JSON.defaultMaxDepth`.
- `JSONError.nestingTooDeep(line:)`. **Source-breaking** for an exhaustive `switch` over `JSONError`: add the case or a `default:`. No package in the bare-swift index switches over `JSONError`.

### Changed
- Minimum toolchain raised to Swift 6.4 (`swift-tools-version: 6.4`), per [RFC-0044](https://github.com/bare-swift/bare-swift/blob/main/rfcs/0044-swift-6.4-toolchain-floor.md). CI now builds and tests on Swift 6.4 on macOS and Linux. No source or API changes.

## [0.1.0] - 2026-05-10

### Added
- `JSONValue` — Sendable, Equatable enum covering all 7 RFC 8259 value types: `null`, `bool`, `integer`, `double`, `string`, `array`, `object`.
- `JSONValue.Member` — ordered `(key, value)` pair preserving insertion order across the parse → serialize round-trip.
- `JSON.parse(_:) throws(JSONError) -> JSONValue` — strict RFC 8259 parser. Numbers split into `Int64` (whole, in-range) and `Double` (fractional / exponent / over-range Int64). Full `\uXXXX` escape and surrogate-pair handling. Trailing commas, unquoted keys, and comments rejected.
- `JSON.serialize(_:) -> String` — compact RFC 8259 output preserving insertion order. Control characters escape as `\u00XX`; NaN / Infinity emit as `null` (RFC 8259 disallows them).
- `JSONError` typed-throws enum (`unexpectedCharacter`, `unterminatedString`, `invalidEscape`, `invalidSurrogatePair`, `invalidNumber`, `unexpectedEOF`, `trailingContent`) with line/column metadata.

### Dependencies
- None at runtime. Foundation-free.

### Limitations (out of scope for v0.1)
- `Codable` bridging — deliberately excluded.
- Streaming / partial parse.
- JSON5 / relaxed JSON / comments.
- Pretty-printing / configurable indentation.
- Bignum / decimal precision beyond `Int64` / `Double`. Over-range integers fall back to `Double` with IEEE 754 precision loss.
- Date-typed conveniences. JSON has no date type; pair with `swift-time` at the application layer.
