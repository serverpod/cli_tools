[![Serverpod Config banner](https://github.com/serverpod/cli_tools/raw/main/misc/images/banner-config.jpg)](https://github.com/serverpod/serverpod)

# Config command framework

The command framework of the config package builds a command line application
from a tree of commands. Each command has its own typed options, whose values
come from the command line, environment variables, and configuration files.
Help, usage errors, and shell completion are built in.

```dart
import 'package:config/command.dart';
import 'package:config/config.dart';
```

Its `CommandRunner` and `Command` classes resemble those of the `args` package,
but they are redesigned and rewritten from scratch. The options are those of
the config library, which the [main README](README.md) describes.

**Contents**

- [Overview](#overview)
- [Getting started](#getting-started)
- [Main concepts](#main-concepts)
  - [Commands](#commands)
  - [Options](#options)
  - [Middlewares](#middlewares)
  - [Action options](#action-options)
  - [Help and usage text](#help-and-usage-text)
  - [Errors and exit codes](#errors-and-exit-codes)
- [Shell completion](#shell-completion)
- [Advanced concepts](#advanced-concepts)
  - [Incomplete command lines](#incomplete-command-lines)
  - [Extra arguments and `--`](#extra-arguments-and---)
  - [Pass-through commands](#pass-through-commands)
- [Testing](#testing)
- [Coming from `package:args`](#coming-from-packageargs)
- [Skills and further reading](#skills-and-further-reading)

## Overview

The main features are:

- A tree of commands, where each command has its own typed options.
  - The values come from arguments, environment variables, and configuration
    files, with the same types, validation, and error messages everywhere.
- Persistent options: an option of a command can be valid across all its
  subcommands. Global options are the persistent options of the root command.
- Middlewares: setup, teardown, checks, and error mapping wrap the commands
  they apply to, without subclassing the runner.
- Action options, such as `--version`: written as an option, run like a command.
- Help and usage text generated from the definitions, with a proper invocation
  synopsis.
- Built-in shell completion for Bash, Zsh, Fish, PowerShell, and Carapace.
  - End users install it once with `mytool completion install`.
  - It is type sensitive, and custom completion is easy to add.
  - No setup or maintenance work for CLI developers.
- Consistent error handling.
  - Mistakes in the definitions fail fast, before anything runs.
  - All mistakes on a command line are collected and reported together.
- Easy to test: a runner holds no state of a run, so one runner serves any
  number of runs.

### Design principles

**Definitions are static, runs are dynamic.**
The command tree, the options, the middlewares, and the output settings are
defined once. A run does not change them. Everything that belongs to one run,
the resolved option values and the objects that commands share, is on the
`CommandContext` that the run passes along. This makes the command code
reentrant and simple to test.

**Composition over inheritance.**
Logic that serves several commands goes in middlewares, not in overridden
methods of the runner. A middleware has one responsibility, is attached to the
command it applies to, and composes with the others in a well-defined order.

**Validate first, then run.**
The whole command line is resolved and validated before the first middleware
or command runs. No command starts on input that is invalid, and the user gets
all errors at once instead of one at a time.

**Every command owns its options.**
Each command on the command line gets its own typed `Configuration`. Where an
option may be written on the command line follows from which command defines
it, and a command reads the options of the commands before it explicitly.

**Generated, not maintained.**
Help, the invocation synopsis, error messages, and shell completion all derive
from the same definitions that run the commands, so they cannot drift apart.

## Getting started

A complete program with one global option and one command:

```dart
import 'dart:io';

import 'package:config/command.dart';
import 'package:config/config.dart';

enum GlobalOption<V extends Object> implements OptionDefinition<V> {
  verbose(
    FlagOption(
      argName: 'verbose',
      argAbbrev: 'v',
      negatable: false,
      defaultsTo: false,
      helpText: 'Print more.',
    ),
  );

  const GlobalOption(this.option);

  @override
  final ConfigOptionBase<V> option;
}

enum GreetOption<V extends Object> implements OptionDefinition<V> {
  name(
    StringOption(
      argName: 'name',
      argPos: 0,
      mandatory: true,
      helpText: 'Who to greet.',
    ),
  ),
  times(
    IntOption(
      argName: 'times',
      envName: 'GREET_TIMES',
      defaultsTo: 1,
      min: 1,
      helpText: 'How many times.',
    ),
  );

  const GreetOption(this.option);

  @override
  final ConfigOptionBase<V> option;
}

class GreetCommand extends CommandImpl<GreetOption, int> {
  GreetCommand()
    : super(
        name: 'greet',
        description: 'Greets someone.',
        options: GreetOption.values,
      );

  @override
  int run(final CommandContext<GreetOption, int> context) {
    final name = context.config.value(GreetOption.name);
    final times = context.config.value(GreetOption.times);
    final verbose = context.root().config.value(GlobalOption.verbose);

    for (var i = 0; i < times; i++) {
      print('Hello $name');
    }
    if (verbose) print('Greeted $times time(s).');
    return 0;
  }
}

Future<void> main(final List<String> args) async {
  final runner = CommandRunner<GlobalOption, int>(
    'mytool',
    'An example tool.',
    globalOptions: GlobalOption.values,
    subcommands: [GreetCommand()],
  );

  try {
    exitCode = await runner.run(args) ?? 0;
  } on UsageException {
    // The error and the usage have already been printed.
    exitCode = 1;
  }
}
```

The options are defined as enums, the declarative style that the
[main README](README.md#usage) introduces. All of this now works:

```sh
mytool greet World --times 2       # prints "Hello World" twice
mytool greet --name World          # a positional option can also be named
mytool -v greet World              # a global option is valid here...
mytool greet World -v              # ...and here
GREET_TIMES=3 mytool greet World   # the value comes from the environment
mytool greet --help                # so does `mytool help greet`
mytool completion install          # installs shell completion
```

The usage text is generated from the definitions:

```
$ mytool greet --help
Greets someone.

Usage: mytool greet <name> [--times=<integer>]

Options:
-h, --help     Print this usage information.
{0}, --name    Who to greet.
               (mandatory)
--times        How many times.
               env "GREET_TIMES"
               integer
               values: [1 - ] (defaults to "1")

Run "mytool help" to see global options.
```

And a faulty command line reports everything that is wrong with it, followed
by the usage of the command:

```
$ mytool greet --times 0
greet: Invalid value for option "--times" <integer>: 0 is below the minimum (1)
greet: Option "--name" is mandatory.

Greets someone.

Usage: mytool greet <name> [--times=<integer>]
…
```

See [example/command_example.dart](example/command_example.dart) for a larger
example with a branch command, middlewares, and objects on the provider.

## Main concepts

### Main classes

- `CommandRunner` is the root command and represents the executable. It holds
  the global options and the settings, and `run(args)` runs a command line.
- `Command` is a named task. A *leaf* command does its work in `run`. A
  *branch* command has subcommands. `CommandImpl` is the class to extend.
- `CommandContext` is what a command is run with: the resolved `config` of its
  options, links to the contexts of the other commands on the line, and the
  `provider` of shared objects.
- `CommandMiddleware` wraps the run of everything below the command that it is
  attached to.
- `ContextProvider` is a type-keyed store for the objects that middlewares and
  commands share during one run.

### How a command line is run

A run has three phases, each with its own kind of error:

| Phase | What happens | When it fails |
|---|---|---|
| 1. Validation | The definitions of all commands and options are checked for consistency. | A `ConfigDefinitionError` is thrown. This is a programming error. |
| 2. Resolution | The command line is parsed. The configuration of each command on it is resolved from arguments, environment variables, and configuration files. | All errors are printed together with the usage of the command, and a `UsageException` is thrown. This is a user error. |
| 3. Execution | The middlewares of the commands on the line run, and then the last command. | The exception propagates to the caller of `run`, unless a middleware handles it. |

Resolution produces one `CommandContext` for each command on the line, linked
from the root to the last command. Execution then nests them. For
`mytool db migrate`, where `migrate` is a subcommand of `db`:

```
middlewares of mytool
└── middlewares of db
    └── middlewares of migrate
        └── migrate.run(context)
```

Only the last command on the line runs. The commands before it contribute
their options and their middlewares. The result of `runner.run` is what the
outermost middleware returns, which normally is the result of the last command.

### Commands

There are several ways to define a command:

| Form | Use |
|---|---|
| `class GreetCommand extends CommandImpl<GreetOption, int>` | The standard form. Name, description, and options go to the `super` constructor, and the work in `run`. |
| `CommandImpl.leafWithRunFunction<O, T>(name:, description:, options:, run:)` | A small command without a class of its own. |
| `CommandImpl.branch<O, T>(name:, description:, persistentOptions:, subcommands:, middlewares:)` | A command that groups subcommands. |
| `class GreetCommand extends BridgeCommand<GreetOption, int>` | Code that comes from `package:args`, where name, description, and aliases are getters. |

Good to know:

- **Type arguments.** `O` is the option type of the command, typically its
  option enum, or `OptionDefinition` for a command without options. `T` is the
  result type, which is the same for the runner and all its commands. Using
  `int` lets the commands return the exit code. Write the type arguments out,
  as in `CommandRunner<GlobalOption, int>(...)`: Dart cannot always infer
  them, which shows as a `TypeError` when the program runs.
- **Result.** `runner.run` returns `T?`. It is null after `--help` and after
  completion output, where no command has run.
- **Branch commands.** A command with subcommands does not run on its own: a
  command line that ends at it is a usage error. With
  `canRunAsLeafCommand: true` it does run. The runner and
  `CommandImpl.branch` then print their usage, and a command class runs its
  `run`.
- **One tree.** A command object belongs to one parent. Let one function build
  the runner with all its commands, and let it take what differs between
  production and tests as parameters.
- **Built-in names.** The option `--help` with `-h`, and the commands `help`
  and `completion`, are built in. Global options must not use the name `help`
  or the abbreviation `h`. A subcommand of your own named `completion`
  replaces the built-in one.

#### A program without subcommands

A program that does one thing is a `CommandRunner` without subcommands. A
subclass of the runner holds the options and the work:

```dart
class CatRunner extends CommandRunner<CatOption, int> {
  CatRunner() : super('cat', 'Prints a file.', options: CatOption.values);

  @override
  Future<int> runAsLeaf(final CommandContext<CatOption, int> context) async {
    final file = context.config.value(CatOption.file);
    stdout.write(await file.readAsString());
    return 0;
  }
}
```

Options that are passed as `options:` may be positional, which global
options cannot be. The program still gets `--help`, usage errors, middlewares,
and shell completion.

### Options

Options are defined and read as the [main README](README.md) describes. What
the command framework adds is that each command has its own, and that the
place of the definition decides where the option is valid on the command line:

| Defined as | Valid | Note |
|---|---|---|
| `options:` of a command | After that command, before any subcommand. | May be positional. |
| `persistentOptions:` of a command | Anywhere after that command, also after its subcommands. | Named only. |
| `globalOptions:` of the runner | Anywhere on the command line. | These are the persistent options of the root command. |

A global option is resolved for every command line, including the built-in
ones such as `completion`. Give it a default or leave it optional, rather than
making it mandatory.

#### Reading values

A command reads its own options from `context.config`, and the options of the
commands before it via the context chain:

```dart
final name = context.config.value(GreetOption.name); // of this command
final url = context.prev!.config.value(DbOption.url); // of the command before
final verbose = context.root().config.value(GlobalOption.verbose); // global
```

As in the config library, an option that is mandatory or has a default is read
with `value`, and any other with `optionalValue`, which returns a nullable
type.

When several commands read the same values, an extension gives them names:

```dart
extension AppContext<O extends OptionDefinition, T> on CommandContext<O, T> {
  bool get verbose => root().config.value(GlobalOption.verbose);
}
```

#### Persistent options

A persistent option belongs to the command that defines it, and may be written
anywhere after that command. Its value is recorded on the context of the
defining command, where that command and all the commands after it can read it.

Say that `db` is a branch command with the persistent option `--url`,
abbreviated `-u`, and that `migrate` is one of its subcommands:

```sh
mytool db --url main migrate
mytool db migrate --url main   # the same
```

Both set the `--url` of `db`. Persistent options are always named: a positional
option would be ambiguous with the name of a subcommand.

A subcommand may define an option with the same name as one of its ancestors.
The subcommand's option then *shadows* the ancestor's, after the subcommand on
the command line. If `migrate` had its own `--url`:

```sh
mytool db --url main migrate --url other   # db: main, migrate: other
mytool db migrate --url other              # sets only the option of migrate
mytool db migrate -u main                  # -u still belongs to db
```

- **Shadowing is per spelling.** The name, the abbreviation, each alias, and
  the `--no-` form of a flag are shadowed separately. In the last line above,
  `migrate` defines `--url` and not `-u`, so `-u` still sets the option of
  `db`.
- **Scope.** A regular option shadows only on the command that defines it. A
  persistent option shadows on that command and on every command below it.
- **Within one command**, two options cannot share a spelling. That is a
  definition error.
- **Other sources are unaffected.** Each command resolves its own
  configuration, so environment variable names and configuration keys do not
  shadow each other.

An option group, such as a mutually exclusive group, applies among the options
of one command, persistent or not.

#### Configuration files

A command reads option values from a configuration file by overriding
`configBroker`. The broker may depend on the options of the commands before
it, such as a global `--config-file` option:

```dart
@override
ConfigurationBroker? configBroker(
  final CommandContext<OptionDefinition, int>? prevContext,
) {
  final global = prevContext!.root().config;
  final file = global.optionalValue(GlobalOption.configFile);
  return file == null ? null : FileBroker(file);
}
```

`FileBroker` stands for a `ConfigurationBroker` of the application that reads
the given file. See
[Using configuration files](README.md#using-configuration-files) for how to
write one, and for the `configKey` of the options.

### Middlewares

A middleware of a command wraps everything after that command on the line: the
middlewares of the later commands, and the `run` of the last one. A middleware
of the runner wraps every run. This is where logic for several commands goes.

Here, every subcommand of `db` gets an open database, which is closed again
when the command is done, also when it fails:

```dart
final db = CommandImpl.branch<DbOption, int>(
  name: 'db',
  description: 'Database commands.',
  persistentOptions: DbOption.values, // --url, mandatory
  subcommands: [MigrateCommand(), StatusCommand()],
  middlewares: [
    Middlewares.withHooks(
      onRun: (final context) {
        final run = context.provider.fetch<CommandLineRun>();
        if (!run.hasUsageErrors) {
          final url = context.config.value(DbOption.url);
          context.provider.store(Database(url));
        }
        return context;
      },
      onFinally: (final context) =>
          context.provider.maybeFetch<Database>()?.close(),
    ),
  ],
);
```

The subcommands fetch the database, and do not need to know how it is opened
or closed:

```dart
final database = context.provider.fetch<Database>();
```

(The check of `hasUsageErrors` skips the database when the command line has
usage errors, since `--url` may then be missing. A subcommand runs on such a
line only if it accepts [incomplete command lines](#incomplete-command-lines),
and it then uses `maybeFetch`. See
[When middlewares run](#when-middlewares-run).)

#### Hooks

A middleware consists of up to four hooks:

| Hook | Runs | Typical use |
|---|---|---|
| `onRun` | Before. Returns the context to pass on. | Setup, checks. |
| `onReturn` | After a normal return. Returns the result to pass back. | Inspecting or changing the result. |
| `onError` | After a throw. Returns a result to recover, or rethrows. | Error mapping. |
| `onFinally` | Last, in both cases. | Teardown. |

It can be written in a few ways:

- `Middlewares.withHooks(onRun:, onReturn:, onError:, onFinally:)`, as above.
  The setup and the teardown of one thing belong together in one of these.
- `Middlewares.onBeforeRun`, `onRun`, `onReturn`, `onError`, and `onFinally`
  for a single hook. `onBeforeRun` is an `onRun` that returns nothing and keeps
  the context.
- A class that extends `CommandMiddlewareHooks<O, T>` and overrides the hooks,
  used as `MyMiddleware().middleware`. This gives a named unit that can be
  tested on its own.
- A plain function, `(next) => (context) => next(context)`. Only this form can
  end the run early with a normal return, by not calling `next`.

One middleware object serves every run. What it creates during a run goes on
`context.provider`, not in its fields.

#### Order

The `onRun` hooks run from the outside in: first the middlewares of the runner
in list order, then those of each further command on the line. Then the last
command runs. The `onReturn`, `onError`, and `onFinally` hooks run in the
reverse order, from the inside out.

So an `onError` hook sees the errors of everything inside it: the later
middlewares and the command. An `onFinally` hook runs if the `onRun` of the
same middleware completed.

#### Objects of one run

`context.provider` is the `ContextProvider` of the run, shared by all contexts
on the line. It holds one object per type:

```dart
context.provider.store<Logger>(StdoutLogger());   // in a middleware
final logger = context.provider.fetch<Logger>();  // in a command
```

`fetch` throws when nothing is stored, and `maybeFetch` returns null instead.
Objects that exist before the run can be passed in by the caller:

```dart
await runner.run(args, provider: ContextProvider()..store<Logger>(logger));
```

The runner stores a `CommandLineRun` there before the middlewares run. It
says which command or action option will run, whether the command line is
complete, partial, or invalid, and whether it asks for help.

#### When middlewares run

Middlewares run in the execution phase. A command line and its middlewares
run only when the configuration has no errors. The exception is a command or
an action option whose `acceptsPartialCommandLine` is true: a missing
mandatory value or subcommand is ignored and the run still starts, while any
other error is still reported and prevents the run. Completing an option
value also runs the middlewares while errors remain on the contexts.

The middlewares of the runner run for every valid command line, and not only
for the commands of the application. They also run for `--help`,
`help <command>`, action options, the built-in `completion` command, and when
the shell completes an option value. The middlewares of the other commands
run for some of these. A middleware that such a run would disturb starts with
a guard, an early return. Keep it as simple as the middleware allows: most
middlewares need no guard or one line.

| If the middleware | Then |
|---|---|
| Reads a mandatory option | Skip the read when `hasUsageErrors` of the `CommandLineRun` is true. The option may then be left out, and reading an option that has an error throws an `InvalidParseStateError`. An option that has a default, or that is read with `optionalValue`, needs no such check. |
| Prints, prompts, or does slow work | Skip it when `context.runMode == CommandRunMode.completion`. Standard output then carries the completion response. |
| Is a middleware of the runner and writes to standard output | Write nothing when the built-in `completion` command runs. That command writes the script to standard output, and a shell reads the script from there. `context.runMode` is `CommandRunMode.execution`. The command after the runner is a `CompletionCommand`: `context.root().next?.command is CompletionCommand`. |
| Applies only when a command of the application runs, such as a login check or analytics | Also skip it when an action option runs (`actionOption` of the `CommandLineRun` is non-null), and when its `command` is not one of the application's commands. |

The `CommandLineRun` on the provider has what these guards need:

- `command` is the command that runs. `actionOption` is non-null when an
  action option such as `--help` runs in its place.
- `lineState` is the state of the command line, by the worst error on it:
  `complete`, `partial`, or `invalid`. The next three getters read it.
- `hasUsageErrors` is true when a configuration on the line has an error:
  the line is partial or invalid.
- `isPartial` is true when the only errors are mandatory values that were
  left out, as on an [incomplete](#incomplete-command-lines) line. In a run
  that reaches the middlewares outside completion, it is the same as
  `hasUsageErrors`. In completion, the value that is being completed as a
  separate word, as in `--url <TAB>`, counts as left out too.
- `isInvalid` is true when something was written wrongly, such as an unknown
  option, an invalid value, or options that exclude each other. A middleware
  sees this in completion only.
- `isHelp` is true for `--help` and the `help` command, also when the line
  is complete. A middleware that leaves help alone checks it in addition.

A line that is being completed often has an error somewhere, so a
middleware with the `hasUsageErrors` guard seldom stores its object during
completion. That suits most middlewares. Only two kinds of middleware check
the error state of single options instead: one whose object an
[option completer](#custom-completion-for-an-option-type) reads, and one
whose object a command or action option that accepts a
[partial](#incomplete-command-lines) line needs:

```dart
onRun: (final context) {
  final run = context.provider.fetch<CommandLineRun>();
  if (!run.isInvalid && context.config.error(DbOption.url) == null) {
    final url = context.config.value(DbOption.url);
    context.provider.store(Database(url));
  }
  return context;
},
```

`isInvalid` stops it when something on the line was written wrongly. Values
that are left out are normal while the line is being typed, and the
middleware runs all the same. `error` returns the error of that one option,
or null, and so tells whether `--url` itself is among the values left out.
The object is then absent, so the completer uses `maybeFetch`.

The reference [middlewares.md](skills/config-commands/references/middlewares.md)
of the config-commands skill has the complete table of which command lines
reach which middlewares, and a helper for the last guard.

#### Error mapping

An `onError` middleware on the runner turns the failures that the application
expects into a message and an exit code:

```dart
Middlewares.onError((final error, final stackTrace, final context) {
  if (error is! AppException) {
    Error.throwWithStackTrace(error, stackTrace);
  }
  stderr.writeln('Error: ${error.message}');
  return 1;
}),
```

Put it first, so that it also covers the middlewares after it. Rethrow
everything else unchanged: a `UsageException` goes on to the framework, which
prints it, and a bug stays visible with its stack trace.

### Action options

An action option is written as an option and runs like a command. The typical
example is `--version`. It is an option definition with the
`ActionOptionMixin`:

```dart
import 'dart:async' show FutureOr;

class VersionOption extends FlagOption with ActionOptionMixin<bool> {
  const VersionOption()
    : super(
        argName: 'version',
        negatable: false,
        helpText: 'Print the version.',
      );

  @override
  FutureOr<R?> run<O extends OptionDefinition, R>(
    final CommandContext<O, R> context,
  ) {
    stdout.writeln('mytool 1.2.3');
    return null;
  }
}
```

It is added to the options of the command where it shall be valid. As a value
of the global options, `version(VersionOption())`, it is valid on the runner
and after every command.

```sh
mytool --version
mytool greet --version     # the same
mytool --version -v        # the same, regular options may follow
mytool --version greet     # error: a subcommand after --version
mytool --version --help    # prints the usage, not the version
```

- **It runs instead of a command.** The middlewares run from the root through
  the command that defines the option, and `context` is the context of that
  command.
- **It takes the place of a subcommand.** A subcommand or another action
  option after it is a usage error. The rest of the line is still parsed, so
  an unknown option is an error too.
- **It runs on an [incomplete command line](#incomplete-command-lines)**, such
  as one without the mandatory options.
- **`isExclusive`.** An action option that overrides this to return false may
  be written anywhere on the line, also before a subcommand.

The built-in `--help` is such a non-exclusive action option, and it wins over
any other action option on the line. A runner without subcommands also has the
built-in action option `--completion <shell>`, see
[Shell completion](#shell-completion).

### Help and usage text

`--help` or `-h` may be written anywhere on the line, and prints the usage of
the last command on it. Every command with subcommands also has the `help`
command, so these are the same:

```sh
mytool db migrate --help
mytool --help db migrate
mytool help db migrate
```

Both work on an incomplete command line, and neither runs a command.

The usage text is generated from the definitions. These parameters of
`CommandImpl` and its `branch` and `leafWithRunFunction` constructors shape it:

| Parameter | Effect |
|---|---|
| `description` | The text at the top. Its first line is the summary in the command list of the parent. |
| `summary` | Replaces that first line in the command list. |
| `options`, `persistentOptions` | The synopsis line and the option list. |
| `invocation` | Replaces the generated synopsis of the command. Rarely needed. |
| `usageFooter` | A text at the end. On the runner the parameter is `rootFooter`. |
| `category` | Commands with the same category are listed under that heading. |
| `aliases` | Other names that run the command. |
| `hidden: true` | The command runs, but is not listed. |

#### Persistent options in the usage text

The usage of the root command lists the global options. The usage of a
subcommand lists its own options, and of the persistent options of its parents
only `--help`, since there can be many of them. All of them remain valid.

A command lists more of them by overriding `inheritedUsageOptions`, for example
the global options that matter most to it:

```dart
@override
List<OptionDefinition> get inheritedUsageOptions => [
  ...super.inheritedUsageOptions, // --help
  GlobalOption.verbose,
];
```

#### Output settings

The `usageOutput` of the runner decides where the help and the usage errors
go, and how they look:

```dart
usageOutput: UsageOutputHandler(
  sinks: OutputSinks(out: out, err: err),
  usageSettings: const UsageSettings(usageLineLength: 80),
),
```

Help goes to `out`, by default standard output. Usage errors go to `err`, by
default standard error. Completion output has its own sinks, see
[Settings](#settings). To replace the usage text of a command altogether, pass
a `UsageGenerator` as its `usageGenerator`.

### Errors and exit codes

The three [phases](#how-a-command-line-is-run) of a run give three kinds of
errors:

| Error | What happens | What to do |
|---|---|---|
| A mistake in the definitions: `OptionDefinitionError`, `CommandDefinitionError` | `run` throws before anything else happens. | Fix the definition. One test that runs `--help` catches them all. |
| A mistake on the command line, in the environment, or in a configuration file | The framework prints all errors and the usage of the command, then `run` throws a `UsageException`. No middleware or command has run. | The entry point sets the exit code. |
| Any other failure | It passes the `onError` hooks of the middlewares and then leaves `run`. | An [error mapping](#error-mapping) middleware turns it into a message and an exit code. |

A command or a middleware reports a user mistake that only it can detect by
throwing a `CommandUsageException`. It is printed like the usage errors that
the framework finds, with the usage of the given command:

```dart
throw CommandUsageException('The project has no such branch.', this);
```

An unknown subcommand gets a "Did you mean" suggestion.
`ParserSettings.suggestionDistanceLimit` on the runner sets how different the
suggested name may be, and 0 turns the suggestions off.

The handling of usage errors can be changed in the `UsageOutputHandler` of the
runner:

| Need | Setting |
|---|---|
| `run` returns null after a usage error and does not throw | `UsageExceptionSettings(noUsageException: true)` |
| The framework prints nothing, the caller of `run` does | `UsageExceptionSettings(noUsageExceptionOutput: true)` |
| Another layout of the printed error | `UsageExceptionSettings(exceptionPrinter: ...)`, a `UsageExceptionPrinter` |
| Code that sees every usage error, such as a counter of invalid command lines | `UsageOutputHandler(addExceptionHandlers: [...])`. No middleware runs for these errors, so this is the place. |

## Shell completion

Command line completion is built in for Bash, Zsh, Fish, PowerShell, and the
[Carapace](https://carapace.sh) completion framework. It is enabled by default
and requires no work from the CLI developer.

### Installing

End users install the completion once:

```sh
mytool completion install               # for the shell it is run from
mytool completion install --dry-run     # only print what it would do
mytool completion install --shell zsh   # for a given shell
```

It prints each change it makes. The script is saved where the shell looks for
it, and for the shells that need it, a line that loads the script is added to
the startup file of the shell:

| Shell      | Script                                                    | Startup file                           |
|------------|-----------------------------------------------------------|----------------------------------------|
| Bash       | `~/.local/share/bash-completion/completions/mytool`       | `~/.bashrc` (macOS: `~/.bash_profile`) |
| Zsh        | `~/.local/share/zsh/site-functions/_mytool`               | `~/.zshrc`                             |
| Fish       | `~/.config/fish/completions/mytool.fish`                  |                                        |
| PowerShell | `Completions/mytool.ps1` next to the profile              | `$PROFILE`                             |
| Carapace   | `carapace/specs/mytool.yaml` in the user config directory |                                        |

`XDG_DATA_HOME`, `XDG_CONFIG_HOME`, `BASH_COMPLETION_USER_DIR`, and `ZDOTDIR`
are honored. Installing again is safe: it overwrites the script, and leaves a
startup file that already loads it as it is.

Without `install`, the `completion` command prints the script instead, for a
manual installation. `mytool completion --help` has the instructions for each
shell. For Bash:

```sh
source <(mytool completion --shell bash)   # in ~/.bashrc
```

Further details:

- **Shell detection.** Without `--shell`, the shell is the one that the
  command was run from, or failing that the login shell. If none is found, a
  usage error asks for `--shell`. Carapace is not a shell, and is always given
  explicitly.
- **Programs without subcommands** have the global option
  `--completion <shell>` instead of the `completion` command. It prints the
  same script: `source <(mytool --completion bash)`.
- **Wrapper scripts.** For a script that wraps the CLI under another name,
  install with `--command <name>`:
  `mytool completion install --command mywrap`. The script then completes
  `mywrap`, and sends the completion requests to `mytool` directly.

### How it works

The installed script contains no commands or options. On each TAB, the shell
runs `mytool __complete <words...>` and the runner answers with the
alternatives. The script therefore keeps working when the CLI is updated, and
always completes the commands and options of the installed version.

The request and response format is that of the `__complete` command of
[Cobra](https://cobra.dev), which is why Carapace can bridge to it.

The completion output must be the only output on standard output. After a
completion response or script has been written, `runner.run` returns null,
and anything the program then prints would corrupt it. A program that prints
after `run` returns should set `CompletionSettings(exitAfterResponse: true)`:
the process then exits as soon as the completion output is written. The
middlewares of the runner also run for the `completion` command, and they
write nothing to standard output: their output would land in the script, or
in the steps that `completion install` prints. `context.runMode` is
`CommandRunMode.execution` for that command. See
[When middlewares run](#when-middlewares-run).

### What gets completed

- Subcommand names, with their summary as description. Hidden ones are left
  out.
- Option names: `--name`, `--no-name` for negatable flags, and abbreviations.
  Hidden options are left out, and so are options that are already given and
  cannot be repeated.
- Option values and positional arguments, depending on the option type:

  | Option | Completes to |
  |---|---|
  | `EnumOption` | The enum values. |
  | An option with `allowedValues` or `allowedHelp` | Those values, with the help text as description. |
  | `MultiOption` | The allowed element values, keeping the elements already typed (`a,b<TAB>` offers `a,b,c`). |
  | `DirOption` | Directories, by the shell itself. |
  | `FileOption`, and types without known values, such as `StringOption` | Files, by the shell itself. |
  | `FlagOption` | Nothing. |

- Mutually exclusive groups: once one option of the group is given, the others
  are no longer offered.
- The arguments of a [pass-through command](#pass-through-commands).

Completion works on incomplete command lines, so missing mandatory options
never block it.

### Custom completion for an option type

An option type offers its own alternatives by overriding `complete`,
synchronously or asynchronously:

```dart
class ServerOption extends StringOption {
  const ServerOption({super.argName, super.helpText});

  @override
  Future<CompletionResult> complete(final CompletionContext context) async {
    final servers = await fetchServerNames();
    return CompletionResult.values([
      for (final server in servers)
        CompletionCandidate(server.name, description: server.region),
    ]);
  }
}
```

The result can also be `CompletionResult.strings(...)`,
`.files(extensions: ['yaml', 'yml'])`, `.directories()`, or `.none()`. The
shell filters the alternatives by the typed prefix.

Completion often depends on what is already typed. `CompletionContext` has the
word being completed, the words before it, and the environment variables of
the shell. Beyond that, the runner prepares the completion of an option value
like a run of the command line:

- The configurations of the commands typed so far are resolved, from
  arguments, environment variables, and configuration files. Errors such as
  missing mandatory options are not reported, and stay on `config.errors`.
- The middlewares of those commands run around the `complete` call, with
  `context.runMode` being `CommandRunMode.completion`. They can prepare what
  `complete` needs, such as a client on the provider. No command runs.

`commandContextOf(context)` returns the resulting context of the last command:

```dart
@override
CompletionResult complete(final CompletionContext context) {
  final leaf = commandContextOf<OptionDefinition, int>(context);
  final project = leaf?.config.optionalValue(projectOption);
  return CompletionResult.strings(resourceNames(project));
}
```

Completion should be fast and should not throw. If resolving the
configurations, a middleware, or `complete` throws, nothing is offered.
Completion of subcommand and option names neither resolves configurations nor
runs middlewares.

### Settings

```dart
CommandRunner<GlobalOption, int>(
  'mytool',
  'An example tool.',
  // Disable all completion support:
  completion: CompletionSettings.disabled,
  // Or keep it, but leave the completion command out of the usage text:
  // completion: const CompletionSettings(hideCommand: true),
  // Or exit the process right after completion output:
  // completion: const CompletionSettings(exitAfterResponse: true),
  // Or write the completion output elsewhere:
  // completion: CompletionSettings(sinks: OutputSinks(out: out)),
);
```

A subcommand of the application named `completion` takes precedence over the
built-in one. It can be a `CompletionCommand` with its own
`CompletionInstaller`, for example to install somewhere else.

The options of the built-in command, `--shell`, `--command`, and `--dry-run`,
may coincide with global options of the application. They then shadow the
global ones after `completion` on the command line, as described in
[Persistent options](#persistent-options).

## Advanced concepts

### Incomplete command lines

A command runs when its command line is complete. But `--help` has to work
also when the mandatory options are left out, and so does completion.

A command or an action option whose `acceptsPartialCommandLine` is true runs
on an incomplete line. The runner then ignores what was left out, and still
reports what was written wrongly:

- **Ignored:** a mandatory option that is not given, a mandatory group without
  a choice, and a required subcommand that is not named.
- **Still reported:** unknown options and subcommands, invalid values, options
  that exclude each other, and an option written without its value.

```sh
mytool db migrate --help           # prints the usage, also without --url
mytool db migrate --bogus --help   # error: unknown option
mytool db migrate --help --url     # error: missing value for --url
```

It is true by default for action options and for the built-in `help` command,
and false for commands. A command opts in by overriding the getter.

The ignored errors stay on `context.config.errors`. Reading an option that has
an error throws an `InvalidParseStateError`.

The `CommandLineRun` that the runner stores before the middlewares run
records this: its `isPartial` and `hasUsageErrors` are true when one of those
ignored values was left out. See
[When middlewares run](#when-middlewares-run).

### Extra arguments and `--`

By default, a positional word that matches no positional option is a usage
error, and `--` has no special meaning. Two independent settings change that:

- `ignoreUnexpectedPositionalArgs` of a command. The words that no positional
  option takes do not fail the run. The command reads them from
  `context.config.remainingPosArgs`.
- `DoubleDashHandling.passThroughRest` in the `parserSettings` of the runner.
  Parsing stops at a standalone `--`, and everything after it is left
  unparsed.

Together they give a command that accepts a tail of arbitrary arguments:

```dart
final runner = CommandRunner<OptionDefinition, void>(
  'tool',
  'Tools',
  parserSettings: const ParserSettings(
    doubleDashHandling: DoubleDashHandling.passThroughRest,
  ),
  subcommands: [
    CommandImpl.leafWithRunFunction<OptionDefinition, void>(
      name: 'build',
      description: 'Builds the project.',
      options: [const FlagOption(argName: 'quiet', argAbbrev: 'q')],
      ignoreUnexpectedPositionalArgs: true,
      run: (final context) {
        print(context.config.remainingPosArgs);
      },
    ),
  ],
);
```

```sh
tool build -q -- --some --remaining args
```

`-q` is parsed as a flag of `build`, and `remainingPosArgs` is
`['--some', '--remaining', 'args']`. If `build` declares positional options,
they take the first of those words, and only the unused ones remain.

### Pass-through commands

A command can pass everything after it on to another program, for example a
subcommand that runs a separately installed CLI. Such a command overrides
`passThroughArgs`:

```dart
class CloudCommand extends CommandImpl<OptionDefinition, int> {
  CloudCommand() : super(name: 'cloud', description: 'Cloud commands.');

  @override
  bool get passThroughArgs => true;

  @override
  Future<int?> run(final CommandContext<OptionDefinition, int> context) async {
    final process = await Process.start(
      'cloudtool',
      context.config.remainingPosArgs,
      mode: ProcessStartMode.inheritStdio,
    );
    return process.exitCode;
  }

  @override
  Future<CompletionResponse> completePassThroughArgs(
    final CommandContext<OptionDefinition, int> context,
    final List<String> words,
  ) => requestCompletionFrom('cloudtool', words);
}
```

```sh
mytool --verbose cloud deploy --verbose --help
```

The first `--verbose` is a global option of `mytool`. Nothing after `cloud` is
parsed, whatever it looks like, and `remainingPosArgs` is
`['deploy', '--verbose', '--help']`, as written.

- **Help.** `--help` after the command goes to the other program.
  `mytool --help cloud` and `mytool help cloud` print the usage of the command
  itself.
- **Restrictions.** A pass-through command cannot have subcommands or command
  line options, since they would never be parsed, and the root command cannot
  be one. Options that are set from other sources only, such as an environment
  variable, are allowed.
- **Completion.** `completePassThroughArgs` completes the arguments after the
  command. The default is the file completion of the shell.
  `requestCompletionFrom(program, words)` asks the other program instead,
  which works for any program that answers the `__complete` request described
  in [How it works](#how-it-works), such as one built on this framework. The
  completion of that program does not need to be installed.

To parse the options of a command and pass through only what follows a `--`,
see [Extra arguments and `--`](#extra-arguments-and---) instead.

## Testing

Tests run command lines through the runner. Since a runner holds no state of a
run, one runner can serve all the tests. Build it with the same function as
the entry point uses, and let that function take what the tests replace:

```dart
CommandRunner<GlobalOption, int> buildRunner({
  final StringSink? out,
  final StringSink? err,
}) {
  final sinks = OutputSinks(out: out, err: err);
  return CommandRunner<GlobalOption, int>(
    'mytool',
    'An example tool.',
    globalOptions: GlobalOption.values,
    subcommands: [GreetCommand()],
    usageOutput: UsageOutputHandler(sinks: sinks),
    completion: CompletionSettings(sinks: sinks),
  );
}
```

```dart
test('greet without a name is a usage error', () async {
  final err = StringBuffer();
  final runner = buildRunner(err: err);

  await expectLater(
    runner.run(['greet'], env: const {}),
    throwsA(isA<UsageException>()),
  );
  expect(err.toString(), contains('Option "--name" is mandatory.'));
});
```

- **Environment.** Pass `env: const {}` to `run`, or the variables under test.
  Without `env`, `run` reads the environment of the machine.
- **Definitions.** One test that runs `['--help']` validates the whole tree
  and all its options.
- **Objects of a run.** Pass a `provider` to `run` to seed objects such as
  fakes, and read from it afterwards what the run stored.
- **Completion.** A completion request is an ordinary command line:
  `__complete`, the words typed so far, and the word being completed, which
  may be empty. `runner.run(['__complete', 'gr'])` writes
  `'greet\tGreets someone.\n:4\n'` to the `out` sink.

## Coming from `package:args`

The API is deliberately similar, and `BridgeCommand` eases the transition. It
keeps the members of the old `Command` class as getters to override: `name`,
`description`, `aliases`, `hidden`, `category`, `summary`, `invocation`, and
`usageFooter`, as well as `printUsage()` and `usageException()`.

The main differences:

| `package:args` | Command framework |
|---|---|
| `argParser.addOption(...)` in the constructor | Typed option definitions, passed as `options:` |
| `argResults`, `globalResults` | `context.config`, `context.root().config` |
| `run()` | `run(context)` |
| Overriding `run` or `runCommand` of the runner | [Middlewares](#middlewares) |
| An option that the runner tests in order to skip the command, such as `--version` | An [action option](#action-options) |
| The caller prints the `UsageException` | The framework prints it, and the caller sets the exit code |
| State in fields of the runner and the commands | The `CommandContext` and its `provider` |

To parse options without commands, `ConfigParser` is a
[drop-in replacement](README.md#drop-in-replacement) for `ArgParser`.

The agent skill
[config-migrate-from-args](skills/config-migrate-from-args/SKILL.md) performs
this migration for you. See
[Migrating from the args package](README.md#migrating-from-the-args-package)
for how to run it.

## Skills and further reading

Agentic skills for developing with this package are included:

- [config-commands](skills/config-commands/SKILL.md), with references on
  middlewares, output and errors, testing, and programs without subcommands.
- [config-options](skills/config-options/SKILL.md)
- [config-migrate-from-args](skills/config-migrate-from-args/SKILL.md), which
  migrates existing code from the `args` package.

See [Skills](README.md#skills) for how to install them.

See also:

- [example/main.dart](example/main.dart), a small program without
  subcommands.
- [example/command_example.dart](example/command_example.dart), a complete
  program with global and persistent options, a branch command, and
  middlewares.
- The doc comments of `CommandRunner`, `Command`, and `CommandContext` in
  [lib/src/command](lib/src/command), which are the authority on the details.
- The [`cli_tools` package](https://pub.dev/packages/cli_tools), whose
  `BetterCommandRunner` and `BetterCommand` extend this framework with
  standard global options, log level handling, and analytics.
