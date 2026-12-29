---
name: regrouping-notes
description: Use when a numbered note you just added (docs/notes/NNN-topic.md) makes more than ten numbers in a row with no gap, and when asked to group, regroup, renumber or reorganize such notes.
---
<!-- local: sean — whole skill is a trivialpowers addition -->

# Regrouping Notes

A note is found by its number: the hundred is its area, the ten its topic.
More than ten numbers in a row with no gap say neither.

**Unasked, only when you added a note to such a row in this session.** Finish
your work first, and put part 1 at the end of your last message about it. A
long row that you only came across is not yours to raise.

**It takes two messages, with the user's yes between them.** Being asked to
regroup is not that yes: they haven't seen the grouping yet.

## 1. Show the grouping, and stop

Read the index, the overviews, and each note's title and first lines. Look
for open branches and pull requests that add or change notes. Change no file.
Then send:

1. A table with a row for each group: its numbers, its topic, and its notes
   as `old → new` or "stays".
2. What the move touches: how many files mention a number that changes, which
   open branches, and which other repos you know of. When the index is new,
   also the line in the repo's CLAUDE.md or AGENTS.md that will point to it.
3. One question: shall I move them like this?

How to number them:

- A hundred is an area, and its `x00` note is the overview that lists its
  notes. Each topic starts on a multiple of ten.
- A note whose number still fits keeps it.
- A number that a note leaves stays empty for good, so that an old mention
  can't lead to the wrong note.

## 2. After the yes

On a branch of its own, with nothing else in it:

1. Move each note with `git mv`, and change every mention in the repo with
   it: headings, links, file names, and bare numbers in comments, tests and
   messages.
2. Bring the index, `docs/notes/000-notes.md`, and each area's overview up to
   date, and write those that are missing. The index has the areas, a dated
   table of old and new numbers, and how to add a note, with these words in
   it:

   > Give a note the next free number in its topic's ten, never one from the
   > table of old numbers. When your note makes more than ten numbers in a row
   > with no gap, finish your work first. Then show the user how you would
   > regroup the notes, and move none of them before a yes.

3. Check it with a script, not by eye: every link leads to a note, each
   number is used once, each note is listed, and no old number is left
   outside the table.

Then say what you couldn't change: other repos, tickets, open branches.
