---
name: resuming-design-work
description: Use when picking up, extending, fixing or asking about work that relates to an earlier design — a feature, component or note built in a previous session — and when asked where the design note, spec or design doc for a topic is, before reading old plans or code or searching the repo for the topic.
---
<!-- local: sean — whole skill is a trivialpowers addition -->

# Resuming Design Work

Start from the design doc and follow its links. Never start from an old plan.

**Finding the design doc.** Open `docs/notes/100-notes.md`, or the index
note the repo's CLAUDE.md names. If it exists, the repo keeps numbered
notes: the index says what each range of hundreds covers, the range's
`x00` overview says which of its notes is the design for the topic, and
that note is the design doc — read them in that order. Without an index
note, the design is where the repo's CLAUDE.md says, else in
`docs/superpowers/specs/`.

| Need | Where it is |
|------|-------------|
| Why, what's covered, what's left | The design doc |
| How to run it, code layout | The component README and the code |
| How it was built | The PR (description and Finish report), and the deleted plan in git: `git show <sha>:<plan path>` — the design records the PR number and SHA |

Follow-ups and lessons learned go into the design, not the next plan. Only
short-lived handover notes go straight into the next plan.
