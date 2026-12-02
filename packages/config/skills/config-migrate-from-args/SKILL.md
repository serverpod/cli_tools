---
name: config-migrate-from-args
description: Migrates Dart code from `package:args` to the `config` package. `ArgParser` and `ArgResults` become typed option definitions and a `Configuration`. `CommandRunner` and `Command` of `package:args/command_runner.dart` become the command framework of `package:config/command.dart`. Use when asked to replace or remove the `args` package, or to move a command-line program from `args` to `config`.
---

# Migrate from `package:args` to `config`

This skill replaces every use of `package:args` in one package with the `config` package. The result has no import of `args`.

It ports the code that uses `args`. It restructures other code only where an `args` construct has no direct equivalent. Improvements that the migration does not need are named in the report, not made.

A CLI that is built on `BetterCommandRunner` of `cli_tools` 0.14 or older is migrated with the skill `cli_tools-migrate-better-command-runner` of that package instead.

## Target

The migration is done when all four statements hold.

1. **No `args`.** No file of the package imports `package:args`, and `pubspec.yaml` does not list it. `ConfigParser` and `ConfigResults` are not used either: they are the `ArgParser` and `ArgResults` look-alikes of `config`, for code that changes over step by step.
2. **Options are typed definitions.** Each set of options is an `OptionDefinition` enum, or a list of options where [options.md](references/options.md#values-that-are-not-constants) calls for the list form. Each value is read from a `Configuration` with its type. No read is followed by a cast. No read is followed by a conversion that an option type does, unless the notes say why that option stays a string.
3. **A command reads from its context.** A command reads option values from the `CommandContext` that it is run with. No field of a runner or a command holds parsed results.
4. **The CLI behaves as before.** The only differences are the [forced changes](references/behavior-changes.md#forced-changes), the [changes from definitions](references/behavior-changes.md#changes-from-definitions), and the ones the person running the migration decided.

## References

| File | Has | Read it for |
|---|---|---|
| [options.md](references/options.md) | `ArgParser` and `ArgResults` to option definitions and `Configuration` | Every migration |
| [scripts.md](references/scripts.md) | A program without commands, with its two targets | A package with such a program |
| [commands.md](references/commands.md) | `CommandRunner` and `Command` to the command framework | A package with commands |
| [behavior-changes.md](references/behavior-changes.md) | The baseline invocations, the differences that are accepted, and the constructs without an equivalent | Every migration |

The migrated code follows the skills `config-options` and `config-commands`. They are installed together with this skill, and they are also in the `skills` directory of the `config` package root. Read before step 5:

| The package has | Read |
|---|---|
| Any program | `config-options` |
| A program without commands that becomes a runner | `config-commands`: the section "Action options", and `references/single-command.md` |
| A program with commands | `config-commands`. Its `references/middlewares.md` when the runner subclass has overrides, and its `references/testing.md` when the package has tests of the runner. |

The package source is the authority on signatures and behavior. After `dart pub get`, take the `config` package root from `.dart_tool/package_config.json`. Read there when a signature or a behavior is in doubt:

- `lib/src/config/options.dart`, `option_types.dart`, `file_system_options.dart`, `date_time_options.dart`, and `configuration.dart`.
- `lib/src/command/command.dart`, `command_runner.dart`, `command_context.dart`, and `command_line_run.dart`.
- `README.md`, `README_command.md`, and `example/`.

## Steps

The package to migrate is the one the person named, or else the one in the current directory.

Keep the working notes (inventory, decisions, baseline) in one scratch directory outside the repository.

Change the tests in the same step as the code they cover.

Follow the commit rules of the host repository. Each ported program is one logical change.

### 1. Take inventory

Find every file that uses `args`, including tests, tools, and examples:

- the files that import `package:args`, and
- the files that use `args` through names of the package itself. A command that extends a base command class of the project uses `argParser`, `argResults`, and `usageException` without an import. A test that calls a function of the package which returns an `ArgParser` does too. Search for those members, and for the names that the importing files declare.

Write `inventory.md` in the scratch directory, with file and line for each item.

Give each program one kind:

| Kind | The program |
|---|---|
| Script | Parses with an `ArgParser` and has no commands. |
| Parser commands | Calls `ArgParser.addCommand` and tests `results.command`. It has no `CommandRunner`. |
| Runner | Has a `CommandRunner` and `Command` classes. |

Code that only receives an `ArgParser` or an `ArgResults` from a program, such as a helper that adds shared options, belongs to that program.

For each program, list:

| Group | What to list |
|---|---|
| A. Definitions | Each `addFlag`, `addOption`, `addMultiOption`, and `addSeparator` call, with the parser it is on. Mark an argument that is not a constant, a `callback`, and a helper that adds options to more than one parser. The arguments of each `ArgParser` constructor, and each `ArgParser.allowAnything()`. |
| B. Reads | Each read of an `ArgResults`: `[]`, `flag`, `option`, `multiOption`, `wasParsed`, `options`, `arguments`, `rest`, `command`, `name`. For each value, every use of it: a conversion, a check with its error message, a string interpolation, or none of these. For `rest`: whether the words are counted, indexed, or passed on. |
| C. Errors and usage | Each place that catches `FormatException`, `ArgParserException`, `ArgumentError`, or `UsageException`: what it prints, to which stream, and the exit code. Each place that prints a `usage`. |
| D. Runner | The `CommandRunner` constructor arguments. What the program does when it is run without arguments. Whether a command reads positional words, which a user may write after a standalone `--`. Each override in a runner subclass: `run`, `runCommand`, `parse`, `printUsage`, `usageFooter`, `invocation`. Each field of the runner that is assigned during a run, and its readers. Each option that the runner tests in order to do something and skip the command, such as `--version`. |
| E. Commands | Each `Command` class: its place in the tree, the getters it overrides and whether they return constants, an `argParser` override, `takesArguments`, and its base class when the project has one. What a base class does in `run` around the work of its subclasses. |
| F. Readers of the tree | Code and tests that read `runner.commands`, `command.subcommands`, `argParser.options`, or the getters of a command from outside the command. |
| G. Descriptions | READMEs, docs, scripts, and CI files that show usage text or command lines of the program. |
| H. Public API | Each name that a library under `lib/` exports and that the migration changes: a function that returns an `ArgParser` or takes an `ArgResults`, a runner class, a command class. |

Groups D to F apply to the kind Runner.

Done when every use of `args` belongs to a program with a kind, and each group has its rows or the note that there are none.

### 2. Ask the person

Some choices belong to the person running the migration. Ask all of them in one message, now, so that the rest of the migration needs no answer.

- **Each Script: `Configuration` or a runner.** See [scripts.md](references/scripts.md#choose-the-target-of-a-script).
- **The Runner and the Parser commands: `CommandImpl` or `BridgeCommand`.** See [commands.md](references/commands.md#choose-the-form-of-the-commands).
- **Each construct without an equivalent** that the inventory shows. See [behavior-changes.md](references/behavior-changes.md#no-equivalent).

For each question, give the alternatives in one sentence each, recommend one, and give the reason from the inventory. Each of the three sections has the rule for its recommendation. End the message with the accepted differences that matter most for this code base, in one or two sentences.

Do not ask what the request already answers, or what does not apply. When no person can answer, take each recommendation and say so in the report.

Done when each choice has an answer in the notes.

### 3. Record the baseline

Steps 1 and 2 edit nothing, so the code is still unmigrated.

1. Run the analyzer and the tests. Note every failure that exists already. Note whether `dart format` leaves the package unchanged.
2. Keep a copy of the unmigrated code in the scratch directory until the report is written. `git worktree add` gives one when the working tree has no uncommitted changes. Otherwise copy the working tree of the whole repository, not only the package: the copy then has those changes too, and its path dependencies still resolve. A baseline invocation that turns out to be missing is captured from it.
3. Capture stdout, stderr, and the exit code of the invocations listed in [behavior-changes.md](references/behavior-changes.md#baseline-invocations), for each program. Write one file for each invocation, so that step 8 can write the same files again and compare them.

Done when the scratch directory has one capture per listed invocation, and a note for each invocation that was skipped and why.

### 4. Add `config`

1. Add `config: ^1.0.0` to the dependencies in `pubspec.yaml`, if it is not there yet.
2. `config` needs Dart SDK 3.9 or later. Raise the SDK constraint of the package when it is lower. When that takes the package past language version 3.7, `dart format` changes its style for every file: if step 3 found the package formatted, run `dart format` on the whole package now, as a change of its own.
3. Leave `args` in `pubspec.yaml` until step 7.
4. Run `dart pub get`.

Done when `dart pub get` succeeds and the analyzer reports the same as in step 3.

### 5. Port each program

Port one program at a time, the smallest first. For each one:

1. Port the program by its kind. Each of these sections starts from the option definitions in [options.md](references/options.md#definitions):
   - Script, with the target `Configuration`: [scripts.md](references/scripts.md#a-script-with-configuration).
   - Script, with the target runner: [scripts.md](references/scripts.md#a-script-as-a-runner).
   - Runner: [commands.md](references/commands.md#port-a-runner).
   - Parser commands: [commands.md](references/commands.md#parser-commands).
2. Replace each read (group B) and each error handler (group C).
3. Update the tests of the program for the new API. Change an expected value, message, or usage text only for an accepted difference: a forced change, a change from a definition, or a choice of step 2. The section "Tests" of each reference has the rules.

A runner and all its commands change together, because the command classes of the two packages do not mix in one tree. The code of that program does not compile in between.

Done for a program when all of these are true:

- None of its files imports `package:args`.
- `dart analyze` reports no error in its files.
- Its tests pass, apart from the failures noted in step 3.
- Each row of its inventory has its replacement in the code, or a note that says why it is gone.

### 6. Update the readers of the tree and the descriptions

1. Port the readers of the command tree (group F). See [commands.md](references/commands.md#the-command-tree).
2. Search the repository for command lines that use a syntax that changed: a value attached to an abbreviation (`-ovalue`), and an option given twice. Scripts, CI files, and docs are the usual places. Change them to the new syntax.
3. Update the usage text that READMEs and docs show (group G). Take it from the migrated program.

Done when no file in groups F and G names a removed member or shows a command line that no longer works.

### 7. Remove `args`

1. Remove `args` from `dependencies` and `dev_dependencies` in `pubspec.yaml`, and run `dart pub get`. It stays in `pubspec.lock`, because `config` depends on it.
2. Search the package for `package:args`, `ArgParser`, `ArgResults`, `ConfigParser`, and `ConfigResults`.

Done when the search finds nothing in the package. When another dependency of the package needs `args` in `pubspec.yaml`, leave it there and give the reason in the notes.

### 8. Verify

1. `dart analyze` reports no new issue. `dart format` leaves the changed files unchanged.
2. The tests pass, apart from the failures noted in step 3.
3. Capture the baseline invocations again and compare them with step 3. Each difference is an accepted difference: a forced change, a change from a definition, or a choice of step 2. Anything else is a defect to fix.
4. For a program on the command framework: run `--help` on it once, which checks every definition of the tree. Then request a completion: `<executable> __complete ''`. Nothing but the completion response is written to stdout.
5. Read the four statements of the target once more against the final code.

Done when all five pass.

### 9. Report

Tell the person running the migration:

- each program that was ported, with its kind and its target,
- each CLI-visible difference from the baseline, with the invocation that shows it,
- each choice of step 2, and each recommendation that was taken without an answer,
- each option whose type changed from a string, each option that stays a string although the code converts it, and each check that became part of a definition,
- each text that the migration wrote: a description of a program or a command, and a help text of an option,
- each change of the public API of the package (group H),
- each baseline invocation that was skipped, and anything else that is not verified,
- the follow-ups below that apply.

Follow-ups are improvements that the migration makes possible and does not make:

| Follow-up | Where it is described |
|---|---|
| Option values from environment variables and configuration files | Skill `config-options` |
| A Script with the target `Configuration` that has grown: move it to a runner | Skill `config-commands`, `references/single-command.md` |
| Logic that a base command class runs around its subclasses: move it to middlewares | Skill `config-commands`, `references/middlewares.md` |
| Top-level variables that hold objects of a run, such as a logger: move them to `context.provider` | Skill `config-commands`, `references/middlewares.md` |
| Tell the users about shell completion: `<executable> completion install` for a runner with subcommands, and `--completion <shell>` for a runner without | `README_command.md` of `config`, "Shell completion" |
