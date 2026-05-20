#!/usr/bin/env bash
# Antigravity skill wrapper for macOS + Linux.
# Usage: agy.sh "<prompt>" [timeout_seconds]
# Exit codes:
#   0 = success
#   1 = bad usage
#   2 = agy binary not installed
#   3 = agy installed but not logged in / not responding
#   4 = ran but produced no output (timeout?)

set -uo pipefail

PROMPT="${1:-}"
TIMEOUT="${2:-300}"

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HEALTHCHECK="$SKILL_DIR/.healthcheck"
HEALTHCHECK_MAX_AGE=$((24 * 60 * 60))

if [ -z "$PROMPT" ]; then
    echo "Usage: $0 \"<prompt>\" [timeout_seconds]" >&2
    exit 1
fi

# --- find agy binary ---
AGY=""
for cand in \
    "$(command -v agy 2>/dev/null || true)" \
    "$HOME/.agy/bin/agy" \
    "$HOME/.local/bin/agy" \
    "/usr/local/bin/agy" \
    "/opt/homebrew/bin/agy"; do
    if [ -n "$cand" ] && [ -x "$cand" ]; then
        AGY="$cand"; break
    fi
done

if [ -z "$AGY" ]; then
    cat >&2 <<'EOF'
agy CLI nicht gefunden.

Install (macOS/Linux):
  curl -fsSL https://antigravity.google/cli/install.sh | bash

Danach einmal 'agy' in einem normalen Terminal starten und einloggen.
EOF
    exit 2
fi

# --- timeout command resolution (gtimeout on macOS without coreutils) ---
TIMEOUT_BIN=""
if   command -v timeout  >/dev/null 2>&1; then TIMEOUT_BIN="timeout"
elif command -v gtimeout >/dev/null 2>&1; then TIMEOUT_BIN="gtimeout"
fi

# --- run agy via script(1) to give it a real PTY, capture output ---
# script-syntax differs: BSD (macOS) vs util-linux (Linux).
run_agy() {
    local timeout_s="$1"
    local prompt="$2"
    local logfile
    logfile=$(mktemp -t agyXXXXXX)

    local kernel
    kernel="$(uname -s)"

    local -a cmd
    if [ "$kernel" = "Darwin" ]; then
        cmd=(script -q "$logfile" "$AGY" --dangerously-skip-permissions -p "$prompt")
    else
        cmd=(script -q -c "$AGY --dangerously-skip-permissions -p \"$prompt\"" "$logfile")
    fi

    if [ -n "$TIMEOUT_BIN" ]; then
        "$TIMEOUT_BIN" "$timeout_s" "${cmd[@]}" >/dev/null 2>&1 </dev/null || true
    else
        # bash-only watchdog
        "${cmd[@]}" >/dev/null 2>&1 </dev/null &
        local pid=$!
        ( sleep "$timeout_s" && kill -9 "$pid" 2>/dev/null ) >/dev/null 2>&1 &
        local wpid=$!
        wait "$pid" 2>/dev/null || true
        kill "$wpid" 2>/dev/null || true
    fi

    # Clean output: drop script's header/footer lines, strip CR
    sed -e '/^Script started/d' -e '/^Script done/d' -e '/^script started/d' -e '/^script done/d' "$logfile" \
        | tr -d '\r' \
        | sed -e :a -e '/^$/{$d;N;ba' -e '}'

    rm -f "$logfile"
}

# --- healthcheck (skip if recent) ---
need_probe=true
if [ -f "$HEALTHCHECK" ]; then
    last=$(cat "$HEALTHCHECK" 2>/dev/null || echo 0)
    now=$(date +%s)
    if [ $((now - last)) -lt "$HEALTHCHECK_MAX_AGE" ]; then
        need_probe=false
    fi
fi

if [ "$need_probe" = "true" ]; then
    probe="$(run_agy 30 "Antworte nur mit: OK")"
    if [ -z "$(printf '%s' "$probe" | tr -d '[:space:]')" ]; then
        cat >&2 <<'EOF'
agy ist installiert, antwortet aber nicht (Auth fehlt?).

Bitte einmal 'agy' in einem ganz normalen Terminal starten,
mit deinem Google-Konto einloggen, dann nochmal probieren.
EOF
        exit 3
    fi
    date +%s > "$HEALTHCHECK"
fi

# --- actual prompt ---
answer="$(run_agy "$TIMEOUT" "$PROMPT")"
if [ -z "$(printf '%s' "$answer" | tr -d '[:space:]')" ]; then
    echo "agy lief, aber Output war leer (Timeout nach ${TIMEOUT}s?)." >&2
    exit 4
fi
printf '%s\n' "$answer"
