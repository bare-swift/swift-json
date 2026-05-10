// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception

import Testing
@testable import JSON

@Suite("Parser — primitives")
struct ParserPrimitivesTests {
    @Test("null")
    func nullValue() throws {
        #expect(try JSON.parse("null") == .null)
    }

    @Test("booleans")
    func booleans() throws {
        #expect(try JSON.parse("true") == .bool(true))
        #expect(try JSON.parse("false") == .bool(false))
    }

    @Test("integer")
    func integer() throws {
        #expect(try JSON.parse("0") == .integer(0))
        #expect(try JSON.parse("42") == .integer(42))
        #expect(try JSON.parse("-1") == .integer(-1))
        #expect(try JSON.parse("9223372036854775807") == .integer(Int64.max))
        #expect(try JSON.parse("-9223372036854775808") == .integer(Int64.min))
    }

    @Test("double")
    func double() throws {
        #expect(try JSON.parse("1.5") == .double(1.5))
        #expect(try JSON.parse("0.1") == .double(0.1))
        #expect(try JSON.parse("-0.5") == .double(-0.5))
        #expect(try JSON.parse("1e6") == .double(1e6))
        #expect(try JSON.parse("1.5E-3") == .double(1.5e-3))
        #expect(try JSON.parse("2.5e+10") == .double(2.5e10))
    }

    @Test("integer overflow falls back to double")
    func integerOverflow() throws {
        // 2^63 = 9223372036854775808 — one past Int64.max.
        if case .double(let d) = try JSON.parse("9223372036854775808") {
            #expect(d == 9_223_372_036_854_775_808.0)
        } else {
            Issue.record("expected double for over-range integer")
        }
    }
}

@Suite("Parser — strings")
struct ParserStringsTests {
    @Test("simple")
    func simple() throws {
        #expect(try JSON.parse(#""hello""#) == .string("hello"))
    }

    @Test("empty")
    func empty() throws {
        #expect(try JSON.parse(#""""#) == .string(""))
    }

    @Test("standard escapes")
    func standardEscapes() throws {
        let input = #""\"\\\/\b\f\n\r\t""#
        let value = try JSON.parse(input)
        #expect(value == .string("\"\\/\u{08}\u{0C}\n\r\t"))
    }

    @Test("\\uXXXX escape")
    func unicodeEscape() throws {
        #expect(try JSON.parse(#""é""#) == .string("é"))
        #expect(try JSON.parse(#""世界""#) == .string("世界"))
    }

    @Test("surrogate pair")
    func surrogatePair() throws {
        // U+1F389 (🎉) = high D83C + low DF89
        #expect(try JSON.parse(#""🎉""#) == .string("🎉"))
    }

    @Test("lone high surrogate fails")
    func loneHighSurrogate() {
        #expect(throws: JSONError.invalidSurrogatePair(line: 1)) {
            try JSON.parse(#""\uD83C""#)
        }
    }

    @Test("lone low surrogate fails")
    func loneLowSurrogate() {
        #expect(throws: JSONError.invalidSurrogatePair(line: 1)) {
            try JSON.parse(#""\uDF89""#)
        }
    }

    @Test("unterminated string")
    func unterminated() {
        #expect(throws: JSONError.unterminatedString(line: 1)) {
            try JSON.parse(#""open"#)
        }
    }

    @Test("control character in string fails")
    func controlChar() {
        let input = "\"hello\nworld\""
        #expect(throws: (any Error).self) {
            try JSON.parse(input)
        }
    }

    @Test("invalid escape fails")
    func invalidEscape() {
        #expect(throws: (any Error).self) {
            try JSON.parse(#""\q""#)
        }
    }
}

@Suite("Parser — arrays / objects")
struct ParserContainersTests {
    @Test("empty array")
    func emptyArray() throws {
        #expect(try JSON.parse("[]") == .array([]))
    }

    @Test("array of integers")
    func intArray() throws {
        #expect(try JSON.parse("[1, 2, 3]") == .array([.integer(1), .integer(2), .integer(3)]))
    }

