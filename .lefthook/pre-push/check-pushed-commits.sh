#!/bin/sh
set -eu

tree=$(mktemp -d)
trap 'rm -rf "$tree"' EXIT
trap 'exit 1' HUP INT TERM

checked=""
while read -r _ commit _ _; do
  case "$commit" in
    *[!0]*) ;;
    *) continue ;;
  esac
  case "$checked" in
    *"$commit"*) continue ;;
  esac
  checked="$checked $commit"
  mkdir "$tree/$commit"
  git archive --output "$tree/$commit.tar" "$commit"
  tar -xf "$tree/$commit.tar" -C "$tree/$commit"
  echo "checking $commit"
  (cd "$tree/$commit" && bootstrap/qdx run tasks -- check </dev/null)
done
