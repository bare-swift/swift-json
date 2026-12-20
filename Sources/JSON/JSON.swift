// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

/// Sendable, Foundation-free JSON parser + serializer per
/// [RFC 8259](https://www.rfc-editor.org/rfc/rfc8259.html).
///
/// `JSON.parse(_:)` produces a ``JSONValue`` from a `String` input;
/// `JSON.serialize(_:)` round-trips it back to RFC-conformant text.
/// Object key order is preserved across the round-trip.
///
/// Numbers are split into ``JSONValue/integer(_:)`` (whole numbers
/// fitting in `Int64`) and ``JSONValue/double(_:)`` (numbers with
/// fractional or exponent parts) so consumers don't lose precision
/// for large integer keys / IDs. Big integers exceeding `Int64`'s
/// range fall back to `double` with the precision loss inherent to
/// IEEE 754.
public enum JSON: Sendable {
    /// The nesting limit that ``parse(_:)`` applies: 128 levels of arrays and
    /// objects, the same default as Rust's `serde_json`.
    public static let defaultMaxDepth = 128

    /// Parse an RFC 8259 JSON document, allowing at most
    /// ``defaultMaxDepth`` levels of nested arrays and objects.
    ///
    /// Deeper input throws ``JSONError/nestingTooDeep(line:)`` instead of
    /// exhausting the stack.
    public static func parse(_ input: String) throws(JSONError) -> JSONValue {
        try Parser.parse(input, maxDepth: defaultMaxDepth)
    }

    /// Parse an RFC 8259 JSON document, allowing at most `maxDepth` levels of
    /// nested arrays and objects.
    ///
    /// The parser recurses once per level, so keep `maxDepth` well within
    /// the thread's stack; a few thousand is safe on default stacks.
    /// Deeper input throws ``JSONError/nestingTooDeep(line:)``.
    public static func parse(_ input: String, maxDepth: Int) throws(JSONError) -> JSONValue {
        try Parser.parse(input, maxDepth: maxDepth)
    }

    /// Serialize a ``JSONValue`` back to compact RFC 8259 form.
    /// Insertion order of object members is preserved; the output is
    /// deliberately **not** canonical (lexicographic key sort would
    /// destroy the input's structural intent).
    public static func serialize(_ value: JSONValue) -> String {
        Serializer.serialize(value)
    }
}
