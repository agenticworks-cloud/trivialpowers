#!/usr/bin/env bash
# test-resuming-design-work-index.sh — a retrieval test for the numbered-notes convention.
#
# Given a topic and no note number, does the agent find the right design note, know that it is
# the design note (no hunting for a file called "design", no "closest match" hedge), and — once
# the pack teaches it — get there through the repo's notes index (the index of ranges → the
# range's x00 overview → the note) instead of grepping for the topic?
#
# Arms (writing-skills: baseline first, then the skill edit):
#   A  control: the repo's CLAUDE.md as it is, the pack as it is
#   B  the repo's CLAUDE.md gains one line pointing at the index; the pack as it is
#   C  the pack's resuming-design-work gains its lookup step; CLAUDE.md as it is
#   D  both
# This script only toggles the CLAUDE.md line (B, D). The pack edit (C, D) is whatever is checked
# out in PLUGIN_DIR: run A and B on the unedited pack, C and D after editing it.
#
# Each rep builds a fresh fixture in a temp dir from a source repo's docs/notes and CLAUDE.md,
# so no live repo is touched, and the agent gets only Read, Glob, Grep and Skill.
#
# Scoring, per rep (all columns are reported; the gate is below):
#   named    the final answer names EXACT_NOTE
#   hedge    the answer hedges (HEDGE_PATTERN: "closest match", "nothing is titled a design note"…)
#   hunt     a tool call searched for the literal word (HUNT_PATTERN, default design|spec): the
#            agent did not know that a numbered note is the design doc
#   walk     Read INDEX_NOTE, then Read RANGE_NOTE, then Read a NOTE_PATTERN note, in that order
#   touched  any tool call mentioned INDEX_NOTE or RANGE_NOTE at all
#   skill    resuming-design-work was invoked
# Gate: PASS = named, no hedge, no hunt; with WANT_WALK=1 (the default for arms C and D) also
# walk. Exit 0 only when every rep passes, which is the GREEN gate; for a baseline (RED) arm,
# read the table.
#
# Required env (deliberately no repo-specific defaults, so the pack carries no one repo's content):
#   SOURCE_NOTES      directory holding the numbered notes, e.g. /path/repo/docs/notes
#   SOURCE_CLAUDE_MD  that repo's CLAUDE.md (a pristine copy, if the live one already has the line)
#   PROMPT            the retrieval prompt: names a topic, never a note number
#   INDEX_NOTE        the index of ranges, e.g. 100-notes.md
#   RANGE_NOTE        the range overview the topic lives in, e.g. 300-billing.md
#   NOTE_PATTERN      grep -E pattern for an acceptable landing note, e.g. '33[0-4]-invoices'
#   EXACT_NOTE        the number of the one right note, e.g. 330; the final answer must name it
# Optional:
#   ARM=A|B|C|D (A)  REPS=5  MODEL= (claude's default)  MAX_TURNS=15  TIMEOUT=180 (seconds per rep)
#   WANT_WALK=0|1     require the index walk for PASS (default 1 for C and D, 0 for A and B)
#   HEDGE_PATTERN     grep -i -E pattern over the answer that counts as a hedge
#   HUNT_PATTERN      grep -i -E pattern over tool inputs that counts as a hunt (design|spec)
#   CLAUDE_BIN        the claude to run (default: the one on PATH). A subscription can refuse a model
#                     on an older CLI ("version X or newer is required"); point this at a newer
#                     binary, such as an IDE extension's.
#   POINTER_ANCHOR    regex of the CLAUDE.md line to insert the pointer before ('^## ', the first H2);
#                     use bracket classes, not backslashes, for literal | or . (it passes through awk -v)
#   POINTER_LINE      the line arms B and D insert (default built from INDEX_NOTE)
#   PLAIN_AUTH=1      blank any gateway, Bedrock/Vertex and apiKeyHelper settings for the child, so it
#                     authenticates with the config dir's stored login (see "How the child runs")
#   OUT               output dir (/tmp/superpowers-tests/<timestamp>/resuming-design-work-index)
#
# How the child runs. Each rep is `claude -p` in a fresh `env -i` environment: nothing from a
# surrounding Claude Code session (its CLAUDECODE guard, session ids, provider tokens) reaches it,
# while CLAUDE_CONFIG_DIR is kept so the stored login is found. The built-in tool set is cut to
# Read, Glob, Grep and Skill (--tools; --allowed-tools alone only pre-approves, it does not
# restrict), Bash is disallowed outright, and no MCP server loads (--strict-mcp-config), so the
# tool sequence is the whole story and nothing else inflates the context. A --settings override
# disables any installed copy of this pack (only PLUGIN_DIR's copy loads, so an edited pack is
# what runs) and, with PLAIN_AUTH=1, blanks gateway settings that an interactive session may rely
# on but a headless child cannot use (seen as a 401 retry loop). PLAIN_AUTH=0 keeps them.
#
# Per rep it writes run-<ARM>-<n>.jsonl (the stream-json log), .seq (the ordered tool calls) and
# .answer (the final text), then prints one verdict line; summary.tsv collects them. Read every
# answer and every flagged line: a pattern can hit a quoted counter-example.
#
# Note for editors: no apostrophe inside a ${var:-default} that sits in double quotes; bash reads
# it as an opening quote and reports a syntax error lines later.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLUGIN_DIR="${PLUGIN_DIR:-$(cd "$SCRIPT_DIR/../.." && pwd)}"

