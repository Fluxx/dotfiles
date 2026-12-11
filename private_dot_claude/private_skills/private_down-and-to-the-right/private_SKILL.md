---
name: down-and-to-the-right
description: "For Strava engineers: assesses a service's performance end to end across its GraphQL operations, Thrift endpoints, and HTTP actions using Thanos metrics and Honeycomb traces, confirms causes in the deployed code, and plans fixes ranked by estimated savings to get you #down-and-to-the-right. Trigger on \"down and to the right\", \"assess performance of <service>\", \"find latency improvements in <service>\", \"perf audit for <service>\", \"why is <operation> slow\"."
---

# Down and to the right: service performance assessment

## Overview

Assess one service top to bottom:
1. Scope the service and the deployed code.
2. Inventory every endpoint in Thanos.
3. Pick candidates by **total time**.
4. Find what dominates each one in Honeycomb traces.
5. Confirm it in the deployed code.
6. Plan fixes ranked by estimated savings.
7. Write the findings doc.

This is a conversation with the person running it, who has domain context. Stop at each **Checkpoint** and wait for their answer.

The reference for output quality is the WorkoutsScreen investigation (strava/experimental#636). That investigation found the duplicated ability calculation, the redundant re-fetch by ID, and the activities visibility/tags/polyline costs, all with linked evidence. Every queries.md section named below is in [queries.md](queries.md). The doc structure is in [doc-template.md](doc-template.md).

## Environment

- Repos: the user's local checkout of `<repo>`. If you can't find it, ask where it is. Fall back to `gh` for repos that aren't checked out.
- DB schema and migrations (tables, indexes): `<repo>/db/`, e.g. `stride/db/10_performance_prediction_type.up.sql`. Read them at the deployed SHA.
- Thanos datasource UID: `45d6636f-3835-4521-aac2-d17f8bcfdf6a`.
- Honeycomb: team `strava-82`, env `prod`. Reference board: [k69oS6uBvB8](https://ui.honeycomb.io/strava-82/environments/prod/board/k69oS6uBvB8). queries.md adapts several of its queries.
- Config repo, for `scope.traffic-changes`: the user's local `configuration` checkout, or `gh` against `strava/configuration`.
- MCP: the `strava-internal-mcp` Grafana and Honeycomb tools. If they fail to connect, tell the user to re-auth (`/mcp`) and stop.
- Output: write the doc to a path the user names. Ask for one at step 7.

## Rules

- **Rank candidates by total time** (volume × latency, as s/s).
  - Popular, efficient endpoints stay in. Cutting 100ms from a popular 300ms endpoint can be worth more than fixing a rare 2s one.
  - Shape signals are annotations and never change the ranking: p99/p50, calls per request, spans per trace, and Δ vs baseline.
  - **Rank entry points, not every row.** Rank user-facing entry points: GraphQL operations (from `inv.split-operations`) and HTTP actions. A Thrift op becomes a candidate on its own only if it's internal-only (a consumer, a job, or another service), or if no picked entry point covers it. Otherwise it's analyzed inside the entry point that calls it. That stops nested work from being counted twice.
  - **Growth movers are the user's call.** At Checkpoint 1, also list any endpoint whose total time grew 3x or more against a baseline column. Don't add it yourself; the user decides at Checkpoint 1.
  - **Never rank on projections.** "If X went to 100%" belongs in the finding's text, not in the ranking.
- **Estimate the avoidable share only after trace analysis,** and only from evidence (e.g. "re-fetch of ~330ms on slow requests"). The final plan ranks on that estimate.
- **Take absolute numbers from Thanos, and only shares and ratios from Honeycomb.** Honeycomb is heavily sampled. Label per-operation estimates as such (see the ground rules in queries.md).
- **Back every number with evidence.** Each one gets a PromQL expression or a Honeycomb link. Label anything not yet seen in code `inferred`.
- **Don't add the GraphQL and Thrift totals together.** They overlap.
- **Keep Honeycomb queries scoped to a dataset where possible.** Never run `find_columns` without `dataset_slug`. Never run environment-wide queries with `any.*` filters, because they time out; use `trace.sample-trace-ids` first, then filter on `trace.trace_id in [...]`.
- **Read code; never change it.** No edits to service code, no PRs, and no lint, format, or sbt runs. Don't run `git fetch` or `pull` either: read code at the deployed commit with `git show <sha>:<path>` or `gh api`, or ask the user to fetch. Follow each repo's CLAUDE.md.
- **Report findings first, then the links.** Don't paste raw query output into the conversation.
- **Handle query timeouts.** If a query times out (>300s), halve its time range once and retry. If it still fails, skip it, log it in the progress file, and list it under Open questions. Never fall back to an unscoped or wider query.
- **Write a progress file.** After each flow step, append one line to `/tmp/down-and-to-the-right-<svc>.progress.md`: the step number and name, the result in one line, and any query failures or timeouts. Anyone can then `tail` it to see where a run is.
- **Ask when something is ambiguous** and the answer changes the result (e.g. "does skipping this read lose data X?"). Answer it from the code yourself first if you can.

## Flow

### 1. Scope

1. **Collect inputs:**
   - Service (required).
   - Optional operations or endpoints to focus on (tier-1 requests).
   - Window. Default: the last 24h.
   - Baseline. Default: `offset 7d`. Optionally add an extra baseline, either `offset Nd` or an absolute window such as "the week before the 2026-10-20 rollout". Keep the same window length and time of day as the current window.
2. **Resolve names** with `scope.resolve-labels`: the Thanos `service`, the Thrift `job`(s), whether HTTP actions exist, the Honeycomb dataset and its components, and the repo. These names can differ, so resolve each one separately.
3. **Find the deployed code** with `scope.deployed-sha`.
   - Record the commit(s) deployed during the window, and compare them with the local checkout.
   - If a deploy falls inside the window, show the step change. Offer a window entirely before the deploy or one entirely after it, so the averages don't mix the two.
4. **Check retention.** If a baseline is older than the Honeycomb retention in queries.md (~60 days), plan Thanos-only comparisons for it.

**Checkpoint 0.** In one short message, show:
- the resolved names (Thanos labels, Thrift jobs, Honeycomb dataset and components, repo)
- the deployed commit for each component, and whether the local checkout matches
- any deploy inside the window, with its step change and a proposed window entirely before or after it
- the window and the baselines

Then ask:

> Here's the scope. Is this the right window and service, and should I adjust anything before I query?

Stop and wait for the answer.

### 2. Inventory

1. **Build one table per endpoint type that's present.**
   - Sources: `inv.graphql-root-fields`, `inv.thrift-ops`, `inv.http-actions`.
   - If a type isn't present, say so in one line and move on.
   - Columns: rate | p50 | p90 | p99 | total s/s | share % | error % | Δ rate vs 7d | Δ p99 vs 7d | Δ total vs 7d | the same Δs vs the extra baseline (when given). Compute the baseline columns with `inv.baseline`.
   - For an operation without a Thanos rate (GraphQL operations), estimated rate = its Honeycomb share of op-span COUNT × Thanos `graphql_query_total`. Label it as an estimate.
2. **Split GraphQL by operation.**
   - If `Queries._entities`, or any single root field, holds more than 30% of GraphQL root-field time, run `inv.split-operations`.
   - Show the operations as their own rows: estimated time = Honeycomb share × the Thanos query-level total.
   - Check coverage: the op-span total should be close to the Thanos total.
3. **Label Thrift callers.** Use `inv.thrift-callers` for the top ops, and mark each one user-facing (from which GraphQL operation or HTTP action), internal (consumer or job), or same-service GraphQL.
4. **Cross-check Thrift.** Check the top Thrift ops against `inv.thrift-ops-honeycomb`, and flag any that differ by more than ~20%.

**Checkpoint 1.** Show the top entry points by total time (about 10–15 rows). Mark the internal-only Thrift ops, and add a short "growth movers" list: endpoints whose total time grew 3x or more against a baseline. Then ask:

> Top endpoints by total time are below, plus the fastest growers. Anything known, expected, or off-limits? Anything to add, including any of the growth movers?

Stop and wait for the answer.

### 3. Candidate selection

1. **Pick 3–5 candidate entry points by total time,** plus any internal-only Thrift ops that rank there. Include any the user added at Checkpoint 1, growth movers included, and drop any they ruled out.
2. **Annotate each one with shape signals.**
3. **Give a one-line reason** for each pick, and for each notable skip.

### 4. Trace analysis

Run these for each candidate:
- `trace.child-spans`
- `trace.slow-examples`, for 1–2 traces above p99
- `trace.sample-trace-ids`, then `trace.db-by-entrypoint` on those IDs (plus `trace.spans-per-trace` only if the repeats aren't clear yet)
- `trace.count-vs-latency`, where a count attribute exists

Look for:
- Duplicate downstream calls: calls per request above 1, or the same work in parallel branches.
- Steps that run in sequence but could run in parallel.
- Re-fetches.
- N+1s.
- Expensive SQL.
- Latency that grows with payload or count.
- Fields fetched but not needed, such as polylines or visibility.

If there are more than 2 candidates, you may dispatch one subagent per candidate. Give each one queries.md and the candidate's op span name, and have it return findings with links.

Before Checkpoint 2, run `scope.traffic-changes`. Mirrors, rollouts and percentage bumps in `configuration` often explain rate jumps.

**Checkpoint 2.** Summarize what dominates each candidate (3–5 lines each, with links), plus any traffic changes you found, then ask:

> Here's what dominates each candidate. Is this expected?

Stop and wait for the answer. If the answer contradicts evidence, such as a config commit that explains a change, say so and keep the evidence in the doc.

### 5. Code mapping

1. **Find each finding's call sites** in the service's repo. Also check dependency repos where the cost lives, e.g. the downstream service's thrift interface and server implementation. Check the interfaces for existing options that already cut the cost, such as request `Selection` structs, lighter endpoints, or count endpoints. For expensive SQL, check the table's indexes and column types in the repo's `db/` migrations (see Environment) before calling it a missing index.
2. **Record each one** as file:line at the commit **deployed for the component that runs that code**, from `scope.deployed-sha`. For example, batter-graphql code at the graphql component's commit, and batter-server code at the server's. Read with `git show <sha>:<path>` or `gh api`, not the local HEAD.
   - For dependency repos, run `scope.deployed-sha` on the dependency's dataset too. If you can't resolve a commit for it, say "local checkout, not verified as deployed" next to the reference.
   - If a stale checkout shows something the deployed code doesn't, the finding is refuted for production: say so.
3. **Update the label.** Change `inferred` to `confirmed in code` only when the code shows it, or mark the finding refuted.

### 6. Plan

1. **Rank fixes by estimated saving in s/s:** ms/req saved × the request rate / 1000. Use the Thanos rate when one exists. For GraphQL operations, use the estimated rate from the Inventory step, labeled as an estimate. Where fixes overlap, give a combined saving rather than adding them up. For each fix, note the effort, risk, owner, and what to check before making it.
2. **Write verification queries** that show each fix landed.

**Checkpoint 3.** Ask:

> Before I write this up: any constraints or preferences that change these fixes?

Examples of what to expect: where a cache should live, which windows are fixed, and which team owns a change. Stop and wait for the answer.

### 7. Write the doc

1. **Fill in [doc-template.md](doc-template.md),** including the Summary metrics table. If a baseline was older than retention, include the sentence "Baseline older than Honeycomb retention; trace comparison unavailable."
2. **Save it** to the path the user names.

## Common mistakes

| Mistake | Instead |
|---|---|
| Dropping a popular, low-latency endpoint because "it's already fast" | Keep it. Rank by total time. |
| Reading Honeycomb COUNT and SUM as real volume | Use Thanos for absolute numbers, and Honeycomb for shares and ratios. |
| Leaving `_entities` as one opaque row | Split it by operation with `inv.split-operations` (op spans), and check coverage against Thanos. |
| Splitting by the `x-apollo-operation-name` header | It misses server-to-server callers. Use it only for client attribution, never for shares. |
| Reading code at the local HEAD | Read it at the deployed commit (`scope.deployed-sha`). |
| Averaging across a deploy inside the window | Find it with `scope.deployed-sha`, and offer a window before or after it. |
| Counting both client and server spans as calls | Count client spans per `strava.component` (`trace.child-spans`). The same call made from both components is duplicated work. |
| Ranking a Thrift op and the GraphQL operation that calls it as separate candidates | Rank entry points. Analyze the Thrift op inside its caller. |
| Claiming "this is a re-fetch" from timing alone | Label it `inferred` until the code confirms it. |
| Running all seven steps without stopping | Stop at each of the four checkpoints (0–3) and wait. |
| Running environment-wide `any.*` queries, or `parent.*`/`child.*` queries over more than 1h | Sample trace IDs first (`trace.sample-trace-ids`) and filter on `trace.trace_id in [...]`. Keep relational queries to 1h or less. |
