import unicode.Scalar
import unicode.Property

WordCount := {}.{
    Counts := {
        file: Str,
        lines: U64 ?? 0,
        words: U64 ?? 0,
        chars: U64 ?? 0,
        bytes: U64 ?? 0,
        max_line_length: U64 ?? 0,
    }

    is_whitespace = |text|
        Scalar.iter(text)
            .collect()
            |> List.all(|c| Property.is_white_space(c.scalar))

    max_line_length : Counts, Str -> Counts
    max_line_length = |counts, line|
        { ..counts,
            max_line_length:
                counts.max_line_length.max(List.len(Scalar.iter(line).collect())) + 1,
        }

    count_bytes : Counts, Str -> Counts
    count_bytes = |counts, line|
        { ..counts,
            bytes: counts.bytes
                + line.to_utf8().len()
                + 1, # newline
        }

    count_lines : Counts, Str -> Counts
    count_lines = |counts, _|
        { ..counts, lines: counts.lines + 1 }

    count_words : Counts, Str -> Counts
    count_words = |counts, line|
        { ..counts, words: counts.words + word_count(line) }

    count_chars : Counts, Str -> Counts
    count_chars = |counts, line|
        { ..counts,
            chars: counts.chars
                + Scalar.iter(line)
                    .collect()
                    |> List.len()
                + 1, # newline
        }

    word_count = |text|
        Scalar.iter(text)
            .fold(
                { count: 0, in_word: False },
                |{ count, in_word }, c|
                    match (Property.is_white_space(c.scalar), in_word) {
                        (True, _) => { count, in_word: False }
                        (False, False) => { count: count + 1, in_word: True }
                        (False, True) => { count, in_word: True }
                    }
            ).count
}
