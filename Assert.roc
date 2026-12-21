Assert := {}.{
    equal = |expected, actual|
        if actual == expected
            True
        else {
            dbg { expected, actual }
            False
        }

    false = |b|
        if b {
            dbg "Expected False"
            False
        } else
            True

    true = |b|
        if b
            True
        else {
            dbg "Expected False"
            False
        }
}
