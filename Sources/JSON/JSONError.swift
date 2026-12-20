// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

/// Errors thrown by ``JSON/parse(_:)`` and ``JSON/parse(_:maxDepth:)``.
public enum JSONError: Error, Equatable, Sendable {
    /// Parser hit an unexpected character at this position.
    case unexpectedCharacter(Character, line: Int, column: Int)

    /// String literal opened but never closed before EOF.
    case unterminatedString(line: Int)

    /// Backslash escape sequence inside a string was malformed.
    case invalidEscape(String, line: Int)

    /// `\uXXXX` surrogate pair was malformed (lone high or low surrogate,
    /// or low surrogate without a preceding high).
    case invalidSurrogatePair(line: Int)

    /// Numeric literal could not be parsed.
    case invalidNumber(String, line: Int)

    /// Reached end of input while expecting more.
    case unexpectedEOF

    /// Document had trailing non-whitespace bytes after the top-level value.
    case trailingContent(line: Int)

    /// Arrays and objects were nested deeper than the parse's `maxDepth`
    /// (``JSON/defaultMaxDepth`` unless one was given). The line is where the
    /// limit was crossed.
    case nestingTooDeep(line: Int)
}
