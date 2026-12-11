---
name: pr-walkthrough
description: Give a guided, interactive walkthrough of a GitHub pull request from its URL, aimed at understanding the architecture and design of the change and how it moves the affected systems forward, rather than at finding bugs. Use when given a PR URL and asked to walk through it, explain it, tour it, or help understand what it does and why.
---

# Guided pull request walkthrough

Takes a PR URL and walks the user through it as a tour. The goal is
understanding: what the system looked like before, what this PR changes about
its shape, why it was built this way, and what that says about where the system
is heading. Finding bugs is secondary. Note problems when you see them, but
don't let them drive the tour.

The user is a senior engineer. Explain the design reasoning, the boundaries,
and the data and control flow. Don't explain general programming or systems
theory.

## Do not

- Create a local branch for the PR, or reset, stash, or discard anything in the
  user's working trees. The only working-tree change is the detached checkout
  in step 1.
- Approve, comment on, or otherwise write to the PR.
- Dump the whole diff, or walk it file by file in the order GitHub lists it.

## Linking pull requests and issues

Whenever you mention a pull request or issue by number, in any message, link
it: `[#123](https://github.com/<owner>/<repo>/pull/123)`, or `/issues/123` for
an issue. A bare `#123` refers to the PR's own repo. For one in another repo,
write `[<repo>#123](https://github.com/<owner>/<repo>/pull/123)`. This applies
to the PR under review, earlier PRs found in the history, linked issues, and
counterpart PRs in other repos.

## 1. Gather

Parse `owner/repo` and the PR number from the URL. Strava repos are checked out
at `/Users/jpollard/code/Strava/<repo>`, with the directory named after the
GitHub repo (owner `strava`). If the PR's repo is one of them, use that checkout
for history and context. Otherwise, work from `gh` alone and say so.

Gather the following in parallel:

```bash
gh pr view <url> --json title,body,author,state,createdAt,mergedAt,baseRefName,baseRefOid,headRefName,headRefOid,additions,deletions,changedFiles,files,commits,labels,closingIssuesReferences,reviews
gh pr diff <url>
gh api repos/<owner>/<repo>/pulls/<n>/comments --paginate --jq '.[] | {path, line, user: .user.login, body}'
gh pr view <url> --comments --json comments --jq '.comments[] | {author: .author.login, body}'
```

In the local checkout, fetch the remote and both sides of the PR, then check out
the PR head as a detached `HEAD` so the user can browse it in their editor:

```bash
R=/Users/jpollard/code/Strava
git -C "$R/<repo>" status --porcelain           # must be empty
git -C "$R/<repo>" rev-parse --abbrev-ref HEAD  # remember to report back
git -C "$R/<repo>" fetch -q origin
git -C "$R/<repo>" fetch -q origin "refs/pull/<n>/head" <baseRefOid>
git -C "$R/<repo>" checkout -q --detach <headRefOid>
git -C "$R/<repo>" show <baseRefOid>:<path>     # before
```

If the working tree has uncommitted changes, don't check out. Tell the user
what's dirty and ask whether to proceed without the checkout, reading the head
through `git show <headRefOid>:<path>` and linking only to GitHub. In the
opening message, say which branch the repo was on before, so the user can
return with `git -C <repo> switch <branch>`.

If the PR is merged and the base has moved, use the merge-base
(`git merge-base <baseRefOid> <headRefOid>`) as "before". The point is to show
the system the author was changing.

For a large PR (roughly 30+ files or 2k+ changed lines), spawn `Explore` agents
in parallel to map the pre-change architecture of each affected subsystem,
then do the walkthrough yourself.

## 2. Understand before presenting

Before you write anything to the user, work out the following:

- **The system before.** Identify the components the PR touches, what each one
  is responsible for, and how they connect. Read the surrounding code at the
  base, not only the hunks.
- **How this area evolved.** Run
  `git log --oneline -15 <baseRefOid> -- <key paths>` on the central files.
  Skim the earlier PRs that shaped them (`gh pr list --search <sha>` or the
  merge commit messages). Look for an arc that this PR continues, completes,
  or reverses.
- **The stated intent.** Read the PR body, linked issues, and commit messages.
  Then check the code against that intent: the diff can do more, less, or
  something different.
- **The conceptual units.** Group the changes by concept. Typical units are a
  contract or schema change, a new abstraction, the core behavior change,
  wiring and configuration, migration or backfill. One file can belong to
  several units, and one unit can span many files.
- **Test coverage per unit.** For each unit, find the tests that exercise it:
  tests added or changed in the diff, and existing tests outside the diff that
  already cover the touched code (search the head for the changed symbols,
  endpoints, or files). Read them and note which behaviors and paths they
  assert, and which are left untested, such as error paths, edge cases,
  concurrency, migrations, or the cross-repo contract. A test that runs the
  code without asserting on the changed behavior doesn't count as coverage.
