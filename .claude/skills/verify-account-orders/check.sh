#!/bin/sh
# check.sh          every order with two accounts and one like (seconds)
# check.sh wide     more accounts, likes, token ends and questions, side by side (under a minute)
# check.sh mutants  breaks the code in twenty ways and wants each one caught (about a minute)
# Works in copies in a temporary folder. Your checkout is only read, and no keychain is touched.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../../.." && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/account-orders.XXXXXX")
trap 'rm -rf "$work"' EXIT
bounds='accounts: 2, likes: 1, ends: 1, reads: 0, undos: 1'

# Swaps one piece of code, which must be there exactly once. If it isn't, the code has changed and this script is due for a look.
swap() {
    FROM=$3 TO=$4 perl -0pi -e 'BEGIN { $n = 0 } $n += s/\Q$ENV{FROM}\E/$ENV{TO}/g; END { exit($n == 1 ? 0 : 1) }' "$work/$1/$2" || { echo "$1: this is no longer once in $2: $3" >&2; exit 1; }
}
# A copy of the package with the search in it, by name and bounds.
copy() {
    mkdir "$work/$1"
    cp "$root"/*.blood "$root"/*.c "$root"/*.m "$root"/package.lock "$work/$1/"
    cp "$here/account_orders.blood" "$work/$1/account_orders_tests.blood"
    swap "$1" cocoa.blood '"SecItemAdd"' '"systole_vault_add"'
    swap "$1" cocoa.blood '"SecItemUpdate"' '"systole_vault_update"'
    swap "$1" cocoa.blood '"SecItemDelete"' '"systole_vault_delete"'
    # The stand-in for the network notes which requests were really started.
    swap "$1" shelf_tests.blood '    if cmd.raw == Rt.sel(c"taskDescription").raw {' '    if cmd.raw == Rt.sel(c"resume").raw { keep_n(this, c"resumed", 1) }
    if cmd.raw == Rt.sel(c"taskDescription").raw {'
    [ "$2" = "$bounds" ] || swap "$1" account_orders_tests.blood "$bounds" "$2"
}
search() { (cd "$work/$1" && blood test 'systole.every order' --engine native --show-output --timeout='systole.every order=280' > out.txt 2>&1) || true; }
passed() { grep -q 'passed=1 failed=0' "$work/$1/out.txt"; }
# The runner prints what a failed test said twice.
show() { awk '/BROKEN/ { n++ } n < 2' "$work/$1/out.txt" | grep -E 'states,|BROKEN|^  (->|Account)|timed out|refused|crash' || true; }
mutant() {
    copy "$1" 'accounts: 2, likes: 2, ends: 1, reads: 0, undos: 0'
    swap "$@"
}

case "${1-}" in
"")
    copy plain "$bounds"
    search plain
    show plain
    passed plain && echo "Every order keeps the promises." || { grep -q BROKEN "$work/plain/out.txt" || tail -15 "$work/plain/out.txt"; exit 1; } ;;
wide)
    bad=0
    copy a 'accounts: 2, likes: 2, ends: 1, reads: 0, undos: 0'
    copy b 'accounts: 3, likes: 1, ends: 2, reads: 0, undos: 0'
    copy c 'accounts: 3, likes: 2, ends: 1, reads: 0, undos: 0'
    copy d 'accounts: 2, likes: 1, ends: 2, reads: 1, undos: 0'
    copy e 'accounts: 2, likes: 2, ends: 1, reads: 0, undos: 2'
    for n in a b c d e; do search $n & done
    wait
    for n in a b c d e; do
        grep -o 'accounts: [0-9].*reads: [0-9], undos: [0-9]' "$work/$n/account_orders_tests.blood" | tail -1
        show $n
        passed $n || { bad=1; echo "FAILED"; }
    done
    exit $bad ;;
mutants)
    # The first is the bug that #81 fixed.
    mutant changes-stay-with-the-next-account spotify.blood '    part_with_token(me)
    let changes = list()' '    let changes = list()'
    mutant sign-in-keeps-the-old-questions spotify.blood '        forget_questions(me)
        let _ = keep(me, c"savedIds", dict())' '        let _ = keep(me, c"savedIds", dict())'
    mutant sign-in-counts-as-a-renewal spotify.blood 'if same(what, k(c"token")) { keep_n(me, c"tokenAsked", 1) }' 'keep_n(me, c"tokenAsked", 1)'
    mutant late-token-replaces-the-new-one player.blood 'if my(my(task, c"question"), c"changes").ok() {' 'if false {'
    mutant lost-like-is-still-counted spotify.blood '            end_change(me, what)
            settle_doubts(me)' '            settle_doubts(me)'
    mutant sign-out-leaves-the-token spotify.blood '    for name in [c"refresh", c"token"] { let _ = keep(me, name, nil()) }
    forget_questions(me)' '    let _ = keep(me, c"refresh", nil())
    forget_questions(me)'
    mutant sign-in-keeps-the-old-account spotify.blood '        let _ = keep(me, c"refresh", given)' '        if !my(me, c"refresh").ok() { let _ = keep(me, c"refresh", given) }'
    mutant new-sign-in-is-not-kept spotify.blood '        store_token(me, given)' ''
    mutant sign-in-renews-the-old-account spotify.blood '    let body = join(join(form, k(c"&client_id=")), saved(c"spotifyClient"))' '    let form = if same(what, k(c"token new")) && my(me, c"refresh").ok() { join(k(c"grant_type=refresh_token&refresh_token="), my(me, c"refresh")) } else { form }
    let body = join(join(form, k(c"&client_id=")), saved(c"spotifyClient"))'
    mutant like-goes-out-for-another-song spotify.blood '        put(d, c"path", path)
        put(d, c"what", what)
        put(d, c"how", how)' '        if has_start(what, c"did ") && !my(me, c"firstPath").ok() { let _ = keep(me, c"firstPath", path) }
        put(d, c"path", if has_start(what, c"did ") { my(me, c"firstPath") } else { path })
        put(d, c"what", what)
        put(d, c"how", how)'
    mutant lost-like-is-not-told spotify.blood '            say_briefly(me, k(c"The last change before the new sign-in wasn'"'"'t made."))
' ''
    mutant refused-like-is-asked-again library.blood '    end_change(me, what)
    let good' '    if code == 401 {
        ask_spotify(me, k(c"PUT"), library_path(item(mo(what, c"componentsSeparatedByString:", k(c" ")), 2)), nil(), what)
        return
    }
    end_change(me, what)
    let good'
    mutant lost-renewal-uses-the-next-token player.blood 'last_changes(this, my(task, c"question"), at(json, c"access_token"))' 'last_changes(this, my(task, c"question"), if code == 0 { my(this, c"token") } else { at(json, c"access_token") })'
    mutant like-is-never-started net.blood '    let _ = m(task, c"resume")' '    if !has_start(my(q, c"what"), c"did ") { let _ = m(task, c"resume") }'
    mutant renewal-is-never-started net.blood '    let _ = m(task, c"resume")' '    if !same(my(q, c"what"), k(c"token")) { let _ = m(task, c"resume") }'
    mutant old-questions-stay-open spotify.blood 'if is_get(q) && is_api(m(m(my(q, c"request"), c"URL"), c"absoluteString")) { end_question(me, q) }' 'if is_get(q) && !has_start(my(q, c"what"), c"has ") && is_api(m(m(my(q, c"request"), c"URL"), c"absoluteString")) { end_question(me, q) }'
    mutant failed-sign-in-forgets-open-requests net.blood '    end_question(me, q)
    if code > 0' '    if code == 400 && same(my(q, c"what"), k(c"token new")) { let _ = m(my(me, c"flying"), c"removeAllObjects") }
    end_question(me, q)
    if code > 0'
    mutant like-ends-at-once library.blood '    ask_spotify(me, k(how), path, body, asked)' '    end_change(me, asked)'
    # Two for undo. The first takes away both of its guards, as either one alone is enough.
    undone='accounts: 2, likes: 1, ends: 1, reads: 0, undos: 1'
    copy undo-outlives-the-account "$undone"
    swap undo-outlives-the-account lists.blood '    forget_undo(me)
' ''
    swap undo-outlives-the-account undo.blood 'if !hearts_hold(me, one, !on, at(one, if redo { c"before" } else { c"after" })) {' 'if false {'
    copy undo-crosses-its-like "$undone"
    swap undo-crosses-its-like undo.blood 'if is_step(one, c"like") && !likes_wait(me, at(one, c"uris")) {' 'if is_step(one, c"like") {'
    for d in "$work"/*/; do search "$(basename "$d")" & done
    wait
    bad=0
    for d in "$work"/*/; do
        n=$(basename "$d")
        if grep -q BROKEN "$d/out.txt"; then echo "caught  $n: $(grep -m1 BROKEN "$d/out.txt" | sed 's/BROKEN: //')"; else echo "MISSED  $n"; tail -5 "$d/out.txt"; bad=1; fi
    done
    exit $bad ;;
*) echo "usage: check.sh [wide|mutants]" >&2; exit 2 ;;
esac
