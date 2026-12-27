#!/bin/sh
# check.sh          every order with two accounts and two likes, on the code as it is here (seconds)
# check.sh wide     more accounts, token ends and questions, three searches side by side (about a minute and a half)
# check.sh mutants  breaks a copy of the code in six ways and wants each one caught (about half a minute)
# Your checkout is only read: wide and mutants work in copies in a temporary folder.
set -eu
cd "$(dirname "$0")/../../.."
root=$PWD
name='systole.in every order of sign-ins, tokens and answers a like goes to the account that made it'
bounds='accounts: 2, likes: 2, ends: 1, reads: 0'
search() { blood test "$name" --engine native --show-output --timeout="$name=240" "$@"; }
work=
trap '[ -z "$work" ] || rm -rf "$work"' EXIT
copy() { mkdir "$work/$1"; cp "$root"/*.blood "$root"/package.lock "$work/$1/"; }

# Swaps one piece of code, which must be there exactly once. If it isn't, the code has changed and this list is due for a look.
swap() {
    FROM=$3 TO=$4 perl -0pi -e 'BEGIN { $n = 0 } $n += s/\Q$ENV{FROM}\E/$ENV{TO}/g; END { exit($n == 1 ? 0 : 1) }' "$work/$1/$2" || { echo "mutant $1: its code is no longer once in $2" >&2; exit 1; }
}
mutant() { copy "$1"; swap "$@"; }

case "${1-}" in
"") search ;;
wide)
    work=$(mktemp -d "${TMPDIR:-/tmp}/account-orders.XXXXXX")
    for more in "3 2 1 0" "2 2 2 0" "2 2 1 1"; do
        set -- $more
        mutant "$1$2$3$4" account_tests.blood "$bounds" "accounts: $1, likes: $2, ends: $3, reads: $4"
        (cd "$work/$1$2$3$4" && search --release > out.txt 2>&1 || true) &
    done
    wait
    bad=0
    for d in "$work"/*/; do
        echo "accounts, likes, token ends, questions: $(basename "$d" | sed 's/./& /g')"
        grep -E 'states,|BROKEN|->|timed out|signed in$' "$d/out.txt" || true
        grep -q 'passed=1 failed=0' "$d/out.txt" || bad=1
    done
    exit $bad ;;
mutants)
    work=$(mktemp -d "${TMPDIR:-/tmp}/account-orders.XXXXXX")
    # The first is the bug that #81 fixed.
    mutant changes-stay-with-the-next-account spotify.blood '    part_with_token(me)
    let changes = list()' '    let changes = list()'
    mutant sign-in-keeps-the-old-questions spotify.blood '        forget_questions(me)
        let _ = keep(me, c"savedIds", dict())' '        let _ = keep(me, c"savedIds", dict())'
    mutant sign-in-counts-as-a-renewal spotify.blood 'if same(what, k(c"token")) { keep_n(me, c"tokenAsked", 1) }' 'keep_n(me, c"tokenAsked", 1)'
    mutant late-token-replaces-the-new-one player.blood 'if my(my(task, c"question"), c"changes").ok() {' 'if false {'
    mutant lost-change-is-still-counted spotify.blood '            end_change(me, what)
            settle_doubts(me)' '            settle_doubts(me)'
    mutant sign-out-leaves-the-token spotify.blood '    for name in [c"refresh", c"token"] { let _ = keep(me, name, nil()) }
    forget_questions(me)' '    let _ = keep(me, c"refresh", nil())
    forget_questions(me)'
    for d in "$work"/*/; do (cd "$d" && search > out.txt 2>&1 || true) & done
    wait
    bad=0
    for d in "$work"/*/; do
        if grep -q BROKEN "$d/out.txt"; then echo "caught  $(basename "$d"): $(grep BROKEN "$d/out.txt" | sed 's/BROKEN: //')"; else echo "MISSED  $(basename "$d")"; tail -5 "$d/out.txt"; bad=1; fi
        [ "${SHOW-}" ] && grep -E '^ +(->|Account)' "$d/out.txt"
    done
    exit $bad ;;
*) echo "usage: check.sh [wide|mutants]" >&2; exit 2 ;;
esac
