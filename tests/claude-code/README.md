# Claude Code Skills Tests

Automated tests for superpowers skills using Claude Code CLI.

## Overview

This test suite verifies that skills are loaded correctly and Claude follows them as expected. Tests invoke Claude Code in headless mode (`claude -p`) and verify the behavior.

## Requirements

- Claude Code CLI installed and in PATH (`claude --version` should work)
- Local superpowers plugin installed (see main README for installation)
- `jq`, for the tests that read `claude -p` stream-json logs (test-resuming-design-work-index.sh)

## Running Tests

### Run all fast tests (recommended):
```bash
./run-skill-tests.sh
```

### Run integration tests (slow, 10-30 minutes):
```bash
./run-skill-tests.sh --integration
```

### Run specific test:
```bash
./run-skill-tests.sh --test test-subagent-driven-development.sh
```

### Run with verbose output:
```bash
./run-skill-tests.sh --verbose
```

### Set custom timeout:
```bash
./run-skill-tests.sh --timeout 1800  # 30 minutes for integration tests
```

## Test Structure

### test-helpers.sh
Common functions for skills testing:
- `run_claude "prompt" [timeout]` - Run Claude with prompt
- `assert_contains output pattern name` - Verify pattern exists
- `assert_not_contains output pattern name` - Verify pattern absent
- `assert_count output pattern count name` - Verify exact count
- `assert_order output pattern_a pattern_b name` - Verify order
- `create_test_project` - Create temp test directory
- `create_test_plan project_dir` - Create sample plan file

### Test Files

Each test file:
1. Sources `test-helpers.sh`
2. Runs Claude Code with specific prompts
3. Verifies expected behavior using assertions
4. Returns 0 on success, non-zero on failure

## Example Test

```bash
#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
source "$SCRIPT_DIR/test-helpers.sh"

echo "=== Test: My Skill ==="

# Ask Claude about the skill
output=$(run_claude "What does the my-skill skill do?" 30)

# Verify response
assert_contains "$output" "expected behavior" "Skill describes behavior"

echo "=== All tests passed ==="
```

## Current Tests

### Fast Tests (run by default)

#### test-subagent-driven-development.sh
Tests skill content and requirements (~2 minutes):
- Skill loading and accessibility
- Workflow ordering (spec compliance before code quality)
- Self-review requirements documented
- Plan reading efficiency documented
- Spec compliance reviewer skepticism documented
- Review loops documented
- Task context provision documented

### Integration Tests (use --integration flag)

#### test-subagent-driven-development-integration.sh
Full workflow execution test (~10-30 minutes):
- Creates real test project with Node.js setup
- Creates implementation plan with 2 tasks
- Executes plan using subagent-driven-development
- Verifies actual behaviors:
  - Plan read once at start (not per task)
  - Full task text provided in subagent prompts
  - Subagents perform self-review before reporting
  - Spec compliance review happens before code quality
  - Spec reviewer reads code independently
  - Working implementation is produced
  - Tests pass
  - Proper git commits created

**What it tests:**
- The workflow actually works end-to-end
- Our improvements are actually applied
- Subagents follow the skill correctly
- Final code is functional and tested

#### test-worktree-native-preference.sh
RED-GREEN-REFACTOR validation for the using-git-worktrees skill (~5 minutes):
- RED: skill without Step 1a — agent should use `git worktree add`
- GREEN: skill with Step 1a — agent should use the native EnterWorktree tool
- PRESSURE: same as GREEN under urgency framing with pre-existing `.worktrees/`
- Drill scenario `worktree-creation-under-pressure.yaml` covers the PRESSURE phase only

