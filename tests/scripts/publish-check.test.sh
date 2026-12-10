#!/bin/bash
# publish-check.sh (pd-tickets): finds secrets in a draft and fails closed.
source "$(dirname "$0")/../lib.sh"
CHECK="$ROOT/plugins/pd-bot/skills/pd-tickets/scripts/publish-check.sh"

t "publish-check finds each secret form, exits 1, and never prints the value"
box="$(mktemp -d)"
cat >"$box/hits.md" <<'FIXTURE'
one sk-abcdefghijklmnopqrstuvwx1234
two AKIAABCDEFGHIJKLMNOP
three ghp_abcdefghijklmnopqrstuvwxyz123456
four -----BEGIN RSA PRIVATE KEY-----
five api_key = "shortvalue"
six password: 'hunter2'
seven client_secret=abcdefghijklmnopqrstuvwx
FIXTURE
got="$(bash "$CHECK" "$box/hits.md")"; code=$?
[ "$code" = 1 ] && [ "$(printf '%s\n' "$got" | grep -c 'hits.md:')" = 7 ] && printf '%s' "$got" | grep -q 'MATCH, stop' \
  && ! printf '%s' "$got" | grep -qE 'sk-|hunter2|AKIA|shortvalue' && pass || fail "code=$code got=$got"

t "publish-check passes ordinary prose about secrets and tokens"
cat >"$box/clean.md" <<'FIXTURE'
The token: JWT from the auth service.
Password rules: at least 12 characters.
Rotate the secret every 90 days.
FIXTURE
bash "$CHECK" "$box/clean.md" >/dev/null; code=$?
[ "$code" = 0 ] && pass || fail "false positive, code=$code"

t "publish-check fails closed on an unreadable file and on no argument"
bash "$CHECK" "$box/missing.md" 2>/dev/null; a=$?
bash "$CHECK" 2>/dev/null; b=$?
[ "$a" = 2 ] && [ "$b" = 2 ] && pass || fail "a=$a b=$b"
t "publish-check fails closed on a file it cannot scan: NUL byte, UTF-16, directory"
printf 'x\000 sk-abcdefghijklmnopqrstuvwx1234\n' >"$box/nul.md"
printf 'a\000p\000i\000\n\000' >"$box/utf16.md"
mkdir "$box/dir"
bash "$CHECK" "$box/nul.md" >/dev/null 2>&1; a=$?
bash "$CHECK" "$box/utf16.md" >/dev/null 2>&1; b=$?
bash "$CHECK" "$box/dir" >/dev/null 2>&1; c=$?
[ "$a" = 2 ] && [ "$b" = 2 ] && [ "$c" = 2 ] && pass || fail "nul=$a utf16=$b dir=$c"

t "publish-check finds JSON keys, long key formats, prefixed names, bearer tokens and URL passwords"
cat >"$box/forms.md" <<'FIXTURE'
{"password": "hunter2hunter2"}
"api_key": "abcdefghijklmnopqrst"
sk-ant-api03-abcdefghijklmnopqrstuvwxyz
sk-proj-abcdefghijklmnopqrstuvwxyz
AWS_SECRET_ACCESS_KEY=abcdefghijklmnopqrstuvwxyz
Authorization: Bearer abcdefghijklmnopqrstuvwxyz
postgres://admin:pass@db.example.com/app
FIXTURE
# Built at run time: a literal Stripe-shaped string trips GitHub push protection.
printf 'sk_%s_abcdefghijklmnopqrstuvwx\n' live >>"$box/forms.md"
got="$(bash "$CHECK" "$box/forms.md")"
[ "$(printf '%s\n' "$got" | grep -c 'forms.md:')" = 8 ] && pass || fail "got: $got"

t "publish-check finds short values, prose keys and more token families"
cat >"$box/more.md" <<'FIXTURE'
password=hunter2
DB_PASSWORD=short1
passwd=abc
Staging API key: abcdefgh1234567890abcd
Authorization: Basic dXNlcjpwYXNzd29yZA==
\"api_key\": \"abcdefghijklmnopqrst\"
FIXTURE
# Built at run time, because literal token shapes trip GitHub push protection.
printf 'whsec_%s\nAIza%s\nglpat-%s\neyJ%s.eyJ%s.sig\n' abcdefghijklmnopqrstuvwx abcdefghijklmnopqrstuvwxyz123456789 abcdefghijklmnopqrst hbGciOiJIUzI1NiJ9 zdWIiOiIxMjM0In0 >>"$box/more.md"
got="$(bash "$CHECK" "$box/more.md")"
[ "$(printf '%s\n' "$got" | grep -c 'more.md:')" = 10 ] && pass || fail "got: $got"

finish
