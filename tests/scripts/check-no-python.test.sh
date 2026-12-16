#!/bin/bash
# Tests for scripts/check-no-python.sh (ADR 0009). The interpreter names are built at run time
# (PY, ND) so this file does not trip the lint it tests.
source "$(dirname "$0")/../lib.sh"
L="$ROOT/scripts/check-no-python.sh"
PY="pyth""on3"; ND="no""de"

# repo <path> <content>: a temp git repo with one tracked file.
repo() {
  local r; r=$(new_repo)
  mkdir -p "$r/$(dirname "$1")"; printf '%s\n' "$2" > "$r/$1"
  git -C "$r" add -A >/dev/null 2>&1; echo "$r"
}
expect() { # expect <rc> <grep text or ""> <path> <content>
  local r out rc; r=$(repo "$3" "$4"); out=$(bash "$L" --root "$r" 2>&1); rc=$?
  if [ "$rc" = "$1" ] && { [ -z "$2" ] || printf '%s' "$out" | grep -qF "$2"; }; then pass; else fail "rc=$rc out=$out"; fi
}

t "a .py file outside apps/ fails";               expect 1 "tools/x.py" tools/x.py 'print(1)'
t "a .js file outside apps/ fails";               expect 1 "plugins/w/a.js" plugins/w/a.js 'x'
t "a .ts file under apps/ passes";                expect 0 "" apps/ui/a.ts 'x'
t "a script that runs the interpreter fails";     expect 1 "scripts/a.sh:2" scripts/a.sh "#!/bin/bash
v=\$($PY -c 'print(1)')"
t "command -v of the interpreter fails";          expect 1 "plugins/pd-bot/hooks/h.sh:1" plugins/pd-bot/hooks/h.sh "command -v $PY >/dev/null && echo y"
t "a pipe into the interpreter fails";            expect 1 "t.sh:1" t.sh "printf x | $PY -c 1"
t "a workflow step that runs $ND fails";          expect 1 ".github/workflows/ci.yml:1" .github/workflows/ci.yml "      run: $ND --test a"
t "the Shape Board workflow is out of scope";     expect 0 "" .github/workflows/pod-shape-ci.yml "      run: $ND --test a"
t "a script under apps/ is out of scope";         expect 0 "" apps/x/build.sh "$PY -c 1"
t "a comment line passes";                        expect 0 "" scripts/a.sh "# $PY was removed (ADR 0009)"
t "a file name in a string passes";               expect 0 "" tests/a.sh "stage \"\$R\" src/app.py 'x' \"\$B/$PY\""
t "node-version in a workflow passes";            expect 0 "" .github/workflows/ci.yml "          ${ND}-version: 22"

t "an empty repo fails (no files means no check)"
r=$(new_repo); out=$(bash "$L" --root "$r" 2>&1); rc=$?
if [ "$rc" = 1 ]; then pass; else fail "rc=$rc out=$out"; fi

t "this repository passes"
out=$(bash "$L" 2>&1); rc=$?
if [ "$rc" = 0 ]; then pass; else fail "rc=$rc out=$out"; fi

finish
