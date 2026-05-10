// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

/// A parsed JSON value per RFC 8259. Mirrors the spec's six structural
/// types; numbers are split into integer and double cases for precision
/// fidelity (consistent with swift-msgpack and swift-cbor).
///
/// `object` is an *ordered* list of ``Member`` values to preserve insertion
/// order across the parse → serialize round-trip. Lookup is `O(n)`; the
/// rare lookup-heavy consumer can build their own dictionary view.
public indirect enum JSONValue: Sendable, Equatable {
    case null
    case bool(Bool)
    case integer(Int64)
    case double(Double)
    case string(String)
    case array([JSONValue])
    case object([Member])

    public struct Member: Sendable, Equatable {
        public var key: String
        public var value: JSONValue

        public init(key: String, value: JSONValue) {
            self.key = key
            self.value = value
        }
    }
}
