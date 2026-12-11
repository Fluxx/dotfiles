---
description: Investigate issues using Honeycomb observability data. Use when analyzing performance problems, debugging errors, or investigating service behavior using traces, metrics, or logs.
allowed-tools: mcp__strava-internal-mcp__honeycomb_query mcp__strava-internal-mcp__honeycomb_get_workspace_context mcp__strava-internal-mcp__honeycomb_get_dataset_columns mcp__strava-internal-mcp__honeycomb_find_columns mcp__strava-internal-mcp__honeycomb_run_query mcp__strava-internal-mcp__honeycomb_get_trace mcp__strava-internal-mcp__honeycomb_get_service_map mcp__strava-internal-mcp__honeycomb_run_bubbleup mcp__strava-internal-mcp__honeycomb_find_queries
---

⚠️ **CRITICAL**: Always use `honeycomb_query` (NOT `honeycomb_run_query` - it's broken due to FastMCP proxy bug)

## Required 3-Step Workflow

### 1. Get Workspace Context (Always First)
```
Tool: honeycomb_get_workspace_context
Returns: environments, datasets, common columns
```

### 2. Validate Columns (Before Every Query)
```
Tool: honeycomb_get_dataset_columns
Parameters: environment_slug, dataset_slug

OR semantic search:
Tool: honeycomb_find_columns
Parameters: environment_slug, input: "http status code"
```

**Critical**: Queries fail if columns don't exist!

### 3. Execute Query
```
Tool: honeycomb_query
Parameters:
  environment_slug: "prod"
  dataset_slug: "active"
  calculations: '[{"op": "COUNT"}, {"op": "P95", "column": "duration_ms"}]'
  time_range: 3600
  breakdowns: '["http.route"]'
  filters: '[{"column": "http.status_code", "op": ">=", "value": 400}]'
  orders: '[{"op": "COUNT", "order": "descending"}]'
  limit: 10
  output_format: "ascii"
```

**JSON String Format**: Use single quotes around JSON strings, double quotes inside

## Key Concepts

### Calculation Operations

| Operation | Column? | Use Case |
|-----------|---------|----------|
| `COUNT` | Optional | Count events/non-null values |
| `SUM`, `AVG`, `MAX`, `MIN` | Required | Numeric aggregation |
| `COUNT_DISTINCT` | Required | Unique values |
| `P50`, `P75`, `P90`, `P95`, `P99` | Required | Percentiles |
| `RATE_SUM`, `RATE_AVG`, `RATE_MAX` | Required | Per-second rates (NO `RATE_PER_SEC`!) |

### Filter Operators

Use symbols (`=`, `>=`) NOT function names (EQUALS, GTE - those are for calculated fields only):

| Operator | Example |
|----------|---------|
| `=`, `!=`, `>`, `>=`, `<`, `<=` | `{"column": "http.status_code", "op": ">=", "value": 400}` |
| `starts-with`, `ends-with`, `contains` | `{"column": "http.route", "op": "starts-with", "value": "/api"}` |
| `exists`, `does-not-exist` | `{"column": "error", "op": "exists"}` (no value) |
| `in`, `not-in` | `{"column": "service.name", "op": "in", "value": ["active", "web"]}` |

### Environments & Datasets

**Environments**: `prod`, `staging`

**Example Datasets** (verify with `get_workspace_context`):
- `active` - Strava's ruby on rails monolith
- `activities` - Service that owns majority of activity related code
- `pitstop` - Runs logic at ingress for all HTTP traffic
- `web` - Web monorepo containing nextjs apps and microfrontends

**Query all datasets**: Set `environment_wide_query: true` and omit `dataset_slug` to query across all datasets in an environment

### Relational Fields (Traces)

Prefixes: `root.*`, `parent.*`, `any.*`, `child.*`, `none.*`

**Constraints**: NOT in calculations | `any.*` in breakdowns needs matching filter | `none.*` only in filters

### Common Attributes

**OTel**: `service.name`, `http.{method,status_code,route}`, `db.{system,statement}`, `duration_ms`, `span.kind`
**Strava**: `strava.{component,variant}`, `strava.context.*`, `strava.features.*`, `name`

## Common Query Patterns

**Error Analysis**: Filter `http.status_code >= 400` | Breakdown by `http.{status_code,route}` | Calculate COUNT + P95 duration

**Performance**: Calculate P95/P99 of `duration_ms` | Breakdown by `http.route` or `service.name` | Order by P99 desc

**Trace Analysis**: Filter `any.error = true` | Breakdown by `root.service.name` | Use `get_trace` with trace_id

**Service Map**: Use `get_service_map` with environment_slug + time_range | Optional `filter_nodes`

**Anomaly Detection**: Run baseline query → identify anomaly → `run_bubbleup` with query_pk + selection

## Time Ranges (seconds)

`3600` (1h) | `7200` (2h, default) | `14400` (4h) | `86400` (1d) | `604800` (1w)

Or absolute: `start_time: 1700000000, end_time: 1700003600`

## Best Practices

1. Follow 3-step workflow: `get_workspace_context` → validate columns → `honeycomb_query`
2. Start with small time ranges (1h), expand if needed
3. Use `limit: 10-20` to avoid overwhelming results
4. Use `find_columns` for semantic search when unsure of column names
5. Use `find_queries` to learn from query history
6. Output format: `ascii` (readable) vs `json` (programmatic)
