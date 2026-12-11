# Query cookbook

Placeholders:
- `<svc>`: the Thanos `service` label, which is usually the Honeycomb `service.name`.
- `<job>`: the Thrift job, e.g. `/batter/server/prod`.
- `<dataset>`: the Honeycomb dataset.
- `<window>`: the PromQL range, e.g. `24h`.
- `<offset>`: e.g. `7d`.
- `<op span>`: the GraphQL operation span name, e.g. `query GetWorkoutsScreenQuery__batter__0`.
- `<sha>`: the deployed commit.

Datasource UIDs, the Honeycomb team and env, and repo paths: see the Environment section in SKILL.md. `<repos>` below means the repo root from that section.

This file holds query shapes and label facts only. It deliberately has **no result values**: numbers from earlier runs bias new ones. Work everything out fresh.

## Ground rules

- **Thanos is the source of truth for volume and total time.** Honeycomb is sampled about 500–1500x, and its COUNT and SUM are weighted estimates.
  - Unfiltered, Honeycomb totals track Thanos closely, for both GraphQL server spans and Thrift server spans.
  - Any **filter** that drops part of the traffic (a header that only some callers send, for example) skews shares. Before trusting a filtered split, check its total against Thanos.
  - Use Honeycomb for **shares, ratios and structure**: an operation's share of time, calls per request, child-span breakdowns, latency by bucket and the shape of a trace.
  - To estimate an operation's absolute time, multiply its Honeycomb share by the Thanos total, and label the result as an estimate.
- **Use total time as the ranking metric.**
  - Thanos: `rate(*_sum[<window>])` is in ms of busy time per second. Divide by 1000 to get s/s.
  - Honeycomb: `SUM(duration_ms) / (window_seconds * 1000)`.
- **Don't add the GraphQL and Thrift totals together.** Thrift handler time nests across services, and a GraphQL subgraph's time includes the Thrift calls it makes. This matters most for a service whose GraphQL component calls its own Thrift server, as batter's does.
- **In formula queries, the TOTAL and OTHER rows only hold valid sums.** Their `avg_ms`, `p99_ms` and other ratio values are meaningless.
- **Honeycomb retention is about 60 days** (checked 2026-11-07). A baseline older than that is Thanos-only.
- **Honeycomb queries time out at 300s. Keep them small:**
  - Use `dataset_slug` whenever you can.
  - Never run environment-wide queries with `any.*` filters. They time out even over 6h. Use `trace.sample-trace-ids`, then filter on `trace.trace_id in [...]`.
  - `parent.*` and `child.*` relational filters or breakdowns time out over 2h or more, even on a single dataset. Keep them to **1h or less**, and never combine `any.*` with `parent.*` in one query.
  - Never call `find_columns` without `dataset_slug`.
- **A missing series means zero.** For example, `graphql_field_error_total` has no series for a field that has had no errors.
- **Use slices inside the window.** When a query says `from: "-1h"` or "1h or less", that means a 1h slice **inside the analysis window**. If the window ends now, `from: "-1h"` works. For a historical window, pass absolute `from` and `to` values. Prefer the window's peak hour, from the Thanos range query in `scope.deployed-sha` step 3.
- **Leave markers on.** Keep `include_markers` at its default (true) for inventory and window-level queries, so you can see deploys inside the window.

## Scope

### scope.resolve-labels

Resolve each name separately: they can differ between Thanos, Honeycomb and the repo. Then confirm them with the user.

- **Check what each service serves.** Label-value lookups merge results across every series the filter matches, so they don't tell you which service has which component. Use rates instead:
  ```
  sum by (service, component) (rate(graphql_latency_ms_count{service="<svc>",env="prod"}[1h]))
  sum by (job) (rate(thrift_latency_ms_count{job=~"/<svc>/.*prod"}[1h]))
  ```
- **HTTP (the Rails monolith, `active`):** the `http:req_duration_seconds_sum:sum_rate5m` recording rule, by `controller, action`.
- **Honeycomb dataset:** run a COUNT on `dataset_slug=<svc>` with `from: "-1h"`. It should come back non-zero.
  - If it's zero or errors, run an environment-wide COUNT filtered on `service.name = <svc>`, broken down by `dataset`, with `from: "-1h"`. That finds the dataset holding the service's spans. Still nothing: ask the user.
