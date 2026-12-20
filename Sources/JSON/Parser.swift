// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

/// RFC 8259 JSON parser. Recursive descent over Unicode scalars.
///
/// Grammar (RFC 8259 § 2):
/// ```
/// JSON-text = ws value ws
/// value     = false / null / true / object / array / number / string
/// object    = begin-object [ member *( value-separator member ) ] end-object
/// member    = string name-separator value
/// array     = begin-array [ value *( value-separator value ) ] end-array
/// number    = [ minus ] int [ frac ] [ exp ]
/// string    = quotation-mark *char quotation-mark
/// ```
///
/// All numbers are parsed: integers without `.` / `e` / `E` and that fit
/// in `Int64` go to ``JSONValue/integer(_:)``; everything else goes to
/// ``JSONValue/double(_:)``.
enum Parser {
    static func parse(_ input: String, maxDepth: Int) throws(JSONError) -> JSONValue {
        var ctx = ParserContext(input: input, maxDepth: maxDepth)
        ctx.skipWhitespace()
        let value = try ctx.parseValue()
        ctx.skipWhitespace()
        if !ctx.atEnd {
            throw .trailingContent(line: ctx.line)
        }
        return value
    }
}

struct ParserContext {
    let scalars: [Unicode.Scalar]
    var cursor: Int = 0
    var line: Int = 1
    var column: Int = 1
    /// Arrays and objects currently open. The parser recurses once per level,
    /// so this is bounded by `maxDepth` to keep hostile input from exhausting
    /// the stack.
    var depth: Int = 0
    let maxDepth: Int

    init(input: String, maxDepth: Int) {
        self.scalars = Array(input.unicodeScalars)
        self.maxDepth = maxDepth
    }

    mutating func enterContainer() throws(JSONError) {
        depth += 1
        if depth > maxDepth { throw .nestingTooDeep(line: line) }
    }

    var atEnd: Bool { cursor >= scalars.count }

    func peek(offset: Int = 0) -> Unicode.Scalar? {
        let i = cursor + offset
        return i < scalars.count ? scalars[i] : nil
    }

    mutating func advance(_ n: Int = 1) {
        for _ in 0..<n {
            guard cursor < scalars.count else { return }
            if scalars[cursor] == "\n" {
                line += 1
                column = 1
            } else {
                column += 1
            }
            cursor += 1
        }
    }

    mutating func expect(_ scalar: Unicode.Scalar) throws(JSONError) {
        guard let c = peek() else { throw .unexpectedEOF }
        guard c == scalar else {
            throw .unexpectedCharacter(Character(c), line: line, column: column)
        }
        advance()
    }

    /// JSON whitespace per RFC 8259 § 2: %x20 / %x09 / %x0A / %x0D.
    mutating func skipWhitespace() {
        while let c = peek() {
            if c == " " || c == "\t" || c == "\n" || c == "\r" {
                advance()
            } else {
                break
            }
        }
    }

    // MARK: - Top-level value dispatch

    mutating func parseValue() throws(JSONError) -> JSONValue {
        guard let c = peek() else { throw .unexpectedEOF }
        switch c {
        case "{": return try parseObject()
        case "[": return try parseArray()
        case "\"": return .string(try parseString())
        case "t", "f": return try parseBoolLiteral()
        case "n": return try parseNullLiteral()
        case "-", "0"..."9": return try parseNumber()
        default:
            throw .unexpectedCharacter(Character(c), line: line, column: column)
        }
    }

    // MARK: - Literals

    mutating func parseBoolLiteral() throws(JSONError) -> JSONValue {
        if matches("true") { advance(4); return .bool(true) }
        if matches("false") { advance(5); return .bool(false) }
        throw .unexpectedCharacter(Character(peek() ?? "?"), line: line, column: column)
    }

    mutating func parseNullLiteral() throws(JSONError) -> JSONValue {
        if matches("null") { advance(4); return .null }
        throw .unexpectedCharacter(Character(peek() ?? "?"), line: line, column: column)
    }

    func matches(_ literal: String) -> Bool {
        let lit = Array(literal.unicodeScalars)
        guard cursor + lit.count <= scalars.count else { return false }
        for i in 0..<lit.count {
            if scalars[cursor + i] != lit[i] { return false }
        }
        return true
    }

    // MARK: - Strings

    mutating func parseString() throws(JSONError) -> String {
        try expect("\"")
        var s = ""
        while let c = peek() {
            if c == "\"" {
                advance()
                return s
            }
            if c.value < 0x20 {
                throw .unexpectedCharacter(Character(c), line: line, column: column)
            }
            if c == "\\" {
                advance()
                s.unicodeScalars.append(try parseEscape())
            } else {
                s.unicodeScalars.append(c)
                advance()
            }
        }
        throw .unterminatedString(line: line)
    }

