# CLI behavior: baseline, accepted differences, and constructs without an equivalent

A difference between the baseline and the migrated program is accepted when it is a forced change, a change from a definition, or a choice of the person. Any other difference is a defect of the migration.

- [Baseline invocations](#baseline-invocations)
- [Unchanged](#unchanged)
- [Forced changes](#forced-changes): command line syntax, validation, messages, usage text, the command framework
- [Changes from definitions](#changes-from-definitions)
- [Which command lines reach which code](#which-command-lines-reach-which-code)
- [No equivalent](#no-equivalent)

## Baseline invocations

Run each program the way its users do.

- **State.** When a program reads or writes state, such as a data file, give it a scratch copy of that state, and reset the copy before each invocation. Capture the state after the run too, where an invocation changes it.
- **Skipping.** Skip an invocation that would call a remote service, or change state that cannot be redirected, and note it.
- **Files.** Write the stdout, the stderr, and the exit code of each invocation to a file of its own, with a name that step 8 uses again. A script that runs a list of invocations and writes those files makes the comparison of step 8 one `diff -r`.
- **Values that differ from run to run,** such as timestamps and durations, are replaced by a fixed text in the captures before they are compared.
- **A large command tree.** Capture `--help` for every command. Capture the other invocations for each command that has an inventory row of its own, and for a few commands of each other kind.

For every program:

| Invocation | Shows |
|---|---|
| No arguments | The usage, or the error for what is missing |
| `--help`, if the program has it | The usage text |
| One valid command line that gives every option, if it can run offline | The values that the program reads |
| Each command line that the README, the docs, and the scripts of the repository show | What the users write. The syntax changes show here. |
| A value attached to an abbreviation (`-ovalue`). An option given twice. A negatable flag as `--x --no-x`. A standalone `--` before a word. | The command line syntax that changed |
| An unknown option | A parse error |
| An option without its value. A value that is not allowed. Text where the code converts a number or a date. | Value errors |
| For each option that names a file or a directory: a path of the other kind | What a `FileOption` or a `DirOption` would reject |
| A command line without each mandatory option | How a missing option is reported |
| One positional word too many, and one too few | Positional arguments |
| Each flag that ends the program early, such as `--version`: alone, and with other arguments | What becomes an action option in a runner |

For a program with commands, also:

| Invocation | Shows |
|---|---|
| `<path> --help` for every command path, hidden commands included | The usage of each command |
| `help`, and `help <path>` for a leaf, a branch, and a hidden command | The help command |
| An unknown command. A branch command without a subcommand. | Command errors |
| A global option before the command, and the same option after the command | The placement of global options |
| An option of a branch command before its subcommand, and after it | Persistent options |
| Each flag that the runner handles itself, such as `--version`: before a command, and after a command | Action options |
| A global option that makes the code of a `runCommand` override visible, such as `--verbose`: with a command, with `--help`, with each flag that the runner handles itself, and with an unknown command | Which command lines reach that code |
| A command that fails while it runs, if one can fail offline | The exit code and the error output |

## Unchanged

These work as in `args`. A difference here is a defect of the migration.

- `--name value`, `--name=value`, `-n value`, `--no-name` for a negatable flag, and flags in a cluster: `-abc`.
- An option value that starts with a hyphen: `--count -5`.
- Options before and after positional words.
- A multi-option that is repeated, and its values split at commas.
- Global options before and after the command.
- A subcommand option that shadows a parent option of the same name.
- `--help` on every command, the `help` command, aliases, hidden commands, and categories.
- `run` returns null after `--help`.

## Forced changes

Accept these, update the tests and the user docs, and list in the report the ones that show in the baseline.

### Command line syntax

| Command line | `args` | `config` |
|---|---|---|
| `-ovalue`: a value attached to an abbreviation | The value `value` | A usage error: `Missing value for option: -o.` Write `-o value` or `-o=value`. |
| `-o=value` | The value `=value` | The value `value` |
| `-vo value`: an option with a value at the end of a cluster | An error | Valid |
| A single-value option given twice. A flag given twice, also as `--x --no-x`. | The last one won. | A usage error: `Option --x cannot be specified more than once.` |
| A standalone `--` | Parsing stopped. The words after it were in `rest`. | A usage error, `Unexpected value: --`, unless the parser has `DoubleDashHandling.passThroughRest`. See below. |
| Words after the last option of a command that reads no positional arguments | Ignored, unless the command had `takesArguments => false` | A usage error: `Unexpected positional argument(s)` |

`--` is kept as follows:

- **In a runner:** `parserSettings: const ParserSettings(doubleDashHandling: DoubleDashHandling.passThroughRest)`. Set it when a command, or the runner of a script, reads positional words.
- **In a script with `Configuration`:** the plain `args:` parameter has no parser settings, and `--` is a usage error. Keep `--` when the docs or the tests of the program use it, or when the program passes the words on to another program. Give `resolve` the parsed arguments in place of `args:`:

```dart
final config = Configuration.resolve(
  options: CliOption.values,
  parsedArgs: NewParsedArgs(
    scanAndParseArgs(
      arguments,
      options: CliOption.values,
      settings: const ParserSettings(
        doubleDashHandling: DoubleDashHandling.passThroughRest,
      ),
    ),
  ),
  ignoreUnexpectedPositionalArgs: true,
);
```

Otherwise use `args:`, and list the change in the report.

### Validation

- **Mandatory options** are checked when the options are resolved, on every run. `args` checked one when the program read it, and threw an `ArgumentError`, which was often not caught. A program that never read the option on some path now reports it there too.
- **All errors of a command line** are reported together. `args` stopped at the first one.

### Messages

| Error | `args` | `config` |
|---|---|---|
| Unknown option | `Could not find an option named "--x".` | `Unknown option: --x.` |
| Unknown abbreviation | `Could not find an option or flag "-x".` | `Unknown option: -x.` |
| Option without its value | `Missing argument for "--x".` | `Missing value for option: --x.` |
| Value that is not allowed | `"v" is not an allowed value for option "--x".` | ``Invalid value for option "--x": `v` is not an allowed value for option "--x"`` |
| Mandatory option missing | `Option x is mandatory.`, in an `ArgumentError` | `Option "--x" is mandatory.` |
| Unknown command | `Could not find a command named "x".` | `Unknown subcommand: "x"` |
| Unknown subcommand | `Could not find a subcommand named "x" for "tool cmd".` | `Unknown subcommand: "x"` |
| Suggestion | `Did you mean one of these?` and a list | `(Did you mean commit?)`, on the same line |
| Branch command without a subcommand | `Missing subcommand for "tool cmd".` | `A subcommand is required under cmd.` |
| Unexpected positional words | `Command "cmd" does not take any arguments.` | `Unexpected positional argument(s): 'a'` |

In the command framework, each message of the framework starts with the name of its command: `commit: Unknown option: --x.` The message of a `CommandUsageException` that the application throws has no such prefix.

### Usage text

The usage text has a new layout. Take the new text from the migrated program, and do not try to restore the old one.

- **Option list.** The details of an option are on lines of their own below its help text: `(mandatory)`, `(defaults to "8080")`, the value help, and `values: [debug (default), release]`. A flag with a default shows it too: `(defaults to "false")`. The value help was part of the option column: `--file=<path>`.
- **Groups.** The options without a group are listed first, then each group under its name. A separator was listed where it was added.
- **Usage line of a command.** It is a synopsis that is generated from the options: `Usage: dgit commit [--[no-]all] --message=<message>`. It was `Usage: dgit commit [arguments]`.
- **Usage line of a runner.** `Usage: dgit [global-options] <command> [arguments]`.
- **Headings.** The options of a command are under `Options:`, and those of a branch command under `Persistent options:`.
- **A runner without subcommands.** Its usage starts with its description. The built-in options are under `Global options:`, and the options of the program under `Options:`.

### The command framework

- **Usage errors are printed by the framework,** to stderr, and then thrown. The output is the messages, an empty line, and the usage of the command with its description.
- **Completion is built in.** A runner with subcommands has the command `completion`, which the usage lists. A runner without subcommands has the option `--completion <shell>`.
- **`help <command>` does not find a hidden command.** `<command> --help` does.
- **An action option takes the place of a subcommand.** A subcommand after it is a usage error: `dgit --version commit` printed the version, and is an error now. `dgit commit --version` works.
- **`--help` wins.** It is valid anywhere on the line, and with an action option on the same line the usage is printed: `dgit --version --help` printed the version, and prints the usage now.
- **No middleware and no command runs for a command line with a usage error.** The callbacks of the option definitions, such as a `customValidator` or a `fromDefault`, do run: they are part of resolving the options. See [Which command lines reach which code](#which-command-lines-reach-which-code).

## Changes from definitions

These follow from what [options.md](options.md) tells the migration to do: an option gets a type, and a check becomes a definition. Accept them, update the tests, and list each one in the report.

| Change | Before | After |
|---|---|---|
| The message for a bad value of a typed option | The message of the program, or an uncaught exception | A usage error of `config`: `Invalid value for option "--limit" <integer>: "many" is not an integer.` For a `DoubleOption` it ends with `is not a number.` |
| The message of a check that became `min` or `max` | The message of the program | `Invalid value for option "--limit" <integer>: 0 is below the minimum (1)` |
| The message for a missing or extra positional word | The message of the program | `Positional argument {0} is mandatory.`, or `Unexpected positional argument(s): 'b'` |
| A `FileOption` or a `DirOption` gets a path of the other kind | What the program did with that path | A usage error: `Path "lib" is not a file.` |
| A `DateTimeOption` gets a date that does not exist, such as `2025-02-31` | `DateTime.parse` accepted it and rolled over into the next month | A usage error |
| The exit code for those errors | That of the program's own handling | That of a usage error |

Where one of these must not change, the option stays a `StringOption`, or the check stays as code. Say why in the notes and in the report.

## Which command lines reach which code

Before the migration:

| Command line | Code in a `runCommand` override, before `super.runCommand` | `run` of the command |
|---|---|---|
| A command on a valid command line | Yes | Yes |
| `--help`, `help <command>`, no arguments | Yes | No |
| An option that the override tests in order to return early, such as `--version` | Only the code before that test | No |
| An unknown command, or a branch command without a subcommand | Yes | No |
| An unknown option, an option without its value, a value that is not allowed | No | No |
| A mandatory option is missing | Yes | Yes, until it reads that option |

After the migration:

| Command line | Middlewares of the runner | `run` of the command |
|---|---|---|
| A command on a valid command line | Yes | Yes |
| `--help`, `help <command>`, also on a command line that lacks a mandatory option. No arguments, with `canRunAsLeafCommand`. | Yes | No |
| An action option | Yes | No |
| Any usage error: an unknown command or option, a missing subcommand, a missing or invalid value, a missing mandatory option | No | No |
| The built-in `completion` command | Yes | Built-in |
| A completion request for an option value | Yes. `context.runMode` is `CommandRunMode.completion`. | No |
| A completion request for a command name or an option name | No | No |

Four differences follow. [commands.md](commands.md#runner-overrides) has the code for the first three.

- **Action options.** A middleware runs for an action option. The code after the early return of the old option test did not run for that option. The middleware skips that action option.
- **Completion requests.** A middleware also runs for a completion request for an option value. Code that prints, prompts, or does slow work returns at once then.
- **Missing mandatory values.** `--help` and action options run on a command line that lacks a mandatory option. A middleware that reads such an option fails before the help is printed, unless it skips the read then.
- **Usage errors.** Code that ran before an unknown command or a missing subcommand was reported, such as an update check, no longer runs in that case. This is forced.

## No equivalent

These constructs of `args` have no direct counterpart. When the inventory shows one, ask the person in step 2, with the alternatives and the recommendation.

| Construct | In `config` | Alternatives | Recommend |
|---|---|---|---|
| `ArgParser(allowTrailingOptions: false)` on a parser that has options: the first positional word ended the parsing, and the rest was passed on | Options are parsed anywhere on the command line. | (a) The users write `--` before the words that are passed on, with `DoubleDashHandling.passThroughRest`. (b) A command without options of its own becomes a pass-through command: [commands.md](commands.md#arguments-of-a-command). | (b) where the parser has no options that are used. Otherwise (a). |
| Docs, scripts, or CI files of the repository give a single-value option twice and rely on the last one | Giving it twice is a usage error. | (a) Change those callers. (b) Define the option as a `MultiStringOption.noSplit` and read its last element, which keeps the old behavior. | (a) |
| A `callback` whose effect depends on the order of the options on the command line | A `Configuration` has no order. | The person says what the program must do. | Run the code of the callbacks in the order of the definitions, and say so in the report. |
| A script that becomes a runner, with an option that has the abbreviation `h`, or the name `help` with another meaning | `--help` and `-h` are built in. | (a) Another abbreviation or name for that option. (b) The target `Configuration` for that script. | (b) |
| A dependency whose classes extend those of `args`, such as `CompletionCommandRunner` of `package:cli_completion` | It cannot be combined with the command framework. | (a) For shell completion: remove the dependency. Completion is built in. (b) For anything else: the person says what replaces it. | (a) |
| Code that reads `ArgParserException.commands`, `argumentName`, `source`, or `offset` | A `UsageException` has `message` and `usage`. A `CommandUsageException` also has the `command`. | The person says what the code needs. | Use `message`, and say so in the report. |

A test that only pins down how `args` parsed, such as "the last `--format` wins", is not such a construct. It is updated for the forced change: [options.md](options.md#tests).