- **Components in one dataset:** a service's components can share both `service.name` and the dataset. Check with a COUNT on `<dataset>`, broken down by `strava.component` and `span.kind`, with `from: "-1h"`. batter-graphql and batter-server, for example, are both `service.name=batter`.
- **Repo:** `ls <repos>/<svc>`.

Label examples (2026-11-07):
- batter: `service=batter`, `job=/batter/server/prod`, `component=graphql`, dataset `batter`.
- activities: `job=/activities/server/prod` plus GraphQL.
- stride: `job=/stride/server/prod` plus GraphQL.

### scope.deployed-sha

Code findings must be read at the commit that was **deployed during the window**, not at the local checkout.

1. **Find the deployed commit(s) per component.** Run a COUNT on `<dataset>` across the window, broken down by `strava.git.commit` and `strava.component`, with `granularity` at about 1h. Components can run different commits. Record one commit per component. Several commits for one component within the window means a deploy happened inside it.
2. **Compare with the local repo.** Run `git -C <repo> rev-parse --short HEAD`. If it doesn't match a deployed commit, don't fetch: that's a repo write. Instead:
   - check whether the commit exists locally with `git -C <repo> cat-file -e <sha>`, and if so read files with `git -C <repo> show <sha>:<path>`; or
   - read them through `gh api repos/strava/<repo>/contents/<path>?ref=<sha>`; or
   - ask the user to fetch.
3. **Find step changes from deploys.** Check average latency in 1h buckets. Use Thrift when the service has it; for GraphQL, use `graphql_latency_ms_sum / graphql_latency_ms_count` the same way.
   ```
   sum by (op) (rate(thrift_latency_ms_sum{job="<job>"}[1h])) / sum by (op) (rate(thrift_latency_ms_count{job="<job>"}[1h]))
   ```
   Run it as a range query over the window with `stepSeconds=3600`.
4. **Narrow the window if needed.** If a deploy falls inside the window, tell the user. Offer either a window entirely before the deploy or one entirely after it, so nothing gets averaged across the change.

### scope.traffic-changes

Before Checkpoint 2, look for deliberate traffic changes:
- Run `git -C <config repo from SKILL.md Environment> log --since=<window start - 7d> --oneline -- '*<svc>*'`.
- Also search the log for mirror, rollout or percentage changes that mention callers of `<svc>`.

Mirrors, rollouts and percentage bumps explain sudden rate changes, and they belong in the doc.

## Inventory (Thanos)

Run each query twice: once as is, and once with `offset <offset>` added inside every range selector. For an absolute baseline, set the instant query's `endTime` to the end of the baseline, and keep the same `<window>`.

### inv.graphql-root-fields

```
# total time, s/s
sum by (name) (rate(graphql_field_latency_ms_sum{service="<svc>",env="prod",component="graphql",name=~"(Queries|Mutations)\\..*"}[<window>])) / 1000
# rate
sum by (name) (rate(graphql_field_resolve_total{service="<svc>",env="prod",component="graphql",name=~"(Queries|Mutations)\\..*"}[<window>]))
# p50 / p90 / p99
histogram_quantile(0.99, sum by (le, name) (rate(graphql_field_latency_ms_bucket{service="<svc>",env="prod",component="graphql",name=~"(Queries|Mutations)\\..*"}[<window>])))
# errors
sum by (name) (rate(graphql_field_error_total{service="<svc>",env="prod",component="graphql",name=~"(Queries|Mutations)\\..*"}[<window>]))
# service-level query total (the denominator for shares and estimates)
sum(rate(graphql_latency_ms_sum{service="<svc>",env="prod",component="graphql"}[<window>])) / 1000
sum(rate(graphql_query_total{service="<svc>",env="prod",component="graphql"}[<window>]))
```

Root-field sums overlap and don't add up to the query-level total, so use the query-level total as the service's GraphQL total. A federated subgraph's root fields are usually dominated by `Queries._entities`. If any single root field holds more than 30% of root-field time, run `inv.split-operations`.

### inv.thrift-ops

Run one set per resolved `/prod` job, or use `job=~"<job1>|<job2>"` and add `job` to every `by (...)`, so each component gets its own rows.

