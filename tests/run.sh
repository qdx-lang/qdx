#!/usr/bin/env bash
set -u
cd "$(dirname "$0")/.."

compiler=${1:?usage: run.sh <compiler>}
out_dir=build/tests
mkdir -p "$out_dir"
pass=0
fail=0

failed() {
  echo "FAIL $1: $2"
  fail=$((fail + 1))
}

require_complete_listing() {
  local dir=$1 listing=$2
  if ! diff <(cut -d' ' -f1 "$listing" | sort) <(basename -s .qdx "$dir"/*.qdx | sort) >/dev/null; then
    failed "$listing" "does not list exactly the programs in $dir"
  fi
}

require_complete_listing tests/seed/accept tests/seed/accept.expect
require_complete_listing tests/seed/reject tests/seed/reject.expect

while read -r name want_exit want_out; do
  bin=$out_dir/$name
  if ! "$compiler" std/*.qdx "tests/seed/accept/$name.qdx" -o "$bin" 2>"$bin.err"; then
    failed "$name" "did not compile: $(cat "$bin.err")"
    continue
  fi
  got_out=$("$bin" 2>"$bin.stderr")
  got_exit=$?
  if [ "$got_exit" != "$want_exit" ]; then
    failed "$name" "exit status $got_exit, expected $want_exit"
  elif [ "$got_out" != "$want_out" ]; then
    failed "$name" "output '$got_out', expected '$want_out'"
  else
    pass=$((pass + 1))
  fi
done < tests/seed/accept.expect

while read -r name want_message; do
  bin=$out_dir/$name
  if "$compiler" std/*.qdx "tests/seed/reject/$name.qdx" -o "$bin" 2>"$bin.err"; then
    failed "$name" "compiled, but should have been rejected"
  elif ! grep -qF -- "$want_message" "$bin.err"; then
    failed "$name" "wrong message: $(cat "$bin.err")"
  else
    pass=$((pass + 1))
  fi
done < tests/seed/reject.expect

echo "$compiler: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
