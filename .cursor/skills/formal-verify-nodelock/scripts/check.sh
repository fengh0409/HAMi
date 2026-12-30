#!/usr/bin/env bash
# Model-check the node-lock protocol and exercise the real LockNode.
set -euo pipefail

SKILL_DIR="$(cd "$(dirname "$0")/.." && pwd)"
REPO_ROOT="$(cd "$SKILL_DIR/../../.." && pwd)"
CACHE_DIR="${HAMI_FORMAL_CACHE:-/tmp/hami-formal-nodelock}"
JAR="$CACHE_DIR/tla2tools.jar"
JAR_URL="https://github.com/tlaplus/tlaplus/releases/download/v1.7.4/tla2tools.jar"
WORKDIR="$CACHE_DIR/run-$$"

need() {
  command -v "$1" >/dev/null 2>&1 || {
    echo "missing command: $1" >&2
    exit 1
  }
}

need java
need go
need curl
mkdir -p "$CACHE_DIR" "$WORKDIR"

if [[ ! -f "$JAR" ]]; then
  curl -fsSL -o "$JAR" "$JAR_URL"
fi

run_tlc() {
  local module="$1"
  local cfg="$2"
  local out="$3"
  java -XX:+UseParallelGC -cp "$JAR" tlc2.TLC -deadlock -config "$SKILL_DIR/spec/$cfg" -metadir "$WORKDIR/$module" "$SKILL_DIR/spec/$module" > "$out" 2>&1
}

echo "checking NodeLock"
if ! run_tlc NodeLock.tla NodeLock.cfg "$WORKDIR/good.log"; then
  echo "NodeLock model failed" >&2
  cat "$WORKDIR/good.log" >&2
  exit 1
fi
grep -q "Model checking completed. No error has been found." "$WORKDIR/good.log"

echo "checking NodeLockBroken fails"
if run_tlc NodeLockBroken.tla NodeLockBroken.cfg "$WORKDIR/broken.log"; then
  echo "broken model unexpectedly passed" >&2
  cat "$WORKDIR/broken.log" >&2
  exit 1
fi
grep -q "Invariant NoStealWhileWaiting is violated" "$WORKDIR/broken.log"

echo "checking real LockNode"
(cd "$SKILL_DIR/checker" && go run .)

echo "formal nodelock check passed"
echo "tlc logs: $WORKDIR"
