# A program without commands

A script is a program that parses with an `ArgParser` and has no commands. Its option definitions and reads are in [options.md](options.md). This file has the two targets of a script.

- [Choose the target of a script](#choose-the-target-of-a-script)
- [A script with `Configuration`](#a-script-with-configuration)
- [A script as a runner](#a-script-as-a-runner)
- [Tests](#tests)

## Choose the target of a script

This is the first question of step 2.

| Target | The program after the migration |
|---|---|
| `Configuration` | The same `main`, with an option enum and one call to `Configuration`. The program keeps its own help flag, its own usage text, and its exit codes. |
| Runner | A `CommandRunner` without subcommands. `--help`, the printing of usage errors, the usage text, and shell completion are built in. `main` becomes asynchronous, the usage text gets the layout of the framework, and a flag such as `--version` becomes an action option. |

Both work. A runner is more than a small script needs, and the larger the program is, the more a runner gives. Recommend the runner when two or more of these are true, and `Configuration` otherwise:

- The program is listed under `executables` in `pubspec.yaml`.
- It has more than about ten options, not counting a help flag and a version flag.
- It has a flag that acts as a command, such as `--version`.
- It has a help flag together with mandatory options or required positional arguments.
- The project plans subcommands for it.

Give one recommendation for each script. Scripts that are alike can share one question.

The usage of the runner differs most from the old one. It starts with a description and has two sections, with the built-in options first. Show the person this shape when the usage text matters to them:

```
Builds the inputs.

Usage: mytool [options] <input>...

Global options:
-h, --help      Print this usage information.
--completion    Print the shell completion script for the shell.
                values: [bash, zsh, fish, powershell, carapace]

Options:
--version             Print the tool version.
-v, --[no-]verbose    Show more output.
                      (defaults to "false")
-o, --output          The output file.
                      (mandatory)
```

## A script with `Configuration`

Before:

```dart
import 'dart:io';

import 'package:args/args.dart';

const version = '1.2.0';

ArgParser buildParser() {
  return ArgParser()
    ..addFlag('help', abbr: 'h', negatable: false, help: 'Print this usage.')
    ..addFlag('version', negatable: false, help: 'Print the tool version.')
    ..addFlag('verbose', abbr: 'v', help: 'Show more output.')
    ..addOption('output', abbr: 'o', mandatory: true, help: 'The output file.')
    ..addOption('port', defaultsTo: '8080', help: 'The port to listen on.')
    ..addOption(
      'mode',
      allowed: ['debug', 'release'],
      defaultsTo: 'debug',
      help: 'The build mode.',
    )
    ..addMultiOption('define', abbr: 'D', help: 'A definition.');
}

void printUsage(ArgParser parser) {
  print('Usage: mytool [options] <input>...');
  print(parser.usage);
}

void main(List<String> arguments) {
  final parser = buildParser();
  try {
    final results = parser.parse(arguments);
    if (results.flag('help')) {
      printUsage(parser);
      return;
    }
    if (results.flag('version')) {
      print('mytool $version');
      return;
    }
    final verbose = results.flag('verbose');
    final output = File(results.option('output')!);
    final port = int.parse(results.option('port')!);
    final mode = results.option('mode')!;
    final defines = results.multiOption('define');
    final inputs = results.rest;
    // ...
  } on FormatException catch (e) {
    print(e.message);
    print('');
    printUsage(parser);
    exitCode = 64;
  }
}
```

After:

```dart
import 'dart:io';

import 'package:config/config.dart';

const version = '1.2.0';

enum CliOption<V extends Object> implements OptionDefinition<V> {
  help(
    FlagOption(
      argName: 'help',
      argAbbrev: 'h',
      negatable: false,
      defaultsTo: false,
      helpText: 'Print this usage.',
    ),
  ),
  version(
    FlagOption(
      argName: 'version',
      negatable: false,
      defaultsTo: false,
      helpText: 'Print the tool version.',
    ),
  ),
  verbose(
    FlagOption(
      argName: 'verbose',
      argAbbrev: 'v',
      defaultsTo: false,
      helpText: 'Show more output.',
    ),
  ),
  output(
    FileOption(
      argName: 'output',
      argAbbrev: 'o',
      mandatory: true,
      helpText: 'The output file.',
    ),
  ),
  port(
    IntOption(
      argName: 'port',
      defaultsTo: 8080,
      helpText: 'The port to listen on.',
    ),
  ),
  mode(
    StringOption(
      argName: 'mode',
      allowedValues: ['debug', 'release'],
      defaultsTo: 'debug',
      helpText: 'The build mode.',
    ),
  ),
  define(
    MultiStringOption(
      argName: 'define',
      argAbbrev: 'D',
      defaultsTo: [],
      helpText: 'A definition.',
    ),
  );

  const CliOption(this.option);

  @override
  final ConfigOptionBase<V> option;
}

void printUsage() {
  print('Usage: mytool [options] <input>...');
  stdout.write(CliOption.values.usage);
}

void main(List<String> arguments) {
  final config = Configuration.resolveNoExcept(
    options: CliOption.values,
    args: arguments,
    ignoreUnexpectedPositionalArgs: true,
  );
  if (config.value(CliOption.help)) {
    printUsage();
    return;
  }
  if (config.value(CliOption.version)) {
    print('mytool $version');
    return;
  }
  if (config.errors.isNotEmpty) {
    print(config.formattedErrors.join('\n'));
    print('');
    printUsage();
    exitCode = 64;
    return;
  }
  final verbose = config.value(CliOption.verbose);
  final output = config.value(CliOption.output);
  final port = config.value(CliOption.port);
  final mode = config.value(CliOption.mode);
  final defines = config.value(CliOption.define);
  final inputs = config.remainingPosArgs;
  // ...
}
```

`output` is a `File` and `port` is an `int`. The two conversions and the `!` are gone.

### Which constructor resolves

`args` checked a mandatory option when the program read it, so `--help` worked without it. `config` checks it when the options are resolved.

| The program | Resolve with |
|---|---|
| Has no flag that ends the program early, or has no mandatory option and no positional option | `Configuration.resolve` in a `try`, with `on UsageException` where the old code had `on FormatException`. The handler prints `e.message` and the usage, and sets the old exit code. |
| Has a flag that ends the program early, such as `--help` or `--version`, and a mandatory or positional option | `Configuration.resolveNoExcept`, as above: test those flags first, then `config.errors`. The flags have a default, so that their read cannot fail. |

- **Sources.** `resolve` reads only the sources that it is given. Pass `env: Platform.environment` when an option has an `envName`, and not otherwise.
- **Streams and exit codes.** The program prints the errors itself. Keep the stream and the exit code that the old handler used.
- **The usage header.** A line that the program prints above the option list, such as `Usage: mytool [options] <input>...`, stays as it is.
- **`--`.** The `args:` parameter does not accept a standalone `--`. [behavior-changes.md](behavior-changes.md#command-line-syntax) says when and how to keep it.

## A script as a runner

The same program as a `CommandRunner` without subcommands:

```dart
import 'dart:async';
import 'dart:io';

import 'package:config/command.dart';
import 'package:config/config.dart';

const version = '1.2.0';

class VersionOption extends FlagOption with ActionOptionMixin<bool> {
  const VersionOption()
    : super(
        argName: 'version',
        negatable: false,
        helpText: 'Print the tool version.',
      );

  @override
  FutureOr<R?> run<O extends OptionDefinition, R>(
    CommandContext<O, R> context,
  ) {
    print('mytool $version');
    return null;
  }
}

enum CliOption<V extends Object> implements OptionDefinition<V> {
  version(VersionOption()),
  // The values output, port, mode, and define are as in the enum above.
  verbose(
    FlagOption(
      argName: 'verbose',
      argAbbrev: 'v',
      defaultsTo: false,
      helpText: 'Show more output.',
    ),
  );

  const CliOption(this.option);

  @override
  final ConfigOptionBase<V> option;
}

class CliRunner extends CommandRunner<CliOption, int> {
  CliRunner()
    : super(
        'mytool',
        'Builds the inputs.',
        invocation: 'mytool [options] <input>...',
      ) {
    CliOption.values.forEach(addOption);
  }

  @override
  bool get ignoreUnexpectedPositionalArgs => true;

  @override
  int runAsLeaf(CommandContext<CliOption, int> context) {
    final config = context.config;
    final verbose = config.value(CliOption.verbose);
    final inputs = config.remainingPosArgs;
    // ...
    return 0;
  }
}

Future<void> main(List<String> arguments) async {
  try {
    exitCode = await CliRunner().run(arguments) ?? 0;
  } on UsageException {
    // The framework has already printed the error and the usage.
    exitCode = 64;
  }
}
```

What becomes of each piece of the old program:

| Piece | In the runner |
|---|---|
| The help flag, and the code that tests it | Remove both. `--help` and `-h` are built in. An option of the program with the name `help` or the abbreviation `h` is a definition error: see [behavior-changes.md](behavior-changes.md#no-equivalent). |
| A flag that does something and ends the program, such as `--version` | An action option, as `VersionOption` above. It also runs when a mandatory option is missing. |
| The function that prints the usage | Remove it. The framework generates the usage. A usage line of the program is `invocation:`, which is the whole text after `Usage: `. A text below the options is `rootFooter:`. |
| The handler that prints a parse error and the usage | Remove the printing. The framework prints every error and the usage to stderr, and then throws. `main` sets the old exit code. |
| The work of `main` | `runAsLeaf`. It returns the exit code. |
| The words in `rest` | [options.md](options.md#positional-arguments). For `remainingPosArgs`, the runner overrides the getter `ignoreUnexpectedPositionalArgs`, as above. |
| `ArgParser(usageLineLength: n)` | `usageOutput: UsageOutputHandler(usageSettings: UsageSettings(usageLineLength: n))` |
| A standalone `--` before the words that are not options | `parserSettings: const ParserSettings(doubleDashHandling: DoubleDashHandling.passThroughRest)`, when the program reads positional words |

- **Options.** The constructor adds the options with `addOption`. Options that are added this way may be positional.
- **The description.** The second argument of the runner is the description of the program, and the usage starts with it. The old program may have had none. Take it from the `description` in `pubspec.yaml` or from the README, and list it in the report.
- **Where the classes go.** The option enum and the action options go where the `add` calls were. The runner class goes in the same file, so that the tests can create it. `main` stays where it was.
- **Output.** Help goes to stdout, and usage errors go to stderr. When the old program printed usage errors to stdout and its callers read them there, the runner gets `usageOutput: UsageOutputHandler(sinks: OutputSinks(err: stdout))`. When tests read the usage or the errors, the constructor of the runner takes the sinks as parameters: skill `config-commands`, `references/single-command.md`.
- **The result of an action option.** `VersionOption` above returns null, because the old program had no result there. `run` then returns null, as after `--help`, and the `?? 0` in `main` makes the exit code 0.
- **Completion.** The program gets the built-in option `--completion <shell>`, which prints a shell completion script. Name it in the report.

## Tests

The tests of the option definitions follow [options.md](options.md#tests), for both targets. They resolve the enum with `Configuration.resolve`, also when the program is a runner.

For a script that became a runner, add one test that runs the runner with `['--help']`, unless one exists. It checks the definitions of the runner, which a test of the enum alone does not.
