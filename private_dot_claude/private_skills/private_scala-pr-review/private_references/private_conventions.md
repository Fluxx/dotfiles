# Scala review conventions

The specification for `scala-pr-review`. Each entry is one checkable rule.
Entries are grouped by category. Ids are stable: never renumber an entry, and
never reuse an id after deleting one.

Severities:

- `blocker` — must change before merge. Correctness, data loss, resource leak,
  published contract break.
- `should-fix` — wrong by this codebase's standards. Change it unless there is
  a stated reason not to.
- `nit` — preference. Report it once, do not repeat it across a file.

## Entry template

```markdown
    ### <CAT>-<n>: <short title>

    - **Severity:** blocker | should-fix | nit
    - **Applies to:** <where the rule holds; name the exceptions>
    - **Rule:** <one imperative sentence>
    - **Why:** <the consequence of breaking it>
    - **Detect:** <what to look for; grep patterns in backticks>

    **Bad**

    ```scala
    <code>
    ```

    **Good**

    ```scala
    <code>
    ```
```

Categories and their prefixes:

| Prefix | Category |
| ------ | -------- |
| `API`  | Public API and contract design |
| `ASY`  | Futures, effects, concurrency, execution contexts |
| `CFG`  | Configuration and wiring |
| `COL`  | Collections and iteration |
| `ERR`  | Error handling, `Try`, `Either`, exceptions |
| `OBS`  | Logging, metrics, tracing |
| `OPT`  | `Option` and null handling |
| `TST`  | Tests |
| `TYP`  | Types, implicits, type classes, variance |

Add a category when a convention fits none of these.

---

### OPT-1: Capture `null` ASAP

- **Severity:** should-fix
- **Applies to:** All code.
- **Rule:** If an API, usually a Java API, returns `null`, capture it immediately with an `Option` and the call methods on the option.
- **Why:** Idomatic Scala abhors `null`, and you can avoid `NullPointerException`s by capturing them.
- **Detect:** literal `grep -nE 'null` in changed files, or checks on `null` in code

**Bad**

```scala
obj.value == null
```

**Good**

```scala
Option(obj.value).isEmpty
```

### API-1: Scope `LabeledStatsReceiver` dependencies before being passed into classes.

- **Severity:** should-fix
- **Applies to:** All code.
- **Rule:** If a class constructor takes a `LabeledStatsReceiver`, it's the callers responsibility to `.scope` it before being passed in.
- **Why:** keeps the class code simpler, using the passed `LabeledStatsReceiver` without any presumptions.
- **Detect:** A `.scope` call in the class constructor for any passed in `LabeledStatsReceiver`.

**Bad**

```scala
class Foo(stats: LabeledStatsReceiver) {
  val scopedStats = stats.scope("foo")
}

new Foo(serviceStats)
```

**Good**

```scala
class Foo(stats: LabeledStatsReceiver) {
  // Use stats as is
}

new Foo(serviceStats.scope("foo"))
```
