package [ WordCount ] {
    unicode: "https://github.com/roc-lang/unicode/releases/download/4.4.0/9qGDBYdjWTJFMhauxdUMpWHDQuzRd4E4E2dtBDHNffnS.tar.zst",
    assert: "https://github.com/OldIronHorse/roc-assert/releases/download/0.1.0/58wbaYneD6TU5fCCGhqvDSUey6VTqTNcaY263eHLT3T.tar.zst",
}

import WordCount exposing [
    is_whitespace,
    Counts,
    max_line_length,
    count_bytes,
    count_chars,
    count_words,
    count_lines,
    word_count,
]
import assert.Assert

# tests

expect Assert.true(is_whitespace(" "))
expect Assert.false(is_whitespace("a"))

expect Assert.equal(5, word_count("Mary had a little lamb"))

expect Assert.equal(
    1,
    count_lines(Counts.{ file: "test"}, "Mary had a little lamb").lines
)

expect Assert.equal(
    5,
    count_words(Counts.{ file: "test"}, "Mary had a little lamb").words
)

expect Assert.equal(
    23,
    count_chars(Counts.{ file: "test"}, "Mary had a little lamb").chars
)

expect Assert.equal(
    23,
    count_bytes(Counts.{ file: "test"}, "Mary had a little lamb").bytes
)