```
sum by (op) (rate(thrift_latency_ms_sum{job="<job>"}[<window>])) / 1000          # total s/s
sum by (op) (rate(thrift_latency_ms_count{job="<job>"}[<window>]))                # rps
histogram_quantile(0.5,  sum by (le, op) (rate(thrift_latency_ms_bucket{job="<job>"}[<window>])))
histogram_quantile(0.9,  sum by (le, op) (rate(thrift_latency_ms_bucket{job="<job>"}[<window>])))
histogram_quantile(0.99, sum by (le, op) (rate(thrift_latency_ms_bucket{job="<job>"}[<window>])))
sum by (op) (rate(thrift_errors_total{job="<job>"}[<window>]))
```

Compute every column for each op in the top 15 by total time, then label each one's callers with `inv.thrift-callers`.

### inv.thrift-callers

For each top Thrift op, find who calls it. That separates user-facing paths from internal ones, such as a service's own GraphQL component, Kafka consumers or batch jobs.

- **Query:** run on `dataset_slug=<dataset>` with `span.kind = server` and `rpc.method = <op>`. Break down by `parent.service.name`, `parent.name` and `root.name`, and calculate COUNT over a 1h slice inside the window. `parent.*` queries time out over longer ranges.
- **If the parent is the same service's GraphQL component,** pull trace IDs and look up `http.request.header.x-apollo-operation-name`, or the op span `name`, on those traces to find the GraphQL operation behind the call.

### inv.http-actions

```
topk(25, sum by (controller, action) (avg_over_time(http:req_duration_seconds_sum:sum_rate5m[<window>])))     # total s/s
sum by (controller, action) (avg_over_time(http:req_duration_seconds_count:sum_rate5m[<window>]))             # rps
histogram_quantile(0.99, sum by (le, controller, action) (avg_over_time(http:req_duration_seconds_bucket:sum_rate5m[<window>])))   # p99 s (also 0.5, 0.9)
```

- **Errors:** the recording rules don't carry a status label. Get the error share from the Honeycomb `active` dataset: server spans by `controller` and `action` with a 5xx status filter. Find the status column first with `find_columns(dataset_slug="active", input="http status code")`.
- **Verified (2026-11-07):** the `count` and `bucket` recording rules both return data. Errors haven't been verified yet.

### inv.baseline

- **Default:** `offset 7d` on every inventory query, so the weekday and time of day match.
- **Optional extra baseline:** either `offset Nd`, or an absolute window, which means an instant query with `endTime` at the baseline end and the same `<window>`. Show it as its own column next to the 7-day comparison.
- **If the baseline is older than about 60 days** (the Honeycomb retention), compare Thanos only, and put this exact sentence in the doc: "Baseline older than Honeycomb retention; trace comparison unavailable."

## Inventory (Honeycomb splits and cross-checks)

### inv.split-operations

Splits GraphQL time by operation, including every caller.

