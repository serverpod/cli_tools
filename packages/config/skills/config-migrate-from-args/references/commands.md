# `CommandRunner` and `Command` to the command framework

Option definitions and reads are in [options.md](options.md). This file has what commands add. The examples import:

```dart
import 'package:config/command.dart';
import 'package:config/config.dart';
```

`GlobalOption` stands for the enum of the global options, and `AppException` for an exception class of the application. The result type of the runner is `int` in the examples.

- [Choose the form of the commands](#choose-the-form-of-the-commands)
- [Port a runner](#port-a-runner)
- [Type arguments](#type-arguments)
- [The runner](#the-runner)
- [Runner overrides](#runner-overrides)
- [Commands](#commands)
- [Where the options of a command go](#where-the-options-of-a-command-go)
- [Reads in a command](#reads-in-a-command)
- [Arguments of a command](#arguments-of-a-command)
- [Usage errors](#usage-errors)
- [The entry point](#the-entry-point)
- [The command tree](#the-command-tree)
- [Parser commands](#parser-commands)
- [Tests](#tests)
- [A complete example](#a-complete-example)

## Choose the form of the commands

This is the second question of step 2. A command class of `args` has two forms in `config`:

| Form | A command after the migration |
|---|---|
| `CommandImpl` | The name, the description, the aliases, and the other texts are arguments of the `super` constructor. A branch command is a `CommandImpl.branch` call. One function builds the runner and its tree. This is the form that the README of `config` and the skill `config-commands` show. |
| `BridgeCommand` | The name, the description, the aliases, and the other texts stay getters, as in `args`. The constructors keep their `addSubcommand` calls, and a runner subclass stays a class. Each class changes in three places: the superclass, the options, and the signature of `run`. |

Both work. Recommend by the size and the age of the code base:

- **Recommend `CommandImpl`** for a small or simple code base: up to about 15 command classes, whose getters return constants.
- **Recommend `BridgeCommand`** for a large or old code base, where one or more of these are true: there are more than about 15 command classes, a getter such as `description` or `hidden` computes its value when the program runs, or much code outside the commands reads their `description`, `summary`, `category`, `hidden`, or `aliases`.

An `invocation` getter that only puts `runner.executableName` in front of a fixed text does not count as computed.

Both forms extend `Command<O, T>` and can be mixed in one tree. When the person chose `CommandImpl`, a command with a getter that is computed at run time still extends `BridgeCommand`.

A `BridgeCommand` reads these getters once, when the command is first used, and keeps the result. That suits a text that is computed once. A command whose texts must change while the program runs, such as between two runs of one runner, also overrides `usageDefinition`, and `aliasesDefinition` for its aliases, so that each read builds the definition from the getters again. The getters stay, for the code that reads them.

The rest of this file applies to both forms, except where a table has a column for each.

## Port a runner

1. Write one option enum for the global options and one for each command that has options. See [Where the options of a command go](#where-the-options-of-a-command-go).
2. Turn each option that the runner tests in order to skip the command into an action option. See [Runner overrides](#runner-overrides).
3. Turn the other code of the runner overrides into middlewares.
4. Port the command classes, leaf commands first. See [Commands](#commands).
5. Port the runner. Go through every row of the table in [The runner](#the-runner). Two rows have no argument in `args` and are easy to miss: `canRunAsLeafCommand`, and the `parserSettings` for `--`.
6. Port the entry point. See [The entry point](#the-entry-point).
7. Run the program with `--help`. A mistake in a definition shows only when the runner runs.

## Type arguments

`CommandRunner<T>` and `Command<T>` become `CommandRunner<O, T>` and `Command<O, T>`.

- `O` is the option enum of the runner or the command. It is `OptionDefinition` when there are no options.
- `T` is the result type, as before. It is the same for the runner and all its commands.
- A runner without a type argument had `dynamic`. Use `void` when no caller reads the result of `run`, and otherwise the type that the callers expect.
- Write both type arguments on every `CommandRunner`, `CommandImpl.branch`, and `CommandImpl.leafWithRunFunction`. Inferred type arguments can fail with a `TypeError` when the program runs.

## The runner

| `args` | `config` |
|---|---|
| `CommandRunner<T>(name, description)` | `CommandRunner<GlobalOption, T>(name, description, ...)` |
| Run without arguments, the runner printed its usage and returned null. | `canRunAsLeafCommand: true`. Without it, a command line without a command is a usage error. |
| Parsing stopped at a standalone `--`. | `parserSettings: const ParserSettings(doubleDashHandling: DoubleDashHandling.passThroughRest)`, when a command reads `rest`. See [Arguments of a command](#arguments-of-a-command). |
| `usageLineLength: n` | `usageOutput: UsageOutputHandler(usageSettings: UsageSettings(usageLineLength: n))` |
| `suggestionDistanceLimit: n` | `parserSettings: ParserSettings(suggestionDistanceLimit: n)` |
| `argParser.addFlag(...)` and the other `add` calls on the runner | `globalOptions: GlobalOption.values` |
| `addCommand(command)` | An entry of `subcommands:`. In a runner subclass that stays: `addSubcommand(command)`. |
| `usageFooter` override | `rootFooter:` |
| `invocation` override | `invocation:`. It is the whole text after `Usage: `, with the name of the executable. |
| `run(args)` | `run(args)`. It also takes `env:` and `provider:`. |
| `printUsage()` | `usageOutput.printUsage(runner)` |
| `usageException(message)` | `throw CommandUsageException(message, runner)` |
| `usage`, `executableName` | Unchanged |
| `description` | `usageDefinition.description` |
| `commands`, `argParser` | See [The command tree](#the-command-tree). |

A runner has one `parserSettings` and one `usageOutput`. Put the settings of both in one object each.

The runner has the built-in command `completion`, which installs shell completion. Leave it enabled, and name it in the report. `completion: const CompletionSettings(hideCommand: true)` leaves it out of the usage, and `CompletionSettings.disabled` turns it off.

**With the form `CommandImpl`,** a function builds the runner and all its commands, and the runner subclass goes away. The entry point and the tests both call that function. It takes what differs between them as parameters: an object that the old constructor took, and the sinks for the tests.

**With the form `BridgeCommand`,** the runner subclass stays. Its constructor passes these arguments to `super` and calls `addSubcommand`. The middlewares are in the `super` call too, and they can use the parameters of the constructor.

A runner class that the package exports is public API (group H). With the form `CommandImpl` it becomes a function: list that in the report. Where code outside the package creates the runner by its class name, the class may stay with either form.

## Runner overrides

The runner of `config` has no `runCommand(ArgResults)` to override. Logic for all commands is in middlewares, and an option that runs like a command is an action option.

| Override in the runner subclass | Becomes |
|---|---|
| `runCommand`: a test of an option, then an early return, such as `--version` | An action option. It is a value of `GlobalOption`. Its `run` returns what the early return returned. |
| `runCommand`: code before `super.runCommand` | `Middlewares.onBeforeRun` on the runner |
| `runCommand`: code after it, or in a `finally` | `Middlewares.onReturn`, or `Middlewares.onFinally` |
| `runCommand`: a `try` with `catch` around it | `Middlewares.onError` on the runner, as its first middleware |
| `run`: the same kinds of code around `super.run` | The same middlewares, for code that is about the run of a command. A middleware does not run when the command line has a usage error, and the code around `super.run` did. Code that must run then too, such as a `finally` that releases a resource, stays in a `run` override where the runner subclass stays, and otherwise moves to the caller of `run`, around the call. Code that changes the list of arguments is placed in the same way. |
| `parse` | Remove the override. Code that changes the list of arguments moves to the caller of `run`. A check of the parsed results becomes a definition where one exists: [options.md](options.md#checks-that-become-definitions). Otherwise it becomes a `Middlewares.onBeforeRun` on the runner that throws a `CommandUsageException`. |
| `printUsage`, to send the usage somewhere else | `OutputSinks`: see [The entry point](#the-entry-point). |

Before:

```dart
@override
Future<int?> runCommand(ArgResults topLevelResults) async {
  if (topLevelResults.flag('version')) {
    print('dgit 1.0.0');
    return 0;
  }
  logger = Logger(verbose: topLevelResults.flag('verbose'));
  try {
    return await super.runCommand(topLevelResults);
  } on AppException catch (e) {
    stderr.writeln('Error: ${e.message}');
    return 1;
  }
}
```

After, as arguments of the runner. `VersionOption` is the action option, as in [A complete example](#a-complete-example):

```dart
middlewares: [
  Middlewares.onError((error, stackTrace, context) {
    if (error is! AppException) {
      Error.throwWithStackTrace(error, stackTrace);
    }
    stderr.writeln('Error: ${error.message}');
    return 1;
  }),
  Middlewares.onBeforeRun((context) {
    final verbose = context.config.value(GlobalOption.verbose);
    context.provider.store(Logger(verbose: verbose));
  }),
],
```

- **The result of an action option.** The `run` of an action option returns what the old early return returned, so that `runner.run` gives the same result as before. Its return type is the type parameter `R`, which is the result type of the runner when the option runs, so the value needs a cast: `return 0 as R?;`. It returns null where the old code returned null.
- **Error mapping.** The `onError` middleware maps the exceptions that the old `catch` caught, and rethrows every other error unchanged with `Error.throwWithStackTrace`. A `UsageException` then goes on to the framework, which prints it. The returned value is the result of `run`.
- **Order.** The `onError` middleware is first, so that it also maps the errors of the middlewares after it.

A middleware of the runner runs for the same command lines as the code in `runCommand` did, with four exceptions. [behavior-changes.md](behavior-changes.md#which-command-lines-reach-which-code) has the table.

- **Guards.** A guard is one early return at the top of a middleware. Keep it as simple as the middleware allows: most middlewares take no guard or one line. The logger middleware above stores an object from an option that has a default, which is harmless for every command line, so it has none.
- **Action options.** The code after the early return of an option test did not run for that option. A middleware runs for every action option. A middleware that writes output, prompts, or checks something returns for the action option that replaced the test: `if (context.provider.fetch<CommandLineRun>().actionOption is VersionOption) return;`. Test for that option, because `actionOption != null` is also true for `--help`, and the old code ran for `--help`.
- **Completion requests.** A middleware also runs when the shell completes an option value. One that writes output or does slow work returns at once: `if (context.runMode == CommandRunMode.completion) return;`. Stdout carries the completion response then.
- **Usage errors.** A middleware does not run when the command line has a usage error. `runCommand` ran before an unknown command and a missing subcommand were reported. This is a forced change.
- **Missing mandatory values.** `--help` and action options run on a command line that lacks a mandatory option. A middleware that reads a mandatory option skips the read when `run.hasUsageErrors` is true: `config-commands`, `references/middlewares.md`, "Reach and guards". A read of an option that has a default, or that is read with `optionalValue`, needs no such guard.

### Fields of the runner

A runner of `config` holds definitions only. What a run creates is on the `CommandContext`.

| Field of the runner subclass | Becomes |
|---|---|
| A copy of a global option, such as `verbose = topLevelResults.flag('verbose')` | Remove it. Each reader reads the option: `context.root().config.value(GlobalOption.verbose)`. |
| An object that is created from the options during a run, such as a logger or a client | The middleware creates it and stores it: `context.provider.store(logger)`. Each reader fetches it: `context.provider.fetch<Logger>()`. |
| An object that exists before `run`, such as one that the constructor took | A parameter of the function that builds the runner, or of the constructor of the runner subclass that stays. A middleware that needs it uses the parameter. |

A command that reached the runner for such a field, as in `(runner as MyRunner).logger`, reads the context instead.

A top-level variable that `runCommand` assigned keeps working: the middleware assigns it.

## Commands

| `args` | With `CommandImpl` | With `BridgeCommand` |
|---|---|---|
| `class X extends Command<T>` | `class X extends CommandImpl<XOption, T>` | `class X extends BridgeCommand<XOption, T>` |
| The getters `name` and `description` | `name:` and `description:` of the `super` constructor | Unchanged |
| The getters `summary`, `category`, `usageFooter`, `hidden`, `aliases`, `suggestionAliases` | The `super` parameters of the same names | Unchanged |
| `invocation` override | `invocation:`. See below. | Unchanged, apart from its text. See below. |
| `argParser.addFlag(...)` and the other `add` calls | `options:` or `persistentOptions:` of the `super` constructor | The same |
| `addSubcommand(command)` in the constructor | `subcommands:` | Unchanged |
| A branch command class: subcommands and no `run` | `CommandImpl.branch<XOption, T>(name:, description:, persistentOptions:, subcommands:)`, in the function that builds the tree. The class goes away. Its option enum stays in its file. | The class stays and gets a `run` that throws, as below. |
| `run()` | `run(CommandContext<XOption, T> context)` | The same |
| `argResults`, `globalResults` | See [Reads in a command](#reads-in-a-command). | The same |
| `takesArguments`, an `argParser` override | See [Arguments of a command](#arguments-of-a-command). | The same |
| `usageException(message)` | `throw CommandUsageException(message, this)` | Unchanged |
| `printUsage()` | `runner.usageOutput.printUsage(this)` | Unchanged |
| `usage` | Unchanged | Unchanged |
| `runner`, which was nullable | `runner`, not nullable. Remove the `!`. | The same |
| `parent`, which was nullable | `parent` throws without a parent. Test `hasParent` first. | The same |

**`invocation`.** In `args` it was the whole usage line: `dgit remote add <name> <url>`. In `config` it is the name of the command and its arguments, without the names of the executable and the parent commands: `add <name> <url>`. Without it, the framework generates the synopsis from the options.

- Remove an `invocation` that says no more than the generated synopsis does.
- Keep one that names words which the command reads from `remainingPosArgs`, such as `add [options] <text>...`. The generated synopsis does not show those words.
- A command that reads `remainingPosArgs` and had no `invocation` showed `[arguments]` in its usage line. Give it an `invocation:` that names the words, such as `add <tag>...`.

**`run` of a branch command.** `run` is abstract in `Command`. A branch command is never run: a command line that ends at it is a usage error. A branch command class that stays gets this `run`:

```dart
@override
FutureOr<int?> run(CommandContext<StashOption, int> context) =>
    throw UnsupportedError('The branch command $name is never run.');
```

When the project has a base command class, the base class has that `run` once, and the leaf commands override it.

**`hidden` of a branch command.** In `args`, a branch command was hidden when all its subcommands were hidden. Give such a command `hidden: true`.

**A base command class** of the project becomes generic in the option type. A command without options extends it as `AppCommand<OptionDefinition>`. Its constructor passes on the parameters that its subclasses use, each as a `super.` parameter with the name that it has in `CommandImpl` or `BridgeCommand`:

```dart
// With the form CommandImpl.
abstract class AppCommand<O extends OptionDefinition>
    extends CommandImpl<O, int> {
  AppCommand({
    required super.name,
    required super.description,
    super.aliases,
    super.options,
  });
}

// With the form BridgeCommand.
abstract class AppCommand<O extends OptionDefinition>
    extends BridgeCommand<O, int> {
  AppCommand({super.options, super.persistentOptions});
}
```

- Code that the base class runs around the work of its subclasses may stay there. It takes the context and passes it on.
- A base class that is left with only its constructor stays. Removing it is not part of the migration.
- A getter of the base class that reached the runner for an object of the run, such as `Logger get logger => (runner as MyRunner).logger`, cannot stay: the object is on the context now. Replace it by an extension on `CommandContext`, and change its readers from `logger` to `context.logger`:

```dart
extension AppContext<O extends OptionDefinition, T> on CommandContext<O, T> {
  Logger get logger => provider.fetch<Logger>();
}
```

## Where the options of a command go

| Parser in `args` | Parameter in `config` |
|---|---|
| `argParser` of the runner | `globalOptions:` of the runner |
| `argParser` of a command without subcommands | `options:` |
| `argParser` of a command with subcommands | `persistentOptions:` |

`args` accepted the options of a command also after its subcommands: `dgit stash --ref r save` and `dgit stash save --ref r` were the same. In `config` that is true for global options and persistent options. The `options:` of a command are valid only directly after that command, so the options of a branch command are its `persistentOptions:`.

- **No help flag.** Every command has `--help` and `-h` built in. Define no option of that name.
- **Positional options.** Global and persistent options have no `argPos`. A command with subcommands has no positional options.
- **Mandatory options of the runner or a branch command.** `args` checked a mandatory option only when a command read it. `config` checks it for every command line that goes through that command. Keep `mandatory: true` when every command below reads the option. Otherwise leave it optional, and let each command that needs it throw a `CommandUsageException` when the value is null.
- **The same name on two levels.** A subcommand option with the name of a parent option shadows it after the subcommand, as in `args`. Leave both definitions.

## Reads in a command

| `args` | `config` |
|---|---|
| `argResults!.flag('x')` and the other reads | `context.config.value(XOption.x)`, as in [options.md](options.md#reads) |
| `globalResults!` | `context.root().config` |
| `parent!.argResults!` | `context.prev!.config` |
| `argResults!.rest` | See [Arguments of a command](#arguments-of-a-command). |
| `argResults!.name` | `context.command.name`. It is the name of the command, also when the user wrote an alias. `argResults.name` was the alias then. |
| `topLevelResults.command?.name` | `context.root().next?.command.name`, which is the name and not the alias in the same way |
| `topLevelResults.arguments` | `context.provider.fetch<OriginalCommandLine>().args` |

`argResults` and `globalResults` were fields of the command. The context is a parameter of `run`. A method of the command that read those fields takes the context, or the values that it needs, as a parameter.

When several commands read the same global options, the extension on `CommandContext` gives them names:

```dart
bool get verbose => root().config.value(GlobalOption.verbose);
```

## Arguments of a command

| `args` | `config` |
|---|---|
| The command reads `argResults!.rest` | [options.md](options.md#positional-arguments). The positional options are in `options:`. For `remainingPosArgs`: `ignoreUnexpectedPositionalArgs: true` in the `super` constructor of a `CommandImpl`, or an override of that getter in a `BridgeCommand`. |
| The command does not read `rest` | Nothing. Extra words are a usage error. |
| `takesArguments => false` | Remove it. That is the behavior now. |
| A user wrote `--` before the words that are not options | `DoubleDashHandling.passThroughRest` in the `parserSettings` of the runner. The command reads the words after `--` as it reads the other positional words. |
| `argParser => ArgParser.allowAnything()` | An override `bool get passThroughArgs => true;`. Everything after the command name is in `context.config.remainingPosArgs`, unparsed. Such a command has no options and no subcommands. |
| `argParser => ArgParser(usageLineLength: n)` | `UsageSettings(usageLineLength: n)` on the runner. See [The runner](#the-runner). |
| `argParser => ArgParser(allowTrailingOptions: false)` | No equivalent. See [behavior-changes.md](behavior-changes.md#no-equivalent). |

## Usage errors

| `args` | `config` |
|---|---|
| `usageException(message)` in a command | See [Commands](#commands). |
| `throw UsageException(message, usage)` | `throw CommandUsageException(message, command)`. The framework prints the usage of that command. |
| A class of the project that extends `UsageException` | It extends `CommandUsageException`: `config-commands`, `references/output-and-errors.md`. |
| `on ArgumentError`, for a mandatory option that is missing | Remove it. The framework reports it before any command runs. |

The message of a `CommandUsageException` that a command throws is printed as it is. Only the messages of the framework start with the name of the command.

## The entry point

Before:

```dart
Future<void> main(List<String> args) async {
  try {
    exitCode = await DgitRunner().run(args) ?? 0;
  } on UsageException catch (e) {
    stderr.writeln(e);
    exitCode = 64;
  }
}
```

After:

```dart
Future<void> main(List<String> args) async {
  try {
    exitCode = await buildRunner().run(args) ?? 0;
  } on UsageException {
    // The framework has already printed the error and the usage.
    exitCode = 64;
  }
}
```

- **Import.** `UsageException` comes from `package:config/config.dart` now.
- **Printing.** The framework prints a usage error and the usage of the command before `run` throws. Remove the code that printed the exception. Keep the exit code.
- **Streams.** Help goes to stdout and usage errors go to stderr. When the old entry point printed usage errors to stdout, say so in the report. A program whose callers read them from stdout gets `usageOutput: UsageOutputHandler(sinks: OutputSinks(err: stdout))`.
- **Other destinations.** Code that sent the usage or the errors to a logger sets `OutputSinks(out:, err:)` with sinks of that logger.
- **Printing after `run`.** A completion response must be the only output on stdout. An entry point that prints after `run` returns, such as the result of the command, sets `completion: const CompletionSettings(exitAfterResponse: true)`.
- **Other exceptions.** A `catch` of the project's own exceptions around `run` stays as it is.

## The command tree

| `args` | `config` |
|---|---|
| `runner.commands`, a map with an extra key for each alias | `runner.subcommands`, a list with one entry for each command |
| `command.subcommands['x']` | `command.subcommands.singleWhere((c) => c.name == 'x')`. The map also had a key for each alias. Where `x` may be an alias, the test also includes `c.aliasesDefinition.aliases.contains('x')`. |
| The map of the runner had the `help` command. The maps of the commands had no built-in commands. | Each list has a built-in `help` command, and the list of the runner has `completion`. Skip the ones that the old reader did not see. |
| `command.description`, `summary`, `category`, `hidden`, `aliases`, read from outside the command | On a `BridgeCommand`: unchanged. On any command: `command.usageDefinition.description` and its other fields, and `command.aliasesDefinition.aliases`. |
| `command.argParser.options` | `command.allOptions()`. On the runner it includes the built-in `--help`. |

## Parser commands

A program that calls `ArgParser.addCommand` and tests `results.command` becomes a runner too:

| `args` | `config` |
|---|---|
| The top parser | A `CommandRunner`. Its options are the `globalOptions:`. |
| `parser.addCommand('commit')` and the options of the parser that it returns | A command with the name `commit`. Use `CommandImpl.leafWithRunFunction<CommitOption, T>(name:, description:, options:, run:)` when the code of the command is a function, and a class otherwise. |
| The `switch` on `results.command?.name` | Remove it. The `run` of each command calls the code of its case. |
| The code for `results.command == null` | By what it did. It printed the usage to stdout and ended without an error: `canRunAsLeafCommand: true` on the runner. It reported a usage error: nothing, that is the default. Anything else, such as the usage on stderr with an exit code of its own, or work of its own: a runner subclass with `canRunAsLeafCommand: true` that overrides `runAsLeaf` with that code. |
| Hand-written code for `help` and for unknown commands | Remove it. Both are built in. |

`addCommand` had no description. Write one line for each command from the docs or the comments of the program, and list those lines in the report.

## Tests

| Old test | New test |
|---|---|
| Creates the runner | Calls the function that builds the runner, or creates the runner subclass. One runner serves every test: it holds no state of a run. |
| `runner.run([...])` | `runner.run([...], env: const {})`. Without `env`, `run` reads the environment of the machine. |
| Captures `print` in a zone to read the help text | The framework does not write with `print`. Give the runner sinks: `usageOutput: UsageOutputHandler(sinks: OutputSinks(out: buffer, err: buffer))` with a `StringBuffer`, and `completion: CompletionSettings(sinks: ...)`. The function that builds the runner, or the constructor of the runner subclass, takes the sinks as parameters. Output that the commands themselves print is captured as before. |
| `throwsA(isA<UsageException>())` | The same line, with `UsageException` from `package:config/config.dart`. The usage error is also in the `err` sink. |
| An expected message of `args` | The message of `config`, which starts with the name of the command. [behavior-changes.md](behavior-changes.md#messages) has both. |
| An expected message of the application's own `usageException` | Unchanged. It has no prefix. |
| An expected usage text | The new text, taken from the migrated program. |
| Reads `command.argResults` after the run | Reads what the command printed or returned. |

Add one test that runs `['--help']`, unless one exists. It checks every definition of the tree.

The rules for a test of a syntax or a message that changed are in [options.md](options.md#tests). The skill `config-commands`, `references/testing.md`, has complete tests.

## A complete example

Before:

```dart
import 'dart:io';

import 'package:args/args.dart';
import 'package:args/command_runner.dart';

class DgitRunner extends CommandRunner<int> {
  DgitRunner() : super('dgit', 'Distributed version control.') {
    argParser
      ..addFlag('verbose', abbr: 'v', negatable: false, help: 'Print more.')
      ..addFlag('version', negatable: false, help: 'Print the version.');
    addCommand(CommitCommand());
    addCommand(StashCommand());
  }

  bool verbose = false;

  @override
  Future<int?> runCommand(ArgResults topLevelResults) async {
    if (topLevelResults.flag('version')) {
      print('dgit 1.0.0');
      return 0;
    }
    verbose = topLevelResults.flag('verbose');
    return super.runCommand(topLevelResults);
  }
}

class CommitCommand extends Command<int> {
  CommitCommand() {
    argParser
      ..addFlag('all', abbr: 'a', help: 'Stage all changes.')
      ..addOption('message', abbr: 'm', mandatory: true, help: 'The message.');
  }

  @override
  String get name => 'commit';

  @override
  String get description => 'Record changes to the repository.';

  @override
  List<String> get aliases => ['ci'];

  @override
  int run() {
    final all = argResults!.flag('all');
    final message = argResults!.option('message')!;
    final paths = argResults!.rest;
    if ((runner! as DgitRunner).verbose) print('Committing $paths');
    // ...
    return 0;
  }
}

class StashCommand extends Command<int> {
  StashCommand() {
    argParser.addOption('ref', defaultsTo: 'stash', help: 'The stash ref.');
    addSubcommand(StashSaveCommand());
  }

  @override
  String get name => 'stash';

  @override
  String get description => 'Stash changes.';
}

class StashSaveCommand extends Command<int> {
  StashSaveCommand() {
    argParser.addFlag('keep-index', help: 'Keep the index.');
  }

  @override
  String get name => 'save';

  @override
  String get description => 'Save a stash.';

  @override
  bool get takesArguments => false;

  @override
  int run() {
    final keepIndex = argResults!.flag('keep-index');
    final ref = parent!.argResults!.option('ref');
    // ...
    return 0;
  }
}

Future<void> main(List<String> args) async {
  try {
    exitCode = await DgitRunner().run(args) ?? 0;
  } on UsageException catch (e) {
    stderr.writeln(e);
    exitCode = 64;
  }
}
```

After, with the form `CommandImpl`:

```dart
import 'dart:async';
import 'dart:io';

import 'package:config/command.dart';
import 'package:config/config.dart';

class VersionOption extends FlagOption with ActionOptionMixin<bool> {
  const VersionOption()
    : super(
        argName: 'version',
        negatable: false,
        helpText: 'Print the version.',
      );

  @override
  FutureOr<R?> run<O extends OptionDefinition, R>(
    CommandContext<O, R> context,
  ) {
    print('dgit 1.0.0');
    return 0 as R?;
  }
}

enum GlobalOption<V extends Object> implements OptionDefinition<V> {
  verbose(
    FlagOption(
      argName: 'verbose',
      argAbbrev: 'v',
      negatable: false,
      defaultsTo: false,
      helpText: 'Print more.',
    ),
  ),
  version(VersionOption());

  const GlobalOption(this.option);

  @override
  final ConfigOptionBase<V> option;
}

enum CommitOption<V extends Object> implements OptionDefinition<V> {
  all(
    FlagOption(
      argName: 'all',
      argAbbrev: 'a',
      defaultsTo: false,
      helpText: 'Stage all changes.',
    ),
  ),
  message(
    StringOption(
      argName: 'message',
      argAbbrev: 'm',
      mandatory: true,
      helpText: 'The message.',
    ),
  );

  const CommitOption(this.option);

  @override
  final ConfigOptionBase<V> option;
}

enum StashOption<V extends Object> implements OptionDefinition<V> {
  ref(
    StringOption(
      argName: 'ref',
      defaultsTo: 'stash',
      helpText: 'The stash ref.',
    ),
  );

  const StashOption(this.option);

  @override
  final ConfigOptionBase<V> option;
}

enum StashSaveOption<V extends Object> implements OptionDefinition<V> {
  keepIndex(
    FlagOption(
      argName: 'keep-index',
      defaultsTo: false,
      helpText: 'Keep the index.',
    ),
  );

  const StashSaveOption(this.option);

  @override
  final ConfigOptionBase<V> option;
}

class CommitCommand extends CommandImpl<CommitOption, int> {
  CommitCommand()
    : super(
        name: 'commit',
        description: 'Record changes to the repository.',
        aliases: ['ci'],
        invocation: 'commit [options] [<path>...]',
        options: CommitOption.values,
        ignoreUnexpectedPositionalArgs: true,
      );

  @override
  int run(CommandContext<CommitOption, int> context) {
    final all = context.config.value(CommitOption.all);
    final message = context.config.value(CommitOption.message);
    final paths = context.config.remainingPosArgs;
    if (context.root().config.value(GlobalOption.verbose)) {
      print('Committing $paths');
    }
    // ...
    return 0;
  }
}

class StashSaveCommand extends CommandImpl<StashSaveOption, int> {
  StashSaveCommand()
    : super(
        name: 'save',
        description: 'Save a stash.',
        options: StashSaveOption.values,
      );

  @override
  int run(CommandContext<StashSaveOption, int> context) {
    final keepIndex = context.config.value(StashSaveOption.keepIndex);
    final ref = context.prev!.config.value(StashOption.ref);
    // ...
    return 0;
  }
}

CommandRunner<GlobalOption, int> buildRunner() {
  return CommandRunner<GlobalOption, int>(
    'dgit',
    'Distributed version control.',
    globalOptions: GlobalOption.values,
    canRunAsLeafCommand: true,
    parserSettings: const ParserSettings(
      doubleDashHandling: DoubleDashHandling.passThroughRest,
    ),
    subcommands: [
      CommitCommand(),
      CommandImpl.branch<StashOption, int>(
        name: 'stash',
        description: 'Stash changes.',
        persistentOptions: StashOption.values,
        subcommands: [StashSaveCommand()],
      ),
    ],
  );
}

Future<void> main(List<String> args) async {
  try {
    exitCode = await buildRunner().run(args) ?? 0;
  } on UsageException {
    // The framework has already printed the error and the usage.
    exitCode = 64;
  }
}
```

What became of each piece:

- The `--version` test in `runCommand` is the action option `VersionOption`. It returns 0, as the test did.
- The field `verbose` is gone. `CommitCommand` reads the global option from the context.
- `runCommand` has no other code, so the runner has no middleware and needs no subclass.
- `dgit` without arguments still prints the usage, because of `canRunAsLeafCommand`.
- `--ref` of the branch command `stash` is a persistent option, so `dgit stash save --ref r` still works.
- `CommitCommand` read `rest`. It has `ignoreUnexpectedPositionalArgs`, and an `invocation` that names the paths where the usage line had `[arguments]`. The runner has `passThroughRest`.
- `takesArguments => false` of `StashSaveCommand` is gone.
- `mandatory: true` of `--message` is unchanged. A missing message was an uncaught `ArgumentError`, and is a usage error now.

After, with the form `BridgeCommand`. The action option and the option enums are the same. The entry point creates a `DgitRunner`, as before.

```dart
class DgitRunner extends CommandRunner<GlobalOption, int> {
  DgitRunner()
    : super(
        'dgit',
        'Distributed version control.',
        globalOptions: GlobalOption.values,
        canRunAsLeafCommand: true,
        parserSettings: const ParserSettings(
          doubleDashHandling: DoubleDashHandling.passThroughRest,
        ),
      ) {
    addSubcommand(CommitCommand());
    addSubcommand(StashCommand());
  }
}

class CommitCommand extends BridgeCommand<CommitOption, int> {
  CommitCommand() : super(options: CommitOption.values);

  @override
  String get name => 'commit';

  @override
  String get description => 'Record changes to the repository.';

  @override
  List<String> get aliases => ['ci'];

  @override
  String get invocation => 'commit [options] [<path>...]';

  @override
  bool get ignoreUnexpectedPositionalArgs => true;

  @override
  int run(CommandContext<CommitOption, int> context) {
    final all = context.config.value(CommitOption.all);
    final message = context.config.value(CommitOption.message);
    final paths = context.config.remainingPosArgs;
    if (context.root().config.value(GlobalOption.verbose)) {
      print('Committing $paths');
    }
    // ...
    return 0;
  }
}

class StashCommand extends BridgeCommand<StashOption, int> {
  StashCommand() : super(persistentOptions: StashOption.values) {
    addSubcommand(StashSaveCommand());
  }

  @override
  String get name => 'stash';

  @override
  String get description => 'Stash changes.';

  @override
  FutureOr<int?> run(CommandContext<StashOption, int> context) =>
      throw UnsupportedError('The branch command $name is never run.');
}
```

`StashSaveCommand` changes in the same way as `CommitCommand`.
