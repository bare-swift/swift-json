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
/// IEEE 754; bignum support is deferred to v0.2 if a real consumer
/// needs it.
public enum JSON: Sendable {
    /// Parse an RFC 8259 JSON document.
    public static func parse(_ input: String) throws(JSONError) -> JSONValue {
        try Parser.parse(input)
    }

    /// Serialize a ``JSONValue`` back to compact RFC 8259 form.
    /// Insertion order of object members is preserved; the output is
    /// deliberately **not** canonical (lexicographic key sort would
    /// destroy the input's structural intent).
    public static func serialize(_ value: JSONValue) -> String {
        Serializer.serialize(value)
    }
}