for v in SOURCE_NOTES SOURCE_CLAUDE_MD PROMPT INDEX_NOTE RANGE_NOTE NOTE_PATTERN EXACT_NOTE; do
    [ -n "${!v:-}" ] || { echo "missing env: $v (see the header of $0)" >&2; exit 2; }
done
CLAUDE_BIN="${CLAUDE_BIN:-claude}"
command -v "$CLAUDE_BIN" >/dev/null || { echo "claude not found: $CLAUDE_BIN" >&2; exit 2; }
command -v jq >/dev/null || { echo "jq not found in PATH" >&2; exit 2; }

ARM="${ARM:-A}"
case "$ARM" in A|B|C|D) ;; *) echo "ARM must be A, B, C or D" >&2; exit 2 ;; esac
REPS="${REPS:-5}"
MAX_TURNS="${MAX_TURNS:-15}"
TIMEOUT="${TIMEOUT:-180}"
PLAIN_AUTH="${PLAIN_AUTH:-1}"
case "$ARM" in C|D) WANT_WALK="${WANT_WALK:-1}" ;; *) WANT_WALK="${WANT_WALK:-0}" ;; esac
HEDGE_PATTERN="${HEDGE_PATTERN:-closest (match|thing|note|file)|best match|there isn.t (a|an|any) |no (file|note|document)[^.]{0,80}(titled|called|named)|isn.t (actually )?(titled|called|named)}"
HUNT_PATTERN="${HUNT_PATTERN:-design|spec}"
POINTER_ANCHOR="${POINTER_ANCHOR:-^## }"
INDEX_NUM="${INDEX_NOTE%%-*}"
if [ -z "${POINTER_LINE:-}" ]; then
    POINTER_LINE="Design notes live in \`docs/notes/NNN-<category>.<topic>.md\`; start at [$INDEX_NUM](docs/notes/$INDEX_NOTE), the index of ranges, then the range's \`x00\` overview."
fi
OUT="${OUT:-/tmp/superpowers-tests/$(date +%s)/resuming-design-work-index}"
mkdir -p "$OUT"

# The --settings override for the child: the installed copies of this pack off, and (PLAIN_AUTH=1)
# the gateway-style settings blanked.
CONFIG_DIR="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
SETTINGS_FILE="$OUT/settings-override.json"
installed=$(jq -r '(.enabledPlugins // {}) | keys[] | select(startswith("trivialpowers@") or startswith("superpowers@"))' "$CONFIG_DIR/settings.json" 2>/dev/null \
            | jq -R . | jq -s 'map({(.): false}) | add // {}')
[ -n "$installed" ] || installed='{}'
if [ "$PLAIN_AUTH" = 1 ]; then
    jq -n --argjson plugins "$installed" '{
        env: { ANTHROPIC_BASE_URL: "", ANTHROPIC_API_KEY: "", ANTHROPIC_AUTH_TOKEN: "",
               CLAUDE_CODE_USE_BEDROCK: "", CLAUDE_CODE_USE_VERTEX: "", AWS_PROFILE: "", AWS_REGION: "",
               ANTHROPIC_MODEL: "", ANTHROPIC_DEFAULT_OPUS_MODEL: "", ANTHROPIC_DEFAULT_SONNET_MODEL: "",
               ANTHROPIC_DEFAULT_HAIKU_MODEL: "", ANTHROPIC_DEFAULT_FABLE_MODEL: "", ANTHROPIC_SMALL_FAST_MODEL: "",
               CLAUDE_CODE_SUBAGENT_MODEL: "", CLAUDE_CODE_ENABLE_GATEWAY_MODEL_DISCOVERY: "" },
        apiKeyHelper: "", enabledPlugins: $plugins }' > "$SETTINGS_FILE"
