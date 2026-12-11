# <Service> performance assessment

<!-- Fill every section. Every number links to a Thanos query (give the PromQL) or a Honeycomb query/trace URL. Label anything not yet confirmed in code as "inferred". Use American English spelling. End the file with a trailing newline. -->

**Date**: <YYYY-MM-DD>
**Window**: <e.g. last 24h ending 2026-11-07T20:00Z>
**Baselines**: <7d offset>[, <extra baseline>]
**Deployed code** (per component): <component> @ `<sha>`[, <component> @ `<sha>`] (source: `strava.git.commit` × `strava.component` query link)[, <dependency repo> @ `<sha>`]
**Local checkout**: `<local sha>` (matches the deployed commit / N commits behind; code was read at the deployed SHA)
**Deploys in window**: <none / time, old → new commit, the observed step change, and how the window was handled>
**Traffic changes**: <none / config commits such as mirrors, rollouts or percentage bumps that affect this service>
**Callers**: <who calls the top endpoints: client apps, router server-to-server, the same service's GraphQL, consumers>

Keep these fields as metadata lines rather than putting them in the summary table. Each one tells you how far to trust the numbers below it.

## Summary metrics

Service: <svc>
Window: <window>
Baselines: <baselines>
Total GraphQL time (s/s, current / baseline): <x> / <y>
Total Thrift time (s/s, current / baseline): <x> / <y>
Endpoints assessed: <n> (<list of candidate names>)

| Finding | Endpoint | Est. saving (ms/req) | Est. saving (s/s) | Status | Effort | Owner |
|---|---|---|---|---|---|---|
| <short name> | <endpoint> | <n> | <n> | confirmed in code / inferred | S/M/L | <team or service> |

<!-- Est. saving (s/s) = ms/req saved × the Thanos request rate / 1000. Never add the GraphQL and Thrift totals together; they overlap. -->

## Problem

<!-- One short paragraph: why this assessment was run (routine tier-1 review, a regression, a rollout), and what the user asked to focus on. -->

## Summary

<!-- 3–5 bullets, most important first. Lead with the finding, not the method. -->

## Investigation

### Inventory

<!-- One table per endpoint type that's present (GraphQL root fields / operations, Thrift ops, HTTP actions). Columns: rate | p50 | p90 | p99 | total s/s | share % | error % | Δ vs 7d | Δ vs <extra> -->
<!-- If an endpoint type isn't present, write one line saying so. Note which per-operation numbers are Honeycomb share × Thanos total. -->

### Candidates

<!-- The 3–5 picks, ranked by total time, with the shape annotations (p99/p50, downstream calls per request, spans per trace, Δ vs baseline). Give a one-line reason for each pick, and for each notable skip. -->

### <Candidate N>

<!-- Child-span breakdown (link), calls per request, one slow example trace drawn as an indented tree with durations and sequential/parallel marked, top DB statements, and latency vs count where available. -->

## Code findings

<!-- A bullet per finding: what the code does, with file:line at the SHA above. Mark each one "confirmed in code" or "refuted". -->

### Alternatives checked

<!-- Other endpoints, interfaces or options in the service or its dependencies that were considered for a fix (e.g. a request `Selection`, a count endpoint), and why each fits or doesn't. -->

## Plan

<!-- Ordered by estimated saving in s/s. For each fix: Change, Effect (ms/req and s/s, with the evidence), To check / risk, and any constraints the user gave at checkpoint 3. -->

## Verification (after changes)

<!-- The exact queries to rerun, and the values that show each fix landed. -->

## Open questions

<!-- Only the questions that need someone with domain context or ownership to answer. -->