    mutating func parseEscape() throws(JSONError) -> Unicode.Scalar {
        guard let c = peek() else { throw .unexpectedEOF }
        advance()
        switch c {
        case "\"": return "\""
        case "\\": return "\\"
        case "/": return "/"
        case "b": return Unicode.Scalar(0x08)!
        case "f": return Unicode.Scalar(0x0C)!
        case "n": return "\n"
        case "r": return "\r"
        case "t": return "\t"
        case "u":
            let high = try readHex4()
            // Surrogate pair detection.
            if high >= 0xD800 && high <= 0xDBFF {
                // High surrogate — require following \uXXXX low surrogate.
                guard peek() == "\\", peek(offset: 1) == "u" else {
                    throw .invalidSurrogatePair(line: line)
                }
                advance(2)
                let low = try readHex4()
                guard low >= 0xDC00 && low <= 0xDFFF else {
                    throw .invalidSurrogatePair(line: line)
                }
                let code: UInt32 = 0x10000 + ((high - 0xD800) << 10) + (low - 0xDC00)
                guard let scalar = Unicode.Scalar(code) else {
                    throw .invalidSurrogatePair(line: line)
                }
                return scalar
            }
            if high >= 0xDC00 && high <= 0xDFFF {
                // Lone low surrogate.
                throw .invalidSurrogatePair(line: line)
            }
            guard let scalar = Unicode.Scalar(high) else {
                throw .invalidEscape("\\u\(String(high, radix: 16))", line: line)
            }
            return scalar
        default:
            throw .invalidEscape("\\\(Character(c))", line: line)
        }
    }

    mutating func readHex4() throws(JSONError) -> UInt32 {
        var v: UInt32 = 0
        for _ in 0..<4 {
            guard let c = peek() else { throw .unexpectedEOF }
            guard let d = hexDigitValue(c) else {
                throw .invalidEscape(String(c), line: line)
            }
            v = (v << 4) | d
            advance()
        }
        return v
    }

    func hexDigitValue(_ c: Unicode.Scalar) -> UInt32? {
        let v = c.value
        if v >= 0x30 && v <= 0x39 { return v - 0x30 }
        if v >= 0x41 && v <= 0x46 { return v - 0x41 + 10 }
        if v >= 0x61 && v <= 0x66 { return v - 0x61 + 10 }
        return nil
    }

    // MARK: - Numbers

    mutating func parseNumber() throws(JSONError) -> JSONValue {
        let start = cursor
        if peek() == "-" { advance() }

        // int part
        guard let first = peek() else { throw .unexpectedEOF }
        if first == "0" {
            advance()
            // RFC 8259: leading zero allowed only when followed by decimal point
            // or exponent or end-of-number; "01" is invalid.
            if let next = peek(), next >= "0" && next <= "9" {
                throw .invalidNumber(literal(from: start), line: line)
            }
        } else if first >= "1" && first <= "9" {
            while let c = peek(), c >= "0" && c <= "9" { advance() }
        } else {
            throw .unexpectedCharacter(Character(first), line: line, column: column)
        }

        var sawDecimal = false
        var sawExponent = false

        if peek() == "." {
            sawDecimal = true
            advance()
            // Must have at least one digit after .
            guard let d = peek(), d >= "0" && d <= "9" else {
                throw .invalidNumber(literal(from: start), line: line)
            }
            while let c = peek(), c >= "0" && c <= "9" { advance() }
        }

        if let c = peek(), c == "e" || c == "E" {
            sawExponent = true
            advance()
            if peek() == "+" || peek() == "-" { advance() }
            guard let d = peek(), d >= "0" && d <= "9" else {
                throw .invalidNumber(literal(from: start), line: line)
            }
            while let c2 = peek(), c2 >= "0" && c2 <= "9" { advance() }
        }

        let raw = literal(from: start)

        if sawDecimal || sawExponent {
            guard let d = Double(raw) else {
                throw .invalidNumber(raw, line: line)
            }
            return .double(d)
        }

        // Integer-shaped: try Int64 first; fall back to Double for over-range.
        if let i = Int64(raw) {
            return .integer(i)
        }
        if let d = Double(raw) {
            return .double(d)
        }
        throw .invalidNumber(raw, line: line)
    }

    func literal(from start: Int) -> String {
        var s = ""
        for i in start..<cursor { s.unicodeScalars.append(scalars[i]) }
        return s
    }

    // MARK: - Objects and arrays

    mutating func parseObject() throws(JSONError) -> JSONValue {
        try expect("{")
        try enterContainer()
        defer { depth -= 1 }
        skipWhitespace()
        var members: [JSONValue.Member] = []
        if peek() == "}" {
            advance()
            return .object(members)
        }
        while true {
            skipWhitespace()
            let key = try parseString()
            skipWhitespace()
            try expect(":")
            skipWhitespace()
            let value = try parseValue()
            members.append(.init(key: key, value: value))
            skipWhitespace()
            if peek() == "," {
                advance()
                continue
            }
            if peek() == "}" {
                advance()
                return .object(members)
            }
            guard let c = peek() else { throw .unexpectedEOF }
            throw .unexpectedCharacter(Character(c), line: line, column: column)
        }
    }

    mutating func parseArray() throws(JSONError) -> JSONValue {
        try expect("[")
        try enterContainer()
        defer { depth -= 1 }
        skipWhitespace()
        var items: [JSONValue] = []
        if peek() == "]" {
            advance()
            return .array(items)
        }
        while true {
            skipWhitespace()
            items.append(try parseValue())
            skipWhitespace()
            if peek() == "," {
                advance()
                continue
            }
            if peek() == "]" {
                advance()
                return .array(items)
            }
            guard let c = peek() else { throw .unexpectedEOF }
            throw .unexpectedCharacter(Character(c), line: line, column: column)
        }
    }
}