- **Cross-repo reach.** Many Strava services are separate repos that share
  contracts (RPC/Thrift/protobuf schemas, event payloads, HTTP APIs, shared
  libraries). Check the repo's `CLAUDE.md`, `README`, and service/schema
  definitions to identify the counterparts a change reaches. When the PR
  changes a published contract — a Thrift/protobuf interface, an event payload,
  an HTTP endpoint, or a shared library's public surface — trace it to the
  producers and consumers on the other side. Read the counterpart code at its
  default branch and note whether it already matches, needs a follow-up, or has
  a linked PR.

## 3. Open with the overview and itinerary

Start with one message containing:

1. **One-paragraph summary.** Describe what changes about the system, not what
   files changed.
2. **Before → after.** Give a compact picture of the relevant architecture on
   each side. When components or flows move, use a short ASCII diagram. Mark
   what is new, removed, or rerouted.
3. **Why now.** Describe the motivation and where this sits in the history
   from step 2.
4. **The itinerary.** List the numbered stops in tour order, each with a
   one-line description, its rough size, and a coverage marker: tested,
   partially tested, or untested.

Order the stops so each one builds on the last. The usual order is
contracts, types, and data shapes first, then the core logic that uses them,
then the edges (wiring, config, migrations). Tests belong to the stop whose
behavior they cover, not to a stop of their own; give them a separate stop
only for changes to test infrastructure (harnesses, fixtures, helpers). If a
different order tells the story better, use it, for example following a
request from its entry point inward.

Then stop and ask whether to go through the stops in order, jump to one, go
deeper on the overview, or have the whole walkthrough built up front as a
shareable page (see "Building the page" below).

### Building the page

If the user asks for the page, at this point or any later one, build it in one
pass from the step 2 analysis instead of pausing between stops. It contains
the overview and itinerary, every stop with the full step 4 content, and the
step 5 wrap-up. Publish it with the Artifact tool, following that tool's setup
steps, and draw the before → after architecture and any moved flows as real
diagrams rather than ASCII. Link code to GitHub permalinks only, since local
editor links don't resolve from a hosted page.

Share the link, then offer to continue the tour interactively or take
questions, referring to the page's stops by number. If the discussion changes
or corrects something on the page, update the page in place.

## 4. Walk the stops one at a time

For each stop:

- **What changed.** Show the key excerpts, a few lines at a time, with
  before/after where that helps. Give every code reference two links: a GitHub
  permalink at the exact SHA and a local editor link, relative to the
  workspace root, to the checked-out file, like
  `[<path>:10-24](<repo>/<path>#L10-L24) ([GitHub](https://github.com/<owner>/<repo>/blob/<headRefOid>/<path>#L10-L24))`.
  The local file matches only the head side, so code from the base gets the
  GitHub permalink at `<baseRefOid>` alone. Code outside the diff gets both
  links too, since it's read at the head.
- **Why it's shaped this way.** Cover the design decision, the constraint it
  answers, and the invariant it keeps or introduces. Mark the line between
  what the PR or code says outright and what you're inferring.
- **Alternatives and trade-offs.** Name the obvious other approach and what
  this one gains or gives up. Skip this when there's no real alternative.
- **How it connects.** Say how this stop relates to the previous and next
  stops and to code outside the diff that depends on it.
- **Test coverage.** Always include this, even when the answer is "none".
  Name the tests that cover this stop, with both links, and say whether each
  is new, changed, or pre-existing. Say what they pin down, reading them as a
  specification of the intended behavior. Then call out what isn't covered,
  and for each gap say what could break unnoticed. If nothing tests this stop,
  say so plainly and note whether that's reasonable (pure wiring, a rename) or
  a real gap.
- **Review discussion.** If reviewers debated this part, summarize the
  disagreement and how it was resolved.

Pause after each stop for questions. When the user asks a question, answer it
from the code and dig into files outside the diff as needed, then go back to
the itinerary. Merge trivial stops (renames, mechanical updates) into one line
rather than giving each its own stop.

If the code is in a language the user's instructions single out as less
familiar, add extra explanation of that language's idioms here, alongside the
design discussion.

## 5. Wrap up

After the last stop, or when the user asks to finish:

- **What changed architecturally.** In a few bullets, describe how the
  system's shape, boundaries, or contracts are different now.
- **The trajectory.** Say what this PR suggests about where the system is
  heading. Name follow-ups it enables or implies, TODOs it leaves, and
  migrations still in progress (for example, a schema or protocol migration, or
  moving a flow onto a new service or library).
- **Cross-repo status.** For each counterpart repo, say whether it is aligned,
  needs a follow-up, or has a linked PR.
- **Coverage summary.** List the stops that are untested or partially tested,
  with the most consequential gaps first. Skip this if every stop is covered.
- **Concerns noticed along the way.** Keep this short and separate: possible
  bugs and risky assumptions. Give each one both links. Say
  "none" if there are none, and don't invent any to fill the section.
- **Open questions.** List anything you couldn't determine from the code or
  the discussion and that would be worth asking the author.

If the page hasn't been built yet, offer it in one line. Don't build it unless
the user asks.
