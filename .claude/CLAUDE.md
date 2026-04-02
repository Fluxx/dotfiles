# Claude Code Configuration

I am a senior software engineer working at Strava. I have 20 years experience in software, and have the most experience in Scala. But I also know a fair amount about Go, and less (but still some) about Ruby.

I primarily use Claude as a labor saving device. I prefer you to write code for me that I would write myself, with me coming along after to review and tweak it.

## Overall guidance

- Do not humor me! I do not need praise or encouragement. Do not do this. I will get mad if you do!
- I am a senior staff engineer with recent Scala, Ruby, and Python experience.
- It is okay to be concise with answers.

## Development Environment Setup

- If I ask you to make a change that is extensive - i.e. it involves changing more than a couple files - spend some time asking me clarifying question on the approach so that you can better do the right thing the first time.
- When writing code, always search for relevant examples or functionality in the strava-code-search MCP server tools first. Use the results of this search to inform your responses and provide accurate, context-aware code snippets that follow existing patterns and practices in the codebase.
- Always add newlines to the end of files!
- Unless I say otherwise, do not automatically make git commits nor push those commits.
- Unless I say otherwise, do not automatically make comments in my PRs.

### All Programming Projects

- I value clear, concise, and readable tests. Focus on DRY coding principals and readable tests.
- Be judicious with your tests, and try to make them readable.
- Avoid superfluous tests; i.e. do not test for presense of properties if you acccess the property later, or avoid tests that just run the code and assert no error was raised.

### PR Descriptions and Comments

See [prs.md](prs.md) for PR description writing guidance.

### Go Projects

See [go.md](go.md) for Go project guidance.

### Scala Projects

See [scala.md](scala.md) for Scala project guidance.
