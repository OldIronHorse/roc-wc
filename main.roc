# SPDX-License-Identifier: UPL-1.0
# Copyright (c) 2026 Simon Redding
app [main!] {
    cli: platform "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst",
    weaver: "https://github.com/lukewilliamboswell/weaver/releases/download/0.11.0/7CdYzjBAJmprmnK45oTpmH6BXt76ZASN2Ck5uZQEoWsK.tar.zst",
    unicode: "https://github.com/roc-lang/unicode/releases/download/4.4.0/9qGDBYdjWTJFMhauxdUMpWHDQuzRd4E4E2dtBDHNffnS.tar.zst",
    tabulate: "https://github.com/OldIronHorse/tabulate/releases/download/0.1.3/BWLSMxwF1hvb5QFGjjT9oFosVoS7gkyFk9BL41TCvga5.tar.zst",
    sfmt: "https://github.com/OldIronHorse/sfmt/releases/download/0.0.6/8Z4MpMTvxHxjEYzkVuGSUT3zSdAYNHawQYoiNnhQkbkx.tar.zst",
}

import cli.Stdout
import cli.Stderr
import cli.Stdin
import cli.OsStr
import cli.File
import cli.Path
import weaver.Cli
import weaver.Opt
import weaver.Param
import unicode.Word
import unicode.Scalar
import unicode.Property
import tabulate.Table
import sfmt.Fmt
import Assert

WordCountConfig := {
    words: Bool,
    bytes: Bool,
    chars: Bool,
    lines: Bool,
    max_line_length: Bool,
    files: List(Str),
}.{
    show = |this|
        if (this.words
                or this.bytes
                or this.chars
                or this.lines
                or this.max_line_length).not()
            [Lines, Words, Chars]
        else
            [
                (this.lines, Lines),
                (this.words, Words),
                (this.chars, Chars),
                (this.bytes, Bytes),
                (this.max_line_length, MaxLineLength),
            ].keep_if(|(f, _)| f)
                .map(|(_, f)| f)
}

main! = |args| {
    match Cli.parse_or_display_message(cli_parser, args, OsStr.to_raw) {
        Ok(data) => {
            process!(data)?
                |> display(data)
                .fold_try!({}, |_, line| Stdout.line!(line))
        }
        Err(Help(message)) =>
            Stdout.line!(message)
        Err(Version(message)) =>
            Stdout.line!(message)
        Err(InvalidUsage(message)) =>
            Stderr.line!(message)
    }
}

Counts := {
    file: Str,
    lines: U64 ?? 0,
    words: U64 ?? 0,
    chars: U64 ?? 0,
    bytes: U64 ?? 0,
    max_line_length: U64 ?? 0,
}

display : List(Counts), WordCountConfig -> List(Str)
display = |counts, config| {
    totals = if counts.len() > 1
        [counts.fold(
            Counts.{ file: "total" },
            |total, { lines, words, chars, bytes, max_line_length, .. }|
                { ..total,
                    lines: total.lines + lines,
                    words: total.words + words,
                    chars: total.chars + chars,
                    bytes: total.bytes + bytes,
                    max_line_length: total.max_line_length.max(max_line_length),
                }
        )] else []
    out = counts.fold(
        [],
        |o, count| o.append(count)
    ).concat(totals)
    cols = [].concat(
        if config.show().contains(Lines)
            [Table.column("", Fmt.int |> Fmt.map(|r| r.lines), { align: Right })]
        else
            []
    ).concat(
        if config.show().contains(Words)
            [Table.column("", Fmt.int |> Fmt.map(|r| r.words), { align: Right })]
        else
            []
    ).concat(
        if config.show().contains(Chars)
            [Table.column("", Fmt.int |> Fmt.map(|r| r.chars), { align: Right })]
        else
            []
    ).concat(
        if config.show().contains(Bytes)
            [Table.column("", Fmt.int |> Fmt.map(|r| r.bytes), { align: Right })]
        else
            []
    ).concat(
        if config.show().contains(MaxLineLength)
            [Table.column("", Fmt.int |> Fmt.map(|r| r.max_line_length), { align: Right })]
        else
            []
    ).append(Table.column("", Fmt.str |> Fmt.map(|r| r.file), {}))
    Table.plain({})
        .with_columns(cols)
        .format(out)
}

process! : WordCountConfig => Try(List(Counts), _)
process! = |config| {
    do_files! : List(Str), List(Counts)=> Try(List(Counts), _)
    do_files! = |files, counts|
        match files {
            [] => Ok(counts)
            [file, .. as rest] => {
                count = Path.from_quote(file)?
                    |> File.open_reader!()?
                    .lines()
                    |> fold_try!(
                        Counts.{ file },
                        |acc, line|
                            line.map_ok(|l| {
                                { ..acc,
                                    lines: acc.lines + 1,
                                    words: acc.words + word_count(l),
                                    chars: acc.chars
                                        + Scalar.iter(l)
                                            .collect()
                                            |> List.len()
                                        + 1 # newline
                                    bytes: acc.bytes + l.to_utf8().len() + 1,
                                    max_line_length: acc.max_line_length.max(
                                        List.len(Scalar.iter(l).collect())),
                                }
                            })
                    )?
                do_files!(rest, counts.append(count))
            }
        }

    do_stream! = |lines, name|
        fold_try!(
            lines,
            Counts.{ file: name },
            |acc, line|
                line.map_ok(|l| {
                    { ..acc,
                        lines: acc.lines + 1,
                        words: acc.words + word_count(l),
                        chars: acc.chars
                            + Scalar.iter(l)
                                .collect()
                                |> List.len()
                            + 1 # newline
                    }
                })
        ).map_ok(List.single)

    if config.files.is_empty()
        do_stream!(Stdin.lines(), "")
    else
        do_files!(config.files, [])
}

is_whitespace = |text|
    Scalar.iter(text)
        .collect()
        |> List.all(|c| Property.is_white_space(c.scalar))

cli_parser : Cli.CliParser(WordCountConfig)
cli_parser =
    Cli.assert_valid(
        Cli.finish(
            {
                words: Opt.flag({
                    short: "w",
                    long: "words",
                    help: "Display word count.",
                }),
                bytes: Opt.flag({
                    short: "c",
                    long: "bytes",
                    help: "Display byte count.",
                }),
                chars: Opt.flag({
                    short: "m",
                    long: "chars",
                    help: "Display character count.",
                }),
                lines: Opt.flag({
                    short: "l",
                    long: "lines",
                    help: "Display line count.",
                }),
                max_line_length: Opt.flag({
                    short: "L",
                    long: "max-line-length",
                    help: "Display the maximum line length.",
                }),
                files: Param.str_list({
                    name: "files",
                    help: "The files to process. -- or omit to read from stdin.",
                }),
            }.Cli,
            {
                name: "roc-wc",
                version: "v0.0.1",
                authors: ["Simon Redding <s1m0n.r3dd1ng@gmail.com>"],
                description: "A reimlpementation of the wc commandline utility",
                text_style: Color,
            },
        ),
    )

fold_try! : Stream(a), acc, (acc, a => Try(acc, _)) => Try(acc, _)
fold_try! = |stream, acc, fn|
    match stream.next!() {
        One({item, rest}) =>
            rest |> fold_try!(fn(acc, item)?, fn)
        Skip({rest}) =>
            rest |> fold_try!(acc, fn)
        Done =>
            Ok(acc)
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


# tests

expect Assert.true(is_whitespace(" "))
expect Assert.false(is_whitespace("a"))

expect Assert.equal(5, word_count("Mary had a little lamb"))
