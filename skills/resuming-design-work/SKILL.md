---
name: resuming-design-work
description: Use when picking up, extending, fixing or asking about work that relates to an earlier design — a feature, component or note built in a previous session — before reading old plans or code.
---
<!-- local: sean — whole skill is a trivialpowers addition -->

# Resuming Design Work

Start from the design doc and follow its links. Never start from an old plan.

| Need | Where it is |
|------|-------------|
| Why, what's covered, what's left | The design doc |
| How to run it, code layout | The component README and the code |
| How it was built | The PR (description and Finish report), and the deleted plan in git: `git show <sha>:<plan path>` — the design records the PR number and SHA |

Follow-ups and lessons learned go into the design, not the next plan. Only
short-lived handover notes go straight into the next plan.