    @Test("array of mixed types")
    func mixedArray() throws {
        let v = try JSON.parse(#"[1, "two", 3.0, null, true]"#)
        #expect(v == .array([
            .integer(1),
            .string("two"),
            .double(3.0),
            .null,
            .bool(true),
        ]))
    }

    @Test("nested array")
    func nestedArray() throws {
        let v = try JSON.parse("[[1, 2], [3, 4]]")
        #expect(v == .array([
            .array([.integer(1), .integer(2)]),
            .array([.integer(3), .integer(4)]),
        ]))
    }

    @Test("empty object")
    func emptyObject() throws {
        #expect(try JSON.parse("{}") == .object([]))
    }

    @Test("simple object")
    func simpleObject() throws {
        let v = try JSON.parse(#"{"name": "alice", "age": 30}"#)
        #expect(v == .object([
            .init(key: "name", value: .string("alice")),
            .init(key: "age", value: .integer(30)),
        ]))
    }

    @Test("object preserves insertion order")
    func objectOrder() throws {
        let v = try JSON.parse(#"{"c": 3, "a": 1, "b": 2}"#)
        if case .object(let members) = v {
            #expect(members.map { $0.key } == ["c", "a", "b"])
        } else {
            Issue.record("expected object")
        }
    }

    @Test("nested object")
    func nestedObject() throws {
        let v = try JSON.parse(#"{"outer": {"inner": 42}}"#)
        if case .object(let outer) = v,
           case .object(let inner) = outer[0].value {
            #expect(inner[0].key == "inner")
            #expect(inner[0].value == .integer(42))
        } else {
            Issue.record("expected nested object")
        }
    }

    @Test("array of objects")
    func arrayOfObjects() throws {
        let v = try JSON.parse(#"[{"id": 1}, {"id": 2}]"#)
        if case .array(let items) = v {
            #expect(items.count == 2)
        } else {
            Issue.record("expected array")
        }
    }

    @Test("whitespace tolerance")
    func whitespace() throws {
        let v = try JSON.parse("  {\n  \"a\" : 1 ,\n  \"b\" : 2\n }  ")
        #expect(v == .object([
            .init(key: "a", value: .integer(1)),
            .init(key: "b", value: .integer(2)),
        ]))
    }
}

@Suite("Parser — error paths")
struct ParserErrorTests {
    @Test("empty input")
    func emptyInput() {
        #expect(throws: JSONError.unexpectedEOF) {
            try JSON.parse("")
        }
    }

    @Test("trailing content fails")
    func trailing() {
        #expect(throws: (any Error).self) {
            try JSON.parse("{} extra")
        }
    }

    @Test("trailing comma in array fails (RFC 8259 strict)")
    func trailingCommaArray() {
        #expect(throws: (any Error).self) {
            try JSON.parse("[1, 2,]")
        }
    }

    @Test("trailing comma in object fails")
    func trailingCommaObject() {
        #expect(throws: (any Error).self) {
            try JSON.parse(#"{"a": 1,}"#)
        }
    }

    @Test("unquoted key fails")
    func unquotedKey() {
        #expect(throws: (any Error).self) {
            try JSON.parse("{a: 1}")
        }
    }

    @Test("leading zero on integer fails")
    func leadingZero() {
        #expect(throws: (any Error).self) {
            try JSON.parse("01")
        }
    }

    @Test("decimal without leading digit fails")
    func leadingDecimal() {
        #expect(throws: (any Error).self) {
            try JSON.parse(".5")
        }
    }

    @Test("decimal without trailing digit fails")
    func trailingDecimal() {
        #expect(throws: (any Error).self) {
            try JSON.parse("1.")
        }
    }

    @Test("exponent without digit fails")
    func emptyExponent() {
        #expect(throws: (any Error).self) {
            try JSON.parse("1e")
        }
    }

    @Test("unmatched closing bracket")
    func unmatchedBracket() {
        #expect(throws: (any Error).self) {
            try JSON.parse("]")
        }
    }
}

@Suite("Serializer")
struct SerializerTests {
    @Test("primitives")
    func primitives() {
        #expect(JSON.serialize(.null) == "null")
        #expect(JSON.serialize(.bool(true)) == "true")
        #expect(JSON.serialize(.bool(false)) == "false")
        #expect(JSON.serialize(.integer(42)) == "42")
        #expect(JSON.serialize(.integer(-17)) == "-17")
    }

