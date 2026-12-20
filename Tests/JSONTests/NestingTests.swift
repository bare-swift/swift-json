// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

import Testing
import JSON

@Suite("Nesting limit")
struct NestingTests {
    static func arrays(_ depth: Int) -> String {
        String(repeating: "[", count: depth) + String(repeating: "]", count: depth)
    }

    static func objects(_ depth: Int) -> String {
        String(repeating: "{\"a\":", count: depth - 1) + "{}" + String(repeating: "}", count: depth - 1)
    }

    @Test("the default limit is 128 levels")
    func defaultLimit() throws(JSONError) {
        _ = try JSON.parse(Self.arrays(JSON.defaultMaxDepth))
        _ = try JSON.parse(Self.objects(JSON.defaultMaxDepth))
        #expect(throws: JSONError.nestingTooDeep(line: 1)) { try JSON.parse(Self.arrays(129)) }
        #expect(throws: JSONError.nestingTooDeep(line: 1)) { try JSON.parse(Self.objects(129)) }
    }

    @Test("hostile depth throws instead of overflowing the stack")
    func hostileDepth() {
        #expect(throws: JSONError.nestingTooDeep(line: 1)) {
            try JSON.parse(Self.arrays(1_000_000))
        }
        let mixed = String(repeating: "[{\"k\":", count: 500_000)
        #expect(throws: JSONError.nestingTooDeep(line: 1)) { try JSON.parse(mixed) }
    }

    @Test("maxDepth is configurable and counts arrays and objects together")
    func custom() throws(JSONError) {
        _ = try JSON.parse("[{\"a\":[1]}]", maxDepth: 3)
        #expect(throws: JSONError.nestingTooDeep(line: 1)) { try JSON.parse("[{\"a\":[1]}]", maxDepth: 2) }
        #expect(try JSON.parse("1", maxDepth: 0) == .integer(1))
        #expect(throws: JSONError.nestingTooDeep(line: 1)) { try JSON.parse("[]", maxDepth: 0) }
    }

    @Test("depth is released when a container closes")
    func siblings() throws(JSONError) {
        let wide = "[" + Array(repeating: "[[1]]", count: 1000).joined(separator: ",") + "]"
        #expect(try JSON.parse(wide, maxDepth: 3) != .null)
    }

    @Test("the line where the limit was crossed is reported")
    func line() {
        #expect(throws: JSONError.nestingTooDeep(line: 3)) { try JSON.parse("[\n[\n[", maxDepth: 2) }
    }
}