- **Primary query:** dataset-scoped and fast over 24h. Run on `dataset_slug=<dataset>` with `name starts-with "query "` (add `mutation ` too if mutations matter). Break down by `name`, and calculate SUM, COUNT and P99 on `duration_ms`, plus the formulas `total_s_per_s = $total_ms / (window_s*1000)` and `avg_ms = $total_ms / $calls`. Op spans are named `query <Op>__<svc>__<n>`; use that name for every `trace.*` query.
- **Coverage check:** the SUM of op spans should be close to the Thanos query-level total. If it isn't, find out why before using the shares.
- **Client attribution (optional):** a reference board query [4VWwnTiVUcz](https://ui.honeycomb.io/strava-82/environments/prod/result/4VWwnTiVUcz) groups on `http.request.header.x-apollo-operation-name`. Only clients that send that header are covered; server-to-server callers through the router (active, mosaic) don't send it. **Never use it for shares.** For who's calling, break down by `http.request.header.apollographql-client-name`.

### inv.thrift-ops-honeycomb

Adapted from a reference board query [og7PHihLxuT](https://ui.honeycomb.io/strava-82/environments/prod/result/og7PHihLxuT).
- **Query:** run it environment-wide with `rpc.system = thrift`, `span.kind = server` and `service.name = <svc>`. Calculate SUM, COUNT and P99 on `duration_ms`, broken down by `rpc.method`.
- **Use:** cross-check the Thanos `op` rows.

## Trace analysis (Honeycomb, per candidate)

### trace.child-spans

- **Query:** run on `dataset_slug=<dataset>` with the filter `any.name = <op span>`. Break down by `name`, `strava.component` and `span.kind`, and calculate COUNT, SUM, P50, P90 and P99 on `duration_ms`, ordered by SUM. Use a 1h slice inside the window: `any.*` filters time out over longer ranges.
- **Calls per request:** COUNT of **client** spans of that name ÷ COUNT(op span), **per `strava.component`**.
  - When the GraphQL and server components share a dataset, each internal Thrift call shows up twice, as a client span and a server span. Counting both doubles the ratio.
  - Keep `strava.component` in the per-request table. If **both** components make the same downstream call, for example the GraphQL component and the server both fetching activities, that's duplicated work and a finding. Don't collapse it.
  - Use server spans for time spent inside the handler.
- **Downstream services:** repeat the query environment-wide, filtered on `trace.trace_id in [<ids>]` (see `trace.sample-trace-ids`) with `service.name = <downstream>`, to see inside a downstream service.

### trace.slow-examples

1. **Find slow traces:** raw rows on `<dataset>`, with columns `trace.trace_id` and `duration_ms`, where `name = <op span>` and `duration_ms > <p99>`, `results_limit: 10`, over a 1h slice inside the window.
2. **Get timings:** pull raw rows for one trace (`trace.trace_id = <id>`, `duration_ms > 2`) with columns `name`, `duration_ms`, `trace.span_id`, `trace.parent_id`, `strava.component` and `span.kind`.
   - Do this per dataset, or environment-wide with a `service.name` filter.
   - Use the timestamps and parent ids to rebuild what runs in sequence and what runs in parallel. Raw rows are usually enough.
   - `get_trace` is optional. Use it only for a router-level layout.
3. **Get the SQL:** for DB spans, add the `db.statement` column.

### trace.sample-trace-ids

The prerequisite for environment-wide trace queries.
- **Query:** raw rows on `dataset_slug=<dataset>` with `name = <op span>`, `raw_row_columns: ["trace.trace_id"]` and `results_limit: 40`, over a 1h slice inside the window (absolute `from`/`to` for a historical window).
- **Then:** filter environment-wide queries with `trace.trace_id in [<the first 25 ids>]`. That runs in well under a second. The other IDs are spares, for queries that come back empty.
- **For tail behavior,** add `duration_ms > <p90>` to the first query.

### trace.db-by-entrypoint

Adapted from the reference board's "n+1 Queries" panel. Run it environment-wide with `usage_mode: true`, so the results are raw per-trace counts:
- **Filters:** `db.statement exists` and `trace.trace_id in [<ids>]`, over the same slice the IDs came from.
- **Calculations:** `SUM(duration_ms)`, `COUNT` and `COUNT_DISTINCT(trace.trace_id)`.
- **Breakdown:** `service.name` and `name`. Add `db.statement` when you need the SQL.

How to read it:
- DB time spread across many queries within a few traces suggests an **N+1**. Look at queries per trace, COUNT ÷ COUNT_DISTINCT.
- A small number of queries suggests **bad queries**.
- A large number of traces suggests queries **worth caching**.

### trace.spans-per-trace (optional)

Use this only when `trace.child-spans` and `trace.db-by-entrypoint` haven't already shown the repeats.
- **Query:** run it environment-wide with `usage_mode: true`, filtered on `trace.trace_id in [<ids>]`. Calculate COUNT, broken down by `service.name` and `name`.
- **Read it as:** COUNT ÷ the number of IDs = spans per trace. A high per-trace count for one name means a call is repeated once per item.

### trace.count-vs-latency

1. **Find a count attribute** on the downstream span: `find_columns(dataset_slug=<downstream dataset>, input="returned count")`.
2. **Bucket it** with a calculated field, nesting `IF(LT($attr, 25), "a_<25", IF(LT($attr, 75), "b_25-74", ...))`.
3. **Compare latency:** calculate COUNT, P50, P90 and P99 on `duration_ms` by bucket, filtered to `parent.service.name = <svc>`, over a 1h slice inside the window.