    @Test("string with escapes")
    func stringEscapes() {
        #expect(JSON.serialize(.string("hello\nworld")) == #""hello\nworld""#)
        #expect(JSON.serialize(.string("tab\there")) == #""tab\there""#)
        #expect(JSON.serialize(.string("quote\"x")) == #""quote\"x""#)
        #expect(JSON.serialize(.string("backslash\\x")) == #""backslash\\x""#)
    }

    @Test("string with control character (\\u escape)")
    func stringControl() {
        let s = "\u{01}"  // SOH
        #expect(JSON.serialize(.string(s)) == "\"\\u0001\"")
    }

    @Test("array")
    func array() {
        #expect(JSON.serialize(.array([.integer(1), .integer(2)])) == "[1,2]")
        #expect(JSON.serialize(.array([])) == "[]")
    }

    @Test("object preserves insertion order")
    func objectOrder() {
        let v = JSONValue.object([
            .init(key: "z", value: .integer(1)),
            .init(key: "a", value: .integer(2)),
        ])
        #expect(JSON.serialize(v) == #"{"z":1,"a":2}"#)
    }

    @Test("NaN / infinity emit null")
    func nanInf() {
        #expect(JSON.serialize(.double(.nan)) == "null")
        #expect(JSON.serialize(.double(.infinity)) == "null")
        #expect(JSON.serialize(.double(-.infinity)) == "null")
    }
}

@Suite("Round-trip — parse + serialize")
struct RoundTripTests {
    @Test("primitives")
    func primitives() throws {
        let cases = [
            ("null", JSONValue.null),
            ("true", .bool(true)),
            ("false", .bool(false)),
            ("0", .integer(0)),
            ("-1", .integer(-1)),
            (#""hello""#, .string("hello")),
        ]
        for (input, expected) in cases {
            let parsed = try JSON.parse(input)
            #expect(parsed == expected)
            #expect(JSON.serialize(parsed) == input)
        }
    }

    @Test("realistic API response")
    func realistic() throws {
        let input = #"{"id":42,"name":"alice","tags":["admin","user"],"score":95.5,"active":true,"meta":null}"#
        let parsed = try JSON.parse(input)
        #expect(JSON.serialize(parsed) == input)
    }

    @Test("nested document")
    func nested() throws {
        let input = #"{"a":{"b":{"c":[1,2,3]}}}"#
        let parsed = try JSON.parse(input)
        #expect(JSON.serialize(parsed) == input)
    }

    @Test("Unicode round-trip")
    func unicode() throws {
        let input = #""héllo, 世界 🎉""#
        let parsed = try JSON.parse(input)
        // Round-trips by content (escape form may differ for non-ASCII; we
        // emit verbatim).
        #expect(parsed == .string("héllo, 世界 🎉"))
        // Re-parsing the serialized form should produce the same value.
        let reparsed = try JSON.parse(JSON.serialize(parsed))
        #expect(reparsed == parsed)
    }

    @Test("escape sequences canonicalize")
    func escapeCanonical() throws {
        // \t and the literal tab parse to the same value.
        let parsed = try JSON.parse(#""tab\tform""#)
        #expect(parsed == .string("tab\tform"))
        // Serializer emits the canonical \t form.
        #expect(JSON.serialize(parsed) == #""tab\tform""#)
    }

    @Test("integer / double distinction is preserved")
    func numberDistinction() throws {
        let v = try JSON.parse("[1, 1.0]")
        #expect(v == .array([.integer(1), .double(1.0)]))
        // Round-trip preserves the distinction.
        #expect(JSON.serialize(v) == "[1,1.0]")
    }
}

@Suite("End-to-end")
struct EndToEndTests {
    @Test("parse a realistic OTLP-shaped JSON envelope")
    func otlpShape() throws {
        let input = """
        {
          "resourceLogs": [
            {
              "resource": {
                "attributes": [
                  {"key": "service.name", "value": {"stringValue": "checkout"}}
                ]
              },
              "scopeLogs": [
                {
                  "scope": {"name": "checkout-handler"},
                  "logRecords": [
                    {
                      "severityNumber": 9,
                      "severityText": "INFO",
                      "body": {"stringValue": "payment received"}
                    }
                  ]
                }
              ]
            }
          ]
        }
        """
        let parsed = try JSON.parse(input)
        // Should round-trip through serializer back to compact form and reparse equal.
        let compact = JSON.serialize(parsed)
        let reparsed = try JSON.parse(compact)
        #expect(reparsed == parsed)
    }
}
