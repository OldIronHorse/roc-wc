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

WordCountConfig : {
    words: Bool,
    files: List(Str),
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
}

display : List(Counts), WordCountConfig -> List(Str)
display = |counts, _config| {
    totals = if counts.len() > 1
        [counts.fold(
            Counts.{ file: "total" },
            |total, { lines, words, chars, .. }|
                { ..total,
                    lines: total.lines + lines,
                    words: total.words + words,
                    chars: total.chars + chars,
                }
        )] else []
    out = counts.fold(
        [],
        |o, count| o.append(count)
    ).concat(totals)
    Table.plain({})
        .with_columns([
            Table.column("", Fmt.int |> Fmt.map(|r| r.lines), { align: Right }),
            Table.column("", Fmt.int |> Fmt.map(|r| r.words), { align: Right }),
            Table.column("", Fmt.int |> Fmt.map(|r| r.chars), { align: Right }),
            Table.column("", Fmt.str |> Fmt.map(|r| r.file), {}),
        ]).format(out)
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
                files: Param.str_list({
                    name: "files",
                    help: "The files to process",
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
