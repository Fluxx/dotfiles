---
name: scala-pr-review
description: Review a Scala GitHub pull request against the user's own list of conventions, idioms, and recurring gotchas in references/conventions.md. Reports findings in the session, then offers to post them as inline PR comments. Use when asked to review a Scala PR, check a PR against conventions, or do a Scala convention or idiom review. Takes a PR URL or number, or defaults to the open PR for the current branch.
---

# Scala pull request convention review

Reviews a Scala PR against a fixed, user-maintained list of conventions in
`references/conventions.md`. That file is the specification. This file is only
the procedure.

The goal is not general bug hunting. Use `/code-review` for that. This skill
answers one question per convention: does the changed code follow it?

The user is a senior Scala engineer. State findings plainly. Do not explain
Scala or functional programming theory.

## Scope rules

- **Only the changed code.** Report a finding when the diff adds or modifies
  the offending line. Pre-existing violations in untouched lines are out of
  scope, except when a convention entry says otherwise, or when the diff makes
  an existing violation materially worse. Mark those separately as
  pre-existing.
- **Only the listed conventions.** Do not invent rules, and do not report
  general style opinions. The one exception: a clear correctness bug you find
  on the way. Put those in a separate "Outside the convention list" section,
  capped at the few that matter.
- **Scala files.** `.scala` and `.sbt`. Skip other languages unless a
  convention entry targets them (for example a GraphQL schema or Thrift IDL
  paired with Scala code).
- **No writes without consent.** Do not approve, comment on, or push to the PR
  until the user asks in step 5.

## Linking

Whenever you mention a pull request or issue by number, link it:
`[#123](https://github.com/<owner>/<repo>/pull/123)`, or `/issues/123` for an
issue.

## 1. Resolve the target

With a PR URL or number, use it. With no argument, find the open PR for the
current branch:

```bash
gh pr view --json number,url,headRefOid
```

If the branch has no PR, say so and stop. Offer to review the branch diff
against the merge base instead, and do that only if the user agrees.

Parse `owner/repo` and the PR number. Strava repos are checked out at
`/Users/jpollard/code/Strava/<repo>`, named after the GitHub repo (owner
`strava`). Use that checkout when it matches. Otherwise work from `gh` alone
and say so.

## 2. Gather

Run these in parallel:

```bash
gh pr view <target> --json title,body,author,state,baseRefName,baseRefOid,headRefName,headRefOid,additions,deletions,changedFiles,files
gh pr diff <target>
gh api repos/<owner>/<repo>/pulls/<n>/comments --paginate --jq '.[] | {path, line, user: .user.login, body}'
```

Read `references/conventions.md` in full before reading the diff. Reading the
diff first biases the review toward what you happen to notice.

In the local checkout, fetch both sides without changing the working tree:

```bash
R=/Users/jpollard/code/Strava
git -C "$R/<repo>" fetch -q origin "refs/pull/<n>/head" <baseRefOid>
git -C "$R/<repo>" show <headRefOid>:<path>   # after, full file
git -C "$R/<repo>" show <baseRefOid>:<path>   # before, full file
```

Never check out, reset, stash, or discard anything. Read file contents through
`git show` so the user's working tree stays untouched.

Read the **full changed files at the head**, not only the hunks. Most
convention violations are only visible with the surrounding code: the enclosing
type, the implicit scope, the execution context, the error channel in use.

Skim the existing review comments. Do not re-report what a reviewer already
raised; note it as already raised instead.

## 3. Check each convention

Work through `references/conventions.md` entry by entry, in file order. For
each entry:

1. Use its **Detect** notes to find the candidate sites. Where the entry gives
   a grep pattern, run it against the changed files. Grep finds candidates; it
   does not decide. Read each hit in context.
2. For each candidate, decide: violation, compliant, or not applicable.
3. For each violation, write down the file, the line at the head SHA, the
   offending code, and the concrete consequence.

Check every entry, including ones that look irrelevant to the diff. Record the
entries you checked so step 4 can report coverage.

For a large PR (roughly 30+ changed Scala files), split the work by convention
category across parallel `Explore` agents, giving each agent the exact entries
it owns and the file list, then verify and rank the findings yourself. Do not
delegate the ranking.

### Verify before reporting

Every finding must survive this pass. Drop it if it does not:

- **Is it real?** Read the code again at the head. Confirm the construct is
  what you think it is, including implicits, extension methods, and type
  aliases that change the meaning of the line.
- **Does the convention actually apply here?** Check the entry's "Applies to"
  and any stated exceptions.
- **Is it in the diff?** Confirm the line is added or modified, not context.
- **Can you name the consequence?** State the failure or cost in one concrete
  sentence. If you cannot, it is a style preference, not a finding. Drop it.

A finding you are not sure about is worse than a finding you leave out. The
user acts on this review without re-deriving it.

## 4. Report

One message. Findings grouped by severity, most severe first. Within a
severity, group by convention so repeated violations of one rule read as one
theme.

Open with two lines: the PR title with its link, and a one-line verdict
(for example "3 blockers, 5 should-fix, 2 nits across 7 of 24 changed Scala
files").

For each finding:

- **Heading.** `<severity> · <convention id>: <short title>` and the location
  as a GitHub permalink at the head SHA:
  `[<path>:42](https://github.com/<owner>/<repo>/blob/<headRefOid>/<path>#L42)`.
  Do not link to the local checkout. Step 2 leaves the working tree on whatever
  branch it was on, so a local link points at different content, or at nothing
  for a file the PR adds.
- **The code.** The offending lines, numbered, trimmed to what matters.
- **The problem.** One or two sentences. Name the consequence, not the rule.
- **The fix.** The corrected Scala. Keep it to the changed lines. Omit this
  when the fix is a deletion or is obvious from the problem statement.

When one convention is violated in many places, show the clearest instance in
full and list the rest as `<path>:<line>` one per line.

Close with:

- **Clean conventions.** One line naming the entries that applied to this diff
  and were followed. This tells the user the rule was checked, not skipped.
- **Not applicable.** One line with the entry ids that had no candidate sites.
- **Outside the convention list.** Correctness bugs noticed on the way, or
  "none".
- **Already raised by reviewers.** Findings a reviewer already made, or omit
  the section.

## 5. Offer to post

After the report, ask in one line whether to post the findings as inline review
comments on the PR, all of them or a chosen subset. Do nothing until the user
answers.

When the user says yes, post one pending review containing the chosen findings
as inline comments, as `COMMENT`, never `APPROVE` or `REQUEST_CHANGES`:

```bash
gh api repos/<owner>/<repo>/pulls/<n>/reviews \
  --method POST \
  --input - <<'JSON'
{
  "commit_id": "<headRefOid>",
  "event": "COMMENT",
  "comments": [
    {"path": "<path>", "line": 42, "side": "RIGHT", "body": "<body>"}
  ]
}
JSON
```

Each comment body is the convention id and title, the problem in one or two
sentences, and a ```suggestion``` block when the fix is a direct line
replacement. Keep the summary body empty or one line; the detail belongs on
the lines. Report the review URL when it is posted.

## Maintaining the convention list

When the user gives a new convention, gotcha, or correction during a review,
add it to `references/conventions.md` using the template at the top of that
file. Assign the next free id in its category. Ask for a bad and a good
example if the user does not give one. Do not edit this procedure file for
that.
