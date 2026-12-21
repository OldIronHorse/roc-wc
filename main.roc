# SPDX-License-Identifier: UPL-1.0
# Copyright (c) 2026 Simon Redding
app [main!] {
    cli: platform "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst",
    weaver: "https://github.com/lukewilliamboswell/weaver/releases/download/0.11.0/7CdYzjBAJmprmnK45oTpmH6BXt76ZASN2Ck5uZQEoWsK.tar.zst",
}

import cli.Stdout
import cli.Stderr
import cli.OsStr
import cli.File
import cli.Path
import weaver.Cli
import weaver.Opt
import weaver.Param
import Assert

WordCountConfig : {
    words: Bool,
    files: List(Str),
}

main! = |args| {
    match Cli.parse_or_display_message(cli_parser, args, OsStr.to_raw) {
        Ok(data) =>
            process!(data)
        Err(Help(message)) =>
            Stdout.line!(message)
        Err(Version(message)) =>
            Stdout.line!(message)
        Err(InvalidUsage(message)) =>
            Stderr.line!(message)
    }
}

process! : WordCountConfig => Try({}, _)
process! = |config| {
    do! : List(Str) => Try({}, _)
    do! = |files|
        match files {
            [] => Ok({})
            [file, .. as rest] => {
                count = Path.from_quote(file)?
                    |> File.open_reader!()?
                    .lines()
                    |> fold_try!(0, |acc, line| line.map_ok(|_| acc + 1))?
                _ = Stdout.line!("${count.to_str()} ${file}")?
                do!(rest)
            }
        }

    do!(config.files)
}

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

# tests