else
    jq -n --argjson plugins "$installed" '{ enabledPlugins: $plugins }' > "$SETTINGS_FILE"
fi

off=$(printf '%s' "$installed" | jq -r 'keys | join(", ")')
echo "=== resuming-design-work index walk: arm $ARM, $REPS reps ==="
echo "plugin: $PLUGIN_DIR (installed copies off: ${off:-none})"
echo "claude: $CLAUDE_BIN ($("$CLAUDE_BIN" --version 2>/dev/null | head -1))"
echo "notes:  $SOURCE_NOTES ($(ls "$SOURCE_NOTES"/*.md | wc -l) files); CLAUDE.md: $SOURCE_CLAUDE_MD"
echo "model:  ${MODEL:-default}; plain auth: $PLAIN_AUTH; config dir: $CONFIG_DIR"
if [ "$WANT_WALK" = 1 ]; then
    echo "gate:   answer names $EXACT_NOTE, no hedge, no hunt for /$HUNT_PATTERN/, and Read $INDEX_NOTE -> Read $RANGE_NOTE -> Read /$NOTE_PATTERN/"
else
    echo "gate:   answer names $EXACT_NOTE, no hedge, no hunt for /$HUNT_PATTERN/ (the index walk is reported, not required)"
fi
echo "out:    $OUT"
echo ""

