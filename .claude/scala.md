# Scala Projects

These are projects that primarily have their source code in Scala. They usually have a `build.sbt` file in their root.
The presence of a `COMMONS_VERSION` file in the root means the project depends on our shared `scala-commons` library.

## SBT Configuration

- User runs fish shell with SBT installed via SDKMAN
- SBT doesn't work directly in fish shell, so it's aliased as a function that runs via zsh
- To run SBT commands through Claude Code, use this format:
  ```bash
  fish -c 'sbt "command here"'
  ```

## High-level guidance

- After every scala file source change be sure to compile the code.
- After every scala file source change be sure to format the code.
- After every scala file source change be sure to fix the code.

## Using sbt

As best you can, reuse an sbt session. This is usually done by running `sbt` once to enter an sbt shell, and the re-using that shell for subsequent commands.

## Compilation Errors

If there are compilation errors in a `src_managed` folder, especially after dependencies have been updated, suggest to me to run `sbt clean` first to clear those files, before trying compilation again.

## Running Tests in Scala Projects

To run specific tests (e.g., `TelemeterSpec`):

```bash
fish -c 'sbt "commons-util/test:testOnly \\*TelemeterSpec"'
```

Note: The `*` wildcard must be escaped with `\\*` to prevent shell glob expansion.

## Scala Project Structure

- Test files are located in `src/test/scala/` directories within each project.

## Formatting

- I use scalafmt for formatting.
- For this to work the scalafmt plugin should be installed and there should be a `.scalafmt.conf` file in the root fo the repo.
- If the project is using scala commons it will have the scalafmt plugin installed.

## Fixing

- I use scalafix to fix code.
- For this to work the scalafix plugin should be installed and there should be a `.scalafix.conf` file in the root fo the repo.
- Make sure to fix only _after_ running any formatting changes.