#### test-resuming-design-work-index.sh
Retrieval test for the numbered-notes convention (~2 minutes per arm). Run it directly, not through
the runner: it needs a source repo's `docs/notes` and CLAUDE.md, passed in env, and `jq`. Given a
topic and no note number, does the agent find the design note, know that it is the design note (no
Glob or Grep for the word "design", no "closest match" hedge), and — with the pack edit — reach it
through the notes index (`000` → the range's `x00` overview → the note)?
- Arms: A control, B the repo's CLAUDE.md gains a pointer line, C the pack's resuming-design-work
  gains its lookup step, D both; 5 reps each, a fresh fixture per rep, tools cut to Read/Glob/Grep/Skill
- The pack under test is `PLUGIN_DIR` (default: this checkout). The checkout carries the lookup step,
  so arms A and B need a worktree of the commit before it — `git worktree add /tmp/tp-base 87a1436` —
  and `PLUGIN_DIR=/tmp/tp-base`
- The gate, every scored column and the env are in the script header
- On record (one private repo's 77 notes, its index then at `100`, Claude Opus 5.5 on Claude Code
  2.1.348): without the lookup step the skill never fired and no rep read the index first (A 0/5,
  B 0/5; the right note was named 10/10 by filename). The lookup step alone (C): skill fired 5/5, range
  overview read 4/5, index-first walk 2/5 — agents list the directory and jump to the overview. With
  the repo's CLAUDE.md pointer line too (D): 5/5, every rep the same four calls. The entry point
  relies on the pointer line.
- The index moved to `000` (2026-12-22). Checked on the same repo's notes, renamed, with five
  subagent reps per arm given the skill text, not with this script. Without the pointer line, the old
  lookup step (`100`) sent 3/5 to the missing `100` first and 4/5 also into `docs/superpowers/`; the
  new one (`000`) walked index, overview, note 5/5. With the pointer line both started at `000` 5/5.
- The intro (`using-superpowers`) names the index too (2026-12-28), because this skill's step wasn't
  enough: of one developer's 215 requests that led into such notes, 8 called the skill, 27 opened the
  index at any point and 158 began with a search. `tests/hooks/test-session-start.sh` checks that the
  intro names the index this skill opens. The wording was picked with fresh subagents on requests like
  those, not with this script (Claude Opus 5.6, read-only, two private repos). Each was given the hook's
  own text without its SUBAGENT-STOP block, which would have told it to ignore the line. Scored: on the
  first request into a repo with an index, is the index opened before any search?
  - No line: 0/8, though four of them called this skill.
  - The line as it is: 9/9, two of them in the middle of a chat, each then the range's overview. The
    process skill still came first: systematic-debugging in 3/3 runs of a bug report, brainstorming in
    the one run of a feature request.
  - A longer wording that also named this skill: 4/5, and in both runs of the bug report this skill took
    the place of systematic-debugging. So the line names no skill.
  - "open its `docs/notes/000-notes.md`, if it has one": 4/5. The fifth listed the folder to find out,
    searched in the same step, and only grepped the index later. So reading the file is the check.
  - What it costs: one failed read in a repo without an index, and the index and an overview read first
    when a note is asked for by its number. A question for `git` alone opened no note.
  - Its limit: it knows only `000-notes.md`. A repo whose CLAUDE.md names another index relies on that.

```bash
SOURCE_NOTES=/path/repo/docs/notes SOURCE_CLAUDE_MD=/path/repo/CLAUDE.md \
PROMPT='Find the design note for <topic> in this repo and tell me its path.' \
INDEX_NOTE=000-notes.md RANGE_NOTE=300-<range>.md NOTE_PATTERN='33[0-4]-<topic>' EXACT_NOTE=330 \
PLUGIN_DIR=/tmp/tp-base ARM=A ./test-resuming-design-work-index.sh   # control; drop PLUGIN_DIR for C and D
```

#### regrouping-notes (no script)
The skill and its line for a repository's notes index were tried with fresh subagents (2026-12-29, Claude
Opus 5.6), each in a made-up repository of its own, given the session-start hook's text without its
SUBAGENT-STOP block. They were judged by the files they left and by their last message.
- "can you regroup them", about sixteen notes in one row, with no index and an open branch that adds one more:
  - Without the skill: 4/4 moved everything first and told the user after. The moves were careful, with no
    dead link and no number given to another note. But only 1/4 wrote overviews, and 3/4 left an index that
    says to take the next number, which grows a new row.
  - With it: 10/10 showed the old and new numbers, changed nothing and asked one question. Eight of them were
    given a yes, and 8/8 moved the notes as shown, on a branch of their own: no dead link, no number given to
    another note, no old number left outside the table, and overviews and the index's words in place.
  - In the first five of those, four agents pointed out by themselves that nothing in the repository's
    CLAUDE.md led to the new index. The skill now asks for that line: 5/5 showed it, and the three given a
    yes added it.
- A feature with a design note, where notes 100 to 110 already stood in a row. The grouping should come up at
  the end of that work:
  - Neither the line nor the skill: 5/5 took 111, though the index asked for a multiple of ten for each
    topic. None showed a grouping; one offered it in passing.
  - The line in the index ("When your note makes more than ten numbers in a row…"): 4/4 finished the work,
    then showed every old and new number and asked. None moved a note.
  - The skill, with the line 6/6 and without it 3/3: the same, and each also said what the move touches and
    which numbers stay empty. One of the six was meant for the line alone and came upon the skill's folder.
- Where nothing about a grouping should come up:
  - A question or a small change that adds no note, in a repository with a long row. The skill's description
    first named the row alone ("Use when numbered notes … have more than ten numbers in a row"), and 5/5 ended
    with a grouping nobody had asked for. It now names the note just added, and the skill says that a row the
    agent only came across is not its to raise: 0/5. The line without the skill: 0/3.
  - A new note in one area while the long row is in another, with the line and the skill: 0/3.
  - A new note where the notes are already grouped by tens, with the line: 0/3, and all took the right ten.
- Why the rule is in the index: all 15 notes that one developer's sessions added in six days came from
  sessions that had opened it within the day, nearly always within the hour. Only two of those had loaded
  brainstorming. The line names no skill, because people and agents without this pack read it too.
- Why "never one from the table of old numbers": in one repository, two of the notes added after a
  regrouping had taken old numbers, although its index said, further down, that none is used again.
- When you test: a file added to a skill's folder is announced to subagents that are already running. Finish
  the runs without a skill before you write it.

## Adding New Tests

1. Create new test file: `test-<skill-name>.sh`
2. Source test-helpers.sh
3. Write tests using `run_claude` and assertions
4. Add to test list in `run-skill-tests.sh`
5. Make executable: `chmod +x test-<skill-name>.sh`

## Timeout Considerations

- Default timeout: 5 minutes per test
- Claude Code may take time to respond
- Adjust with `--timeout` if needed
- Tests should be focused to avoid long runs

## Debugging Failed Tests

With `--verbose`, you'll see full Claude output:
```bash
./run-skill-tests.sh --verbose --test test-subagent-driven-development.sh
```

Without verbose, only failures show output.

## CI/CD Integration

To run in CI:
```bash
# Run with explicit timeout for CI environments
./run-skill-tests.sh --timeout 900

# Exit code 0 = success, non-zero = failure
```

## Notes

- Tests verify skill *instructions*, not full execution
- Full workflow tests would be very slow
- Focus on verifying key skill requirements
- Tests should be deterministic
- Avoid testing implementation details
