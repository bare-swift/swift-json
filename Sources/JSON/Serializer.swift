// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

/// RFC 8259 JSON serializer. Compact form (no indentation, no whitespace
/// between structural tokens). Insertion order of object members is
/// preserved — output is intentionally non-canonical, since `JSONValue`
/// carries member order intentionally.
///
/// Strings escape: `\"`, `\\`, `\b`, `\f`, `\n`, `\r`, `\t`, and any
/// other control character (< 0x20) as `\u00XX`. Other characters are
/// emitted verbatim (the text is output as a Swift `String`, so any
/// further encoding to bytes is the caller's choice).
enum Serializer {
    static func serialize(_ value: JSONValue) -> String {
        var out = ""
        emit(value, into: &out)
        return out
    }

    static func emit(_ value: JSONValue, into out: inout String) {
        switch value {
        case .null:
            out.append("null")
        case .bool(let b):
            out.append(b ? "true" : "false")
        case .integer(let n):
            out.append(String(n))
        case .double(let d):
            // RFC 8259 disallows NaN / Infinity in JSON. Emit "null" as a
            // pragmatic fallback that produces valid output; consumers
            // wanting strict failure should validate before serializing.
            if d.isNaN || d.isInfinite {
                out.append("null")
                return
            }
            out.append(formatDouble(d))
        case .string(let s):
            emitString(s, into: &out)
        case .array(let items):
            out.append("[")
            for (i, item) in items.enumerated() {
                if i > 0 { out.append(",") }
                emit(item, into: &out)
            }
            out.append("]")
        case .object(let members):
            out.append("{")
            for (i, m) in members.enumerated() {
                if i > 0 { out.append(",") }
                emitString(m.key, into: &out)
                out.append(":")
                emit(m.value, into: &out)
            }
            out.append("}")
        }
    }

    private static func emitString(_ s: String, into out: inout String) {
        out.append("\"")
        for scalar in s.unicodeScalars {
            switch scalar {
            case "\"": out.append("\\\"")
            case "\\": out.append("\\\\")
            case "\n": out.append("\\n")
            case "\r": out.append("\\r")
            case "\t": out.append("\\t")
            case Unicode.Scalar(0x08)!: out.append("\\b")
            case Unicode.Scalar(0x0C)!: out.append("\\f")
            default:
                if scalar.value < 0x20 {
                    out.append("\\u")
                    let hex = String(scalar.value, radix: 16, uppercase: false)
                    for _ in 0..<(4 - hex.count) { out.append("0") }
                    out.append(hex)
                } else {
                    out.unicodeScalars.append(scalar)
                }
            }
        }
        out.append("\"")
    }

    /// `String(_: Double)` produces a number-like form ("1.0" for 1.0,
    /// "1e-300" for tiny doubles, "inf" for infinity). RFC 8259 requires
    /// the form match its `number` grammar; Swift's default formatter
    /// happens to produce conformant output for finite values.
    private static func formatDouble(_ d: Double) -> String {
        // Whole-number doubles like 1.0, 2.0 … round-trip through Double
        // serialization fine; Swift's default keeps the trailing ".0".
        return String(d)
    }
}
