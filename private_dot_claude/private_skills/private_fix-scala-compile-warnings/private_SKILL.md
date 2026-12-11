---
description: Fix all compiler warnings in a Scala project by compiling, identifying issues, and systematically resolving deprecations, unused code, pattern matching, and value discard warnings.
disable-model-invocation: true
allowed-tools: Bash(sbt *)
---

Fix all the compiler warnings in this Scala project.

To check warnings you can do an `sbt test:compile`. That will compile in the `test` config, which will check for warnings in tests as well.

If there is a lot of warnings, you may benefit from starting with only compiling only in the `main` config via `sbt compile`, fixing those errors, then moving on to a `test:compile`.

Do not settle for leaving warnings around. If you can't figure out how to fix certain ones, you can move on, but let me know after you are done that you skipped some and prompt me to help.

The below guide was written to fix warnings for a different project named, "einkenni," but it likely contains similar examples or warnings that can apply to this project.

# Scala Compiler Warning Fixes Guide

## Overview

This guide documents the systematic approach and specific fixes applied to eliminate compiler warnings across all SBT projects in the einkenni codebase.

## Warning Categories Encountered

### 1. Deprecated API Usage

#### JavaConverters (Most Common)

**Problem**: `scala.collection.JavaConverters._` is deprecated
**Solution**: Replace with modern `scala.jdk.CollectionConverters._`

```scala
// Before (deprecated)
import scala.collection.JavaConverters._

// After (modern)
import scala.jdk.CollectionConverters._
```

**Files Fixed**: `LoadingServer.scala`

#### mapValues Deprecation

**Problem**: `Map.mapValues()` method is deprecated
**Solution**: Use `map { case (k, v) => k -> newValue }` pattern

```scala
// Before (deprecated)
map.mapValues(converter.get(_))

// After (modern)
map.map { case (k, v) => k -> converter.get(v) }
```

**Files Fixed**: `Util.scala`

#### Deprecated ColumnTypes

**Problem**: `trait ColumnTypes in package sql is deprecated`
**Solution**: Use `RailsColumnTypes` for legacy tables or `BaseColumnTypes` otherwise

```scala
// Before (deprecated)
object DbSegmentService extends SegmentService with ColumnTypes with DBAccess

// After (modern)
object DbSegmentService extends SegmentService with RailsColumnTypes with DBAccess
```

### 2. Value Discard Warnings

#### Discarded Non-Unit Values

**Problem**: Methods returning values used for side effects trigger warnings
**Solution**: Just add an extra line to return a unit value.

```scala
// Before (warning)
someMethod() // returns Unit but compiler warns

// After (no warning)
someMethod()
()
```

**Common Locations**:

- `finally` blocks with cleanup methods
- `.delete` operations on files
- Message removal operations

**Files Fixed**: `LoadingServer.scala`, `BootstrapJob.scala`

#### Future Chain Misuse

**Problem**: Using `.map` instead of `.flatMap` for nested Futures
**Solution**: Use `.flatMap` when inner operation returns Future

```scala
// Before (discarded Future warning)
future.map { result =>
  someMethodReturningFuture(result) // Returns Future[Unit]
}

// After (proper chaining)
future.flatMap { result =>
  someMethodReturningFuture(result) // Returns Future[Unit]
}
```

**Files Fixed**: `AthleteTokensDestroyedHandler.scala`

### 3. Unused Code Warnings

#### Unused Parameters

**Problem**: Interface-required parameters not yet implemented (TODO code)
**Solutions**:

1. **Use wildcard** (when parameter will never be used):

```scala
private def handleCreateEvent(_: SubscriptionCreate): Future[Unit] = {
```

2. **Remove parameter**: You can also just totally remove the parameter and then change all callsites to remove it from there.

**Note**: Constructor parameters can't use `_` wildcard - must use meaningful names

**Files Fixed**: `SubscriptionChangeHandler.scala`

#### Unused Imports

**Problem**: Imported but never used classes/objects
**Solution**: Remove unused imports

```scala
// Remove if not used
import com.strava.einkenni.util.Util // <- unused
```

#### Unused Private Members

**Problem**: Private vals, methods not used anywhere
**Solution**: Remove entirely if truly unused

```scala
// Remove these if unused
private val RunTrainingPlans = Seq(...)
private val RideTrainingPlans = Seq(...)
private def formatQueryFragment(plans: Seq[String]): String = {...}
```

**Files Fixed**: `SnowflakeSource.scala`

### 4. Pattern Matching Warnings

#### Non-exhaustive Matches

**Problem**: Match statements don't handle all cases
**Solutions**:

1. **Add missing cases**:

```scala
platform match {
  case ANDROID => "android"
  case IOS => "ios"
  case COMMERCE => "web"     // Add missing case
  case UNKNOWN_PLATFORM => "unknown" // Add missing case
}
```

2. **Add catch-all**:

```scala
event match {
  case KnownEvent(data) => process(data)
  case UnknownUnionField(_) => // Handle unknown
  case _ => // Catch remaining cases
}
```

#### Unused Pattern Variables

**Problem**: Pattern variables bound but not used
**Solution**: Replace with wildcard or suppress with `@_`

```scala
// Before (warning)
case (key, value) => value // key unused

// After (no warning)
case (_, value) => value

// Or with suppression
case (key@_, value) => value
```

### 5. Print Statement Issues

#### Multiple Arguments to println

**Problem**: `println("message", object)` creates tuple
**Solution**: Use string interpolation

```scala
// Before (creates tuple)
println("Bootstrap job config", jobConfig)

// After (proper string)
println(s"Bootstrap job config: $jobConfig")
```

## Systematic Approach

### 1. Project-by-Project Strategy

- Work on one project at a time
- Fix all warnings in a project before moving to the next
- Commit fixes per project with descriptive messages

### 2. Compilation Workflow

```bash
# Clean build to ensure fresh compilation
sbt clean

# Compile all projects to see warnings
sbt compile

# Compile individual projects to focus on specific issues
sbt "project-name/compile"

# Format after fixes
sbt "project-name/scalafmt"
```

### 3. Fix Order Priority

1. **Compilation errors** (blocks builds)
2. **Deprecated API usage** (future-proofing)
3. **Value discard warnings** (correctness)
4. **Unused code warnings** (cleanliness)
5. **Pattern matching warnings** (completeness)

### 4. Testing Strategy

- Always compile after each fix to verify
- Run `sbt clean && sbt compile` for final verification
- Ensure no new warnings are introduced

## Tools and Commands Used

### SBT Commands

```bash
# List all projects
sbt projects

# Clean all artifacts
sbt clean

# Compile all projects
sbt compile

# Compile specific project
sbt "einkenni-backloader/compile"

# Format code
sbt "einkenni-backloader/scalafmt"

# Run scalafix (if available)
sbt "einkenni-backloader/scalafix"
```

### Git Workflow

```bash
# Check status
git status

# Add and commit fixes per project
git add project-files
git commit -m "Fix warnings in project-name"

# Check recent commits
git log --oneline -5
```

## Common Patterns by Project Type

### Server/Service Projects

- Future chaining issues (`.map` vs `.flatMap`)
- Unused service clients in handlers
- Resource cleanup in `finally` blocks

### Data Processing Projects

- Deprecated collection APIs
- Print statement formatting
- Unused data transformation utilities

### Interface Projects

- Pattern matching completeness
- Unused union field handling
- Thrift-related deprecations

### Utility Projects

- Generic converter deprecations
- Unused implicit conversions
- Collection API modernization
