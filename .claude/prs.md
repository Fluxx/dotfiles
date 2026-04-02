# PR Descriptions and Comments

## Structure

**Scale detail with complexity:**
- **Simple fixes**: 2-3 sentences explaining what and why
- **Feature additions**: Paragraph + code examples + config docs
- **Complex refactors**: Detailed breakdown with subsections

- Always start with a single concise sentence (or maybe two) that summarize the PR.
- You can make a suggestion to generate an image or diagram if you think it will help explain the pr.

**Headers:**
- Use `## Summary` for simple PRs
- Use `## Key Changes` for multi-part refactors
- Use `### Changes` or numbered subsections when breaking down complex work
- Some PRs have no header at all, just start with explanation

**Common elements:**
- Clear explanation of what changed and why
- Code examples (before/after) when they clarify the change
- File structure summaries for reorganizations
- Environment variable documentation when introducing config
- Bullet points for multiple changes, prose for single focused changes
- Links to Jira tickets using format: `Fixes [ACTN-XXXX]` or `Part of [ACTN-XXXX]`

## Tone & Style

- **Direct and technical** - no fluff or marketing language
- **Explanatory** - explains rationale and context ("I noticed...", "I wanted to...", "I based this on...")
- **Uses first person naturally** - "I", "I/we", "lemme know"
- **Points out discoveries** - bugs found, patterns noticed, issues encountered
- **References prior art** - links to similar implementations in other repos
- **Conversational but professional** - "lemme know", "I forgot I needed to", "Setting aside the fact that..."

## What to Include

- **Context**: Why this change matters, what problem it solves
- **Implementation details**: Key decisions, patterns followed
- **Code examples**: When they clarify usage or changes
- **Configuration**: Env vars, settings, how to use new features
- **File organization**: For refactors that move code around
- **Related work**: Links to similar code, Jira tickets, prior discussions
- **Caveats**: Things to watch out for, known issues, future work

## What to EXCLUDE

- No "Summary," "Testing," or "Impact" sections as explicit labeled sections
- No "Before" and "After" sections as labeled sections
  - BUT: before/after code blocks are fine when illustrating changes

## Example Patterns

### Simple bug fix
```
I noticed that [problem]. [Brief explanation]. So [what was done].
```

### Feature addition
```
This [adds/implements] [feature]. [Why/context].

[Subsection with implementation details]
[Code examples]
[Configuration documentation]
```

### Complex refactor
```
This PR refactors [area] to [goal]. [Context on why].

## Key Changes

### 1. [Change category]
- [Details]
- [More details]

### 2. [Another category]
[Explanation with code examples]

## [Summary section if needed]
[File structure, final notes, etc]
```
