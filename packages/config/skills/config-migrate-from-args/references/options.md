# `ArgParser` and `ArgResults` to option definitions and `Configuration`

This file applies to every program, with or without commands. `CliOption` stands for the option enum at hand. The examples import:

```dart
import 'package:config/config.dart';
```

- [Definitions](#definitions): the `add` methods, their parameters, defaults that differ, callbacks, values that are not constants
- [Choose the option type](#choose-the-option-type)
- [Checks that become definitions](#checks-that-become-definitions)
- [Parser settings](#parser-settings)
- [Reads](#reads)
- [Positional arguments](#positional-arguments)
- [Errors and usage text](#errors-and-usage-text)
- [Shared options and helpers](#shared-options-and-helpers)
- [Tests](#tests)

## Definitions

One generic enum holds the options of one parser. It replaces the `add` calls on that parser, and it goes in the file where those calls were.

```dart
enum CliOption<V extends Object> implements OptionDefinition<V> {
  verbose(
    FlagOption(
      argName: 'verbose',
      argAbbrev: 'v',
      defaultsTo: false,
      helpText: 'Show more output.',
    ),
  ),
  output(
    StringOption(
      argName: 'output',
      argAbbrev: 'o',
      mandatory: true,
      helpText: 'The output file.',
    ),
  );

  const CliOption(this.option);

  @override
  final ConfigOptionBase<V> option;
}
```

- **Enum name.** `<Program>Option` for a script, `<Command>Option` for a command, and `GlobalOption` for the global options of a runner.
- **Value names.** The option name in lowerCamelCase: `dry-run` is `dryRun`.
- **Order.** Keep the order of the `add` calls. The usage lists the options in the order of the enum. A positional option that the migration adds goes first.

### The `add` methods

| `args` | `config` |
|---|---|
| `addFlag('x')` | `FlagOption(argName: 'x', defaultsTo: false)` |
| `addOption('x')` | `StringOption(argName: 'x')`, or a typed option: see [Choose the option type](#choose-the-option-type) |
| `addMultiOption('x')` | `MultiStringOption(argName: 'x', defaultsTo: [])` |
| `addMultiOption('x', splitCommas: false)` | `MultiStringOption.noSplit(argName: 'x', defaultsTo: [])` |
| `addSeparator('Output')` | `group: outputGroup` on each option between that separator and the next one, with `const outputGroup = OptionGroup('Output');` declared once. The usage lists the options without a group first, then each group under its name. |
| `addCommand('x')` | A command of the command framework: [commands.md](commands.md#parser-commands) |

### Parameters

| `args` | `config` |
|---|---|
| `abbr` | `argAbbrev` |
| `help` | `helpText` |
| `valueHelp` | `valueHelp` |
| `allowed` | `allowedValues` |
| `allowedHelp` | `allowedHelp` |
| `defaultsTo` | `defaultsTo` |
| `mandatory` | `mandatory` |
| `hide` | `hide` |
| `aliases` | `argAliases` |
| `negatable` | `negatable` |
| `hideNegatedUsage` | `hideNegatedUsage` |
| `callback` | None. See [Callbacks](#callbacks). |

### Defaults that differ

| `args` | `config` | Write |
|---|---|---|
| `addFlag` without `defaultsTo` is false. | A `FlagOption` without `defaultsTo` is null. | `defaultsTo: false` |
| `addFlag(defaultsTo: null)` is null until the flag is given. | The same as a `FlagOption` without `defaultsTo`. | No default. Read it with `optionalValue`. |
| `addMultiOption` without `defaultsTo` is the empty list. | A `MultiStringOption` without `defaultsTo` is null. | `defaultsTo: []`. The option is then read with `value`, and the usage shows no default for it. |

### Callbacks

`args` called the `callback` of every option when the arguments were parsed, with the value or the default.

- A callback that only checks its own value becomes `customValidator:`. It takes the name of a top-level or static function. The function throws a `FormatException` for a malformed value and an `InvalidValueException` for a value that is well-formed but not acceptable. It is called only when the option has a value. Where the callback also rejected the null of an option that was not given, the option gets `mandatory: true` for that part.
- Any other callback becomes code after the configuration is resolved. That includes a check that reads what another callback set. The code reads the value and does what the callback did. Keep the order of the definitions when the callbacks depend on each other.
- When several places parsed with the same parser, such as `main` and a test, that code goes in one function that each of them calls with the resolved configuration.

### Values that are not constants

The values of an enum are constants. An `ArgParser` is built when the program runs, so its arguments may be computed.

| Argument | Replacement |
|---|---|
| A computed default: `defaultsTo: Platform.numberOfProcessors.toString()` | `fromDefault: _defaultTasks`, the name of a top-level or static function that returns the default. The usage shows what the function returns. `defaultValueHelp:` replaces that with a fixed text. |
| A default of an option whose value type has no constants: `FileOption`, `DirOption`, `DateTimeOption` | `fromDefault:` too: `File _defaultNotesFile() => File('notes.json');`. The usage shows it as `(defaults to "notes.json")`. |
| A computed `help`, `allowed`, or `allowedHelp`, or an option that is added only under a condition | The list form below, for this set of options. |

The list form holds options that are created at run time. Each option is a variable, and the set is a list:

```dart
final targetOption = StringOption(
  argName: 'target',
  allowedValues: availableTargets(),
  helpText: 'The build target.',
);

const verboseOption = FlagOption(argName: 'verbose', defaultsTo: false);

final options = <OptionDefinition>[
  verboseOption,
  targetOption,
  if (experimental) fastOption,
];

final config = Configuration.resolve(options: options, args: arguments);
final target = config.optionalValue(targetOption);
```

Use the enum for every set that can be one. An option that is in the list under a condition is read under the same condition.

## Choose the option type

A typed option does the conversion that the old code did after the read. Choose the type from what the code does with the value (group B of the inventory):

| The old code, after the read | Option | Notes |
|---|---|---|
| `int.parse(value)` | `IntOption` | `min` and `max` replace a range check. A `defaultsTo: '8080'` becomes `defaultsTo: 8080`. |
| `double.parse(value)` | `DoubleOption` | `min`, `max` |
| `File(value)` | `FileOption` | The value is a `File`. A path that exists and is not a file is a usage error. `mode: PathExistMode.mustExist` also requires that the file exists. |
| `Directory(value)` | `DirOption` | The value is a `Directory`. A path that exists and is not a directory is a usage error. `mode` as for `FileOption`. |
| `DateTime.parse(value)` | `DateTimeOption` | It is stricter than `DateTime.parse`: a date such as `2025-02-31` is a usage error. |
| A number of seconds made into a `Duration` | `DurationOption` | A number without a unit is seconds. Keep an `IntOption` for any other unit: `500` would change its meaning. |
| The value mapped to an enum of the project, where each allowed string is the name of an enum value | `EnumOption` with `enumParser: EnumParser(Mode.values)` | It matches the names exactly. It needs no `allowed`. |
| Compared with the strings in `allowed` | `StringOption` with `allowedValues` | |
| Anything else | `StringOption` | |

Rules:

- **Keep `StringOption` when the choice is not clear.** The option then accepts what it accepted before.
- **Keep `StringOption` where the program has its own handling of a wrong value that must stay.** A program that reports `No such file` with its own exit code would report a usage error for some paths when the option is a `FileOption`. Say in the notes and in the report why the option stays a string.
- **Remove the old conversion,** its `try`, and its error message. A typed option reports a bad value as a usage error when the options are resolved, with the message of `config`. This is a [change from a definition](behavior-changes.md#changes-from-definitions).
- **Check every other use of the value.** It has a new type: a `File` in a string interpolation prints as `File: 'out.txt'`, so write `${file.path}`.
- **List each option whose type changed** in the report.

## Checks that become definitions

A check that only tests whether an argument is present, how many there are, or which values are allowed, is a definition in `config`:

| Check after parsing | Definition |
|---|---|
| An option without a value is an error | `mandatory: true` |
| `rest` does not have a fixed number of words | Positional options: see [Positional arguments](#positional-arguments) |
| A number is outside a range | `min`, `max` |
| A string is empty | `requireNonEmpty: true` on a `StringOption` |
| Two options are both given | The same `group:` on both, a `const MutuallyExclusive('Target')`. With `mode: MutuallyExclusiveMode.mandatory`, one of them is required. The options of the group have no defaults. |

Replace the check by the definition and remove its code. The error message is then the one of `config`, which is a [change from a definition](behavior-changes.md#changes-from-definitions). List each such check in the report.

Keep as code:

- a check for which no definition exists, such as "at least one word" of a variable number,
- a check that tests more than the presence, the number, or the allowed values of arguments.

In a command, such a check throws a `CommandUsageException` with its old message: [commands.md](commands.md#usage-errors).

## Parser settings

| `args` | `config` |
|---|---|
| `ArgParser(usageLineLength: n)` | In a script with `Configuration`: `OptionsUsageGenerator(CliOption.values, lineLength: n).generate()` in place of `CliOption.values.usage`. In a runner: `usageOutput: UsageOutputHandler(usageSettings: UsageSettings(usageLineLength: n))`. |
| `ArgParser(allowTrailingOptions: false)` | No equivalent. See [behavior-changes.md](behavior-changes.md#no-equivalent). |
| `ArgParser.allowAnything()` | In a script, nothing is parsed: use the list of arguments. In a command: [commands.md](commands.md#arguments-of-a-command). |

## Reads

| `args` | `config` |
|---|---|
| `results['x']`, `results.flag('x')`, `results.option('x')`, `results.multiOption('x')` | `config.value(CliOption.x)` when the option is mandatory or has a default. `config.optionalValue(CliOption.x)` otherwise, which is nullable. |
| A cast or a `!` after the read | Remove it. The read has the type of the option. |
| `results.wasParsed('x')` | `config.valueSourceType(CliOption.x) == ValueSourceType.arg` |
| `results.options` | `config.optionsWhereSource((source) => source != ValueSourceType.noValue)`, the options that have a value. They are the enum values, where `results.options` had the names: test `contains(CliOption.x)`, or get the names with `.map((o) => o.option.argName).nonNulls`, which leaves out the positional options. The names come in the order of the definitions, where `args` had the order of the command line. |
| `results.rest` | See [Positional arguments](#positional-arguments). |
| `results.arguments` | The list that was given to `resolve` |
| `results.command`, `results.name` | [commands.md](commands.md#parser-commands) |
| `parser.usage` | `CliOption.values.usage` |
| `parser.options` | `CliOption.values` |
| `parser.findByNameOrAlias('x')` | `CliOption.x`, where the code names the option. For a name in a variable: `CliOption.values.findOption(argName: name)`, which tests the name and not the aliases. For an alias, test `option.option.argAliases` as well. |
| `parser.defaultFor('x')` | `CliOption.x.option.defaultValue()` |
| A field of an `Option`: `help`, `abbr`, `defaultsTo`, `hide` | The field of `CliOption.x.option`: `helpText`, `argAbbrev`, `defaultsTo`, `hide` |

`value` throws a `StateError` for an option that is not mandatory and has no default. The definition decides which of the two reads to use, not the old read.

## Positional arguments

`results.rest` held the words that were not options. Choose by how the old code used them:

| Old use of `rest` | `config` |
|---|---|
| Never read | Nothing. Extra words were ignored, and are a usage error now. |
| A fixed number of words: `rest[0]`, `rest.single`, a check that the length is exactly n | One positional option for each word: `argPos: 0`, `argPos: 1`. A required word has `mandatory: true`. Remove the check of the length. |
| Any number of words, also none | `ignoreUnexpectedPositionalArgs: true`, and read `config.remainingPosArgs`. |
| At least one word, then any number, all used alike | The same, and the check that the list is not empty stays as code, with its message. No definition says "one or more". |
| Some fixed words with a meaning of their own, then any number | Both. The positional options take the first words, and `remainingPosArgs` holds the others. |

Rules for positional options:

- **Positions.** `argPos` starts at 0 and has no gaps. Every positional option except the last is mandatory.
- **No `argName`.** A positional option without an `argName` is only positional, as the word was in `args`. With an `argName`, the value could also be given as `--name`, which is a new spelling.
- **`valueHelp` names it.** Give it a `valueHelp`, such as `valueHelp: 'id'`. The synopsis of a command then shows `<id>`. Without it the synopsis shows `<arg0>`, or the default of the type, such as `<integer>`.
- **`helpText`.** The old program had none for a positional word. Write one line, and list it in the report.
- **Type.** A positional option has a type like any other: an `IntOption` with `argPos: 0` reads a number.

The usage lists a positional option as `{0}`, and its error messages name it `positional argument {0}`.

`args` stopped parsing at a standalone `--`, and put the words after it in `rest`. See [behavior-changes.md](behavior-changes.md#command-line-syntax) for what replaces it.

## Errors and usage text

| `args` | `config` |
|---|---|
| `on FormatException` or `on ArgParserException` around `parse` | `on UsageException` around `Configuration.resolve`. Its `message` has every error of the command line, one per line. Its `usage` is the usage text of the options. |
| `on ArgumentError` around a read, for a mandatory option | Remove it. A missing mandatory option is an error of `resolve`. |
| `ArgParserException.argumentName`, `commands`, `source`, `offset` | None. The message names the option. |
| `print(parser.usage)` | `stdout.write(CliOption.values.usage)`. The usage text of `config` ends with a line break. |

`UsageException` comes from `package:config/config.dart`.

## Shared options and helpers

| `args` | `config` |
|---|---|
| A function that adds the same options to several parsers | One top-level `const` for each shared option. Each enum that has the option names the constant as its value: `verbose(verboseOption)`. |
| A function that takes an `ArgResults` and reads from it | It takes the `Configuration<CliOption>` and reads with the enum values. |
| A function that reads one option from the results of several parsers | It takes the value as a parameter. Where that does not fit, it takes the `Configuration` and reads by name: `config.findValueOf<bool>(argName: 'verbose')`, which is null when the option has no value. |
| A class that is built from an `ArgResults`, such as `Settings.fromArgResults` | It is built from the `Configuration<CliOption>`: `Settings.fromConfiguration`. |
| A function that returns the `ArgParser`, such as `buildParser()` | Remove it. The enum replaces it. |

A shared option is read through the enum of the configuration at hand: `config.value(BuildOption.verbose)`. The constant itself is not a key of that configuration.

When such a function or class is exported from a library under `lib/`, the change is a change of the public API of the package (group H). List it in the report.

## Tests

| Old test | New test |
|---|---|
| `parser.parse([...])`, then expectations on the results | `Configuration.resolve(options: CliOption.values, args: [...], env: const {})`, then expectations on `config.value(...)`. The expected values have the types of the options. Pass `ignoreUnexpectedPositionalArgs: true` when the program does. |
| `expect(() => parser.parse([...]), throwsFormatException)` | `throwsA(isA<UsageException>())` |
| An expected message of `args` | The message of `config`. [behavior-changes.md](behavior-changes.md#messages) has both. |
| An expected message of a conversion or a check that a definition replaced | The message of `config` for that definition. [behavior-changes.md](behavior-changes.md#changes-from-definitions) has them. |
| An expected usage text | The new text, taken from the migrated program. |
| A command line in a syntax that is no longer valid, such as `-m3` | The same command line in the new syntax: `-m 3`. A test that is about the old syntax itself expects the usage error. |

Code that takes a `Configuration` is tested with one that is built from values: `Configuration<CliOption>.fromValues(values: {CliOption.port: 8080, CliOption.verbose: false})`. It holds only the options in the map and applies no defaults.

Change an expectation only for an accepted difference: a forced change, a change from a definition, or a choice of step 2. Any other difference is a defect of the migration.