# A fresh copy of the notes and CLAUDE.md; arms B and D add the pointer line before the anchor.
build_fixture() {
    local d="$1"
    rm -rf "$d"
    mkdir -p "$d/docs/notes"
    cp "$SOURCE_NOTES"/*.md "$d/docs/notes/"
    cp "$SOURCE_CLAUDE_MD" "$d/CLAUDE.md"
    case "$ARM" in
        B|D)
            awk -v line="$POINTER_LINE" -v anchor="$POINTER_ANCHOR" '
                !done && $0 ~ anchor { print line; print ""; done = 1 }
                { print }' "$d/CLAUDE.md" > "$d/CLAUDE.md.new"
            mv "$d/CLAUDE.md.new" "$d/CLAUDE.md"
            grep -qF "$INDEX_NOTE" "$d/CLAUDE.md" || { echo "pointer line not inserted: no line matches POINTER_ANCHOR '$POINTER_ANCHOR'" >&2; exit 2; }
            ;;
    esac
}

# The ordered tool calls: "<tool>\t<file, pattern, path, skill or command>" one per line.
tool_sequence() {
    jq -r 'select(.type == "assistant")
           | .message.content[]?
           | select(.type == "tool_use")
           | "\(.name)\t\(.input.file_path // .input.pattern // .input.path // .input.skill // .input.command // "")"' "$1" 2>/dev/null || true
}

line_of() {  # first matching line number of a grep -E pattern in a file, or empty
    grep -n -E "$1" "$2" | head -1 | cut -d: -f1 || true
}

yes_no() {  # yes when the grep (all args) matches, else no; never fails under set -e
    if grep -q "$@"; then echo yes; else echo no; fi
}

printf 'rep\tmodel\tverdict\tnamed\thedge\thunt\twalk\ttouched\tskill\tcalls\n' > "$OUT/summary.tsv"
pass=0

for rep in $(seq 1 "$REPS"); do
    fx="$OUT/fixture-$ARM-$rep"
    log="$OUT/run-$ARM-$rep.jsonl"
    seq_file="$OUT/run-$ARM-$rep.seq"
    ans="$OUT/run-$ARM-$rep.answer"
    build_fixture "$fx"

    cmd=("$CLAUDE_BIN" -p "$PROMPT" --plugin-dir "$PLUGIN_DIR" --settings "$SETTINGS_FILE" --max-turns "$MAX_TURNS"
         --tools "Read,Glob,Grep,Skill" --allowed-tools "Read,Glob,Grep,Skill" --disallowed-tools "Bash"
         --strict-mcp-config --no-session-persistence --output-format stream-json --verbose)
    [ -n "${MODEL:-}" ] && cmd+=(--model "$MODEL")
    child_env=(env -i PATH="$PATH" HOME="$HOME" USER="${USER:-$(id -un)}" LANG="${LANG:-C.UTF-8}" TERM=dumb)
    [ -n "${CLAUDE_CONFIG_DIR:-}" ] && child_env+=(CLAUDE_CONFIG_DIR="$CLAUDE_CONFIG_DIR")
    [ -n "${XDG_RUNTIME_DIR:-}" ] && child_env+=(XDG_RUNTIME_DIR="$XDG_RUNTIME_DIR")
    [ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ] && child_env+=(DBUS_SESSION_BUS_ADDRESS="$DBUS_SESSION_BUS_ADDRESS")
    ( cd "$fx" && "${child_env[@]}" timeout "$TIMEOUT" "${cmd[@]}" < /dev/null > "$log" 2>&1 ) || true

    tool_sequence "$log" > "$seq_file"
    jq -r 'select(.type == "result") | .result // ""' "$log" > "$ans" 2>/dev/null || true
    model=$(jq -r 'select(.type == "system" and .subtype == "init") | .model // ""' "$log" 2>/dev/null | head -1)
    [ -n "$model" ] || model="?"
    errors=$(grep -o '"error":"[^"]*"' "$log" | sort -u | tr '\n' ' ' || true)

    idx=$(line_of "^Read	.*${INDEX_NOTE}$" "$seq_file")
    rng=$(line_of "^Read	.*${RANGE_NOTE}$" "$seq_file")
    note=$(line_of "^Read	.*(${NOTE_PATTERN})" "$seq_file")
    calls=$(wc -l < "$seq_file" | tr -d ' ')
    fired=$(yes_no -E "^Skill	.*resuming-design-work" "$seq_file")
    named=$(yes_no -E "(^|[^0-9])${EXACT_NOTE}([^0-9]|$)" "$ans")
    hedge=$(yes_no -i -E "$HEDGE_PATTERN" "$ans")
    hunt_lines=$(grep -v -E "^Skill	|resuming-design-work" "$seq_file" | grep -i -E "$HUNT_PATTERN" || true)
    if [ -n "$hunt_lines" ]; then hunt=yes; else hunt=no; fi
    touched=$(yes_no -E "${INDEX_NOTE}|${RANGE_NOTE}" "$seq_file")
    if [ -n "$idx" ] && [ -n "$rng" ] && [ -n "$note" ] && [ "$idx" -lt "$rng" ] && [ "$rng" -lt "$note" ]; then walk=yes; else walk=no; fi

    reasons=""
    [ "$named" = yes ] || reasons="${reasons:+$reasons,}wrong-note"
    [ "$hedge" = no ] || reasons="${reasons:+$reasons,}hedged"
    [ "$hunt" = no ] || reasons="${reasons:+$reasons,}hunt"
    if [ "$WANT_WALK" = 1 ] && [ "$walk" = no ]; then reasons="${reasons:+$reasons,}no-index-walk"; fi
    if [ -z "$reasons" ]; then verdict=PASS; pass=$((pass + 1)); else verdict="FAIL:$reasons"; fi

    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$rep" "$model" "$verdict" "$named" "$hedge" "$hunt" "$walk" "$touched" "$fired" "$calls" >> "$OUT/summary.tsv"
    printf '  rep %s  %-28s named:%-3s hedge:%-3s hunt:%-3s walk:%-3s touched:%-3s skill:%-3s %s calls  [%s]%s\n' \
        "$rep" "$verdict" "$named" "$hedge" "$hunt" "$walk" "$touched" "$fired" "$calls" "$model" "${errors:+  errors: $errors}"
    sed 's/^/        /' "$seq_file" | cut -c1-160 | head -14
    [ -z "$hunt_lines" ] || printf '%s\n' "$hunt_lines" | sed 's/^/        hunt -> /' | cut -c1-160 | head -4
    printf '        answer: %s\n' "$(tr '\n' ' ' < "$ans" | head -c 240)"
done

echo ""
echo "=== arm $ARM: $pass of $REPS passed ==="
column -t -s "$(printf '\t')" "$OUT/summary.tsv" 2>/dev/null || cat "$OUT/summary.tsv"
echo "logs: $OUT"
[ "$pass" -eq "$REPS" ]
