[![Serverpod Config banner](https://github.com/serverpod/cli_tools/raw/main/misc/images/banner-config.jpg)](https://github.com/serverpod/serverpod)

# Config

The config package is a modern replacement of the args package and enables
typed options, environment variables and configuration files as input, and
better error reporting.

**As of 1.0.0, config comes with the new Config command framework!**

## New command framework!

It has a lot of API similarity with the legacy `args` package's CommandRunner and
Command, but it has been redesigned and rewritten from scratch to make these
features possible:
- Built-in, strongly typed, customizable and universal completion
- Improved usage content and customizable usage formatting
- Composition of common logic with commands via middlewares
- Consistent and well-described error and exception behaviors

### New completion engine

The primary new feature is a highly capable and built-in completion engine.

- Supports `bash`, `zsh`, `fish`, `powershell`, and `carapace` out of the box
- Completion is built-in, so it does not need reinstallation whenever the executable is upgraded, it always has the latest command and option layout
- Completion is type sensitive, so an option that takes an enum or other list of values will only complete to the valid values
- Custom completion is easy to add. It can for example connect to an external API to fetch completion alternatives

For end users, installing completions is now as easy as running:

```sh
my-command completion install
```

And best of all, no extra effort is needed for the command developer to enable
or maintain completions, and for end users the completions are always up-to-date
when they install new versions of the command.

### New usage generator

It has a revamped usage generator with a proper invocation synopsis, for example:

```sh
$ scloud deploy -h
Deploy a Serverpod project to the cloud.

Usage: scloud deploy <project> [--concurrency=<integer>] [--wet-run] [--show-files] [--redeploy] [--output=<output>] [--[no-]await] [--dart-version=<dart-version>]
…
```

### Well defined and modular behavior

The new CommandRunner and Command classes are designed with consistency,
composabilty, extensibility, and ease of use in mind. 

[README_command.md](README_command.md)

## Skills

Agentic skills for developing with this package are included:
- [config-options](skills/config-options/SKILL.md), for defining and reading
  options.
- [config-commands](skills/config-commands/SKILL.md), for building
  command-line applications with the command framework.
- [config-migrate-from-args](skills/config-migrate-from-args/SKILL.md), which
  migrates existing code from the `args` package, see
  [Migrating from the args package](#migrating-from-the-args-package).

To install them, add `config` to the dependencies of your package:
```yaml
  config: ^1.0.0
```

Then install the skills of this package, from your repo root:
```sh
# One-time: activate the CLI (make sure ~/.pub-cache/bin is on your PATH)
dart pub global activate skills

skills get --package config
```

Possibly create a new agent chat so that new skills get included.

## Configuration overview

The config Configuration library is a modern replacement of ArgParser and
ArgResults of the args package.

The main features are:

- Typed arg options: `int`, `DateTime`, `Duration`, user-defined `Enums`.
  - Automatic parsing and user-friendly error messages.
  - Type-specific constraints, such as min/max for all `Comparable` option types.
  - Multivalued options are typed, e.g. `List<MyEnum>`.
  - Custom types can easily be added and combined with the existing ones.
  - See [Supported option types](#supported-option-types) for the complete list.

- Equal support for positional arguments, with proper validation.
  - Arguments can be both positional and named, making the --name optional.

- Equal support for environment variables.
  - Options can be specified both via arguments and environment variables.
  - Environment variables have the same typed values support as args.

- Options can be fetched from [configuration files](#using-configuration-files) as well.
  - YAML/JSON configuration file support.

- Options can have custom value-providing callbacks.

- Named option groups are supported.
  - A group can specify mutually exclusive options.
  - A group can be mandatory in that at least one of its options is set.
  - A group is identified by its name. Groups of the same name must have the
    same type and settings, otherwise the option definitions are invalid.

- Tracability - the information on an option's value source is retained.

- The error handling is consistent, in contrast to the args package.
  - Fail-fast, all validation is performed up-front.
  - All errors are collected, avoiding the poor UX of fix-one-and-then-get-the-next-error.
  - Well-defined exception behavior.

These tools were developed for the Serverpod CLI but can be used in any Dart project.

## Drop-in replacement

The `ConfigParser` class is designed as a drop-in replacement for `ArgParser`
from the `args` package. Its purpose is to make it easy to transition
to the config library - just replace the name `ArgParser` with `ConfigParser`.

It maintains almost complete compatibility with the original package while
enabling direct use of the new features.

It achieves complete compatibility with the original package with the exception
of addCommand(). For commands, use `CommandRunner` and `Command` of the
[command framework](README_command.md) instead.

- **Compatibility**: The `ConfigParser` implements the same interface as
  `ArgParser`, and returns a `ConfigResults` object that implements `ArgResults`.
- **Usage**: You can directly replace `ArgParser` in your existing code:
  ```dart
  final parser = ConfigParser();  // instead of ArgParser()
  parser.addFlag('verbose', abbr: 'v');
  parser.addOption('port', defaultsTo: '8080');
  parser.addOption('host', envName: 'HOST');  // using env feature
  final results = parser.parse(['--verbose', '--port', '3000']);
  ```

- **Key Differences**:
  - The `addCommand()` method is not supported
  (see the [command framework](README_command.md) instead)
  - All validation is performed up-front with consistent error messages
  - The parser supports additional configuration sources (environment variables, config files)

- **Migration Path**: You can start using `ConfigParser` as a direct replacement
for `ArgParser` and gradually adopt its additional features as needed.
To move all the way to typed options and leave `args` behind, see the next
section.

## Migrating from the args package

There is an agent skill that migrates your code from the `args` package for
you, so that it no longer imports `args`:

- `ArgParser` and `ArgResults` become typed option definitions and a
  `Configuration`.
- `CommandRunner` and `Command` become the
  [command framework](README_command.md) of this package.

Add `config: ^1.0.0` to the dependencies of your package and install the
skills, as [Skills](#skills) describes. Then prompt your agent to perform the
migration by pointing it at your package:
```
/config-migrate-from-args packages/my_tool
```

An agent that loads skills on its own also picks this one up when you ask it
to migrate a package from `args`.

The skill takes inventory of the code, and then asks you up front for the
choices that are yours, each with a recommendation for your code base:

- For a program without subcommands: a plain `Configuration`, or a
  `CommandRunner` without subcommands. A small script needs no more than the
  first. The larger the program is, the more the runner gives.
- For commands: `CommandImpl`, the standard form, or `BridgeCommand`, which
  keeps the getters of the `args` `Command` class and suits a large code base.

It compares the behavior of your program before and after, and reports every
difference.

## Usage

_For transitioning existing code from ArgParser, see the drop-in replacement
section above._

This library emphasizes a declarative style of defining options.
Here is a real-life example, from a _show logs_ command,
that shows how to create a set of options for a particular command as an _enum_.

```dart
import 'package:config/config.dart';

enum LogOption<V> implements OptionDefinition<V> {
  limit(IntOption(
    argName: 'limit',
    helpText: 'The maximum number of log records to fetch.',
    defaultsTo: 50,
    min: 0,
  )),
  utc(FlagOption(
    argName: 'utc',
    argAbbrev: 'u',
    helpText: 'Display timestamps in UTC timezone instead of local.',
    defaultsTo: false,
    envName: 'DISPLAY_UTC',
  )),
  recent(DurationOption(
    argName: 'recent',
    argAbbrev: 'r',
    argPos: 0,
    helpText:
        'Fetch records from the recent period. '
        'Can also be specified as the first argument.',
    min: Duration.zero,
  )),
  before(DateTimeOption(
    argName: 'before',
    helpText: 'Fetch records from before this timestamp.',
  ));

  const LogOption(this.option);

  @override
  final ConfigOptionBase<V> option;
}
```

The enum form enables constant initialization, typed `Configuration<LogOption>`,
and easy reference.

The option values are resolved from the command line arguments and the
environment variables, and read with their types:

```dart
import 'dart:io';

import 'package:config/config.dart';

void main(final List<String> args) {
  final Configuration<LogOption> config;
  try {
    config = Configuration.resolve(
      options: LogOption.values,
      args: args,
      env: Platform.environment,
    );
  } on UsageException catch (e) {
    print(e);
    exit(1);
  }

  final limit = config.value(LogOption.limit);
  final inUtc = config.value(LogOption.utc);
  final recentOpt = config.optionalValue(LogOption.recent);
  final beforeOpt = config.optionalValue(LogOption.before);
  ...
}
```

It is also possible to create them as a List:

```dart
abstract final class _ProjectOptions {
  static const name = StringOption(
    argName: 'name',
    mandatory: true,
  );
  static const enable = FlagOption(
    argName: 'enable',
    defaultsTo: false,
  );

  static const options = <OptionDefinition>[
    name,
    enable,
  ];
}
...

  final config = Configuration.resolve(
    options: _ProjectOptions.options,
    args: args,
  );
  final name = config.value(_ProjectOptions.name);
  final enable = config.value(_ProjectOptions.enable);
  ...
```

> Note that options that are mandatory or have a default value have a guaranteed value.
They return a non-nullable type, while "optional" options return a nullable type.

### Main classes

An instance of the [OptionDefinition](lib/src/config/options.dart) class
defines an option.
This is an abstract class and implemented by option Enum types
as well as the base option class `ConfigOptionBase`. 
The latter is typically
not used directly, instead the typed subclasses are used such as `StringOption`
or `IntOption`.

An instance of the [Configuration](lib/src/config/configuration.dart) class
holds a configuration, i.e. the values for a set of option definitions.

### Resolution order

The configuration library resolves each option value in a specific order, with earlier sources taking precedence over later ones.

1. **Command-line arguments**
   - Named arguments (e.g., `--verbose` or `-v`) have top precedence
   - Positional arguments are resolved after named
   - Specified using `argName`, `argAbbrev`, and `argPos`

2. **Environment variables**
   - Environment variables have second precedence after CLI arguments
   - Variable name is specified using `envName`

3. **Configuration files**
   - Values from configuration files (e.g. YAML/JSON)
   - Lookup key is specified using `configKey` or `configKeys`
     (multiple keys are tried in order of precedence)

4. **Custom value providers**
   - Values from custom callbacks
   - Callbacks are allowed to depend on other option values
     (option definition order is significant in this case)
   - Callback is specified using `fromCustom`

5. **Default values**
   - A default value guarantees that an option has a value
   - Const values are specified using `defaultsTo`
   - Non-const values are specifed with a callback using `fromDefault`

This order ensures that:
- Command-line arguments always take precedence, allowing users to override any other settings
- Environment variables can be used for values used across multiple command invocations,
  or to override other configuration sources
- Configuration files provide persistent settings
- Custom providers enable complex logic and integration with external systems
- Default values serve as a fallback when no other value is specified

### Resolution sources

Only the value sources provided to the `Configuration.resolve` constructor are
actually included. This means that any precedence tiers can be skipped,
regardless of what the option definitions say.

This enables flexible inclusion of sources depending on context
and helps constructing specific test cases.

### Supported option types

The library provides a rich set of typed options out of the box. All option types support the common arguments like `argName`, `helpText`, `mandatory`, etc. Below are the additional type-specific arguments:

| Value Type | Option Class | Additional Settings | Description |
|------|-------|---------------------|-------------|
| String | `StringOption` | `requireNonEmpty` | Whether a non-empty string is required |
| Boolean | `FlagOption` | `negatable` | Whether the flag can be negated |
| Integer | `IntOption` | `min`<br>`max` | Minimum allowed value<br>Maximum allowed value |
| Double | `DoubleOption` | `min`<br>`max` | Minimum allowed value<br>Maximum allowed value |
| DateTime | `DateTimeOption` | `min`<br>`max` | Minimum allowed date/time<br>Maximum allowed date/time |
| Duration | `DurationOption` | `min`<br>`max` | Minimum allowed duration<br>Maximum allowed duration |
| Any Enum | `EnumOption<E>` | `enumParser` | Required, the parser for the enum: `EnumParser(E.values)` |
| File | `FileOption` | `mode` | Whether the file must exist, must not exist, or may exist |
| Directory | `DirOption` | `mode` | Whether the directory must exist, must not exist, or may exist |
| String List | `MultiStringOption` | `MultiStringOption.noSplit` | Constructor that keeps each input string as one element, instead of splitting it on commas |
| Any List | `MultiOption<T>` | `multiParser` | Parser for the element type |

It is easy to add custom option types, and to reuse the parsing code from existing option types. Just copy code from existing options and modify as needed.

#### Common option features

All option types support:
- Command-line arguments (full name, abbreviated name, and positional)
- Environment variables
- Configuration file values
- Custom value-providing callback
- Default values
- Allowed values list validation
- Aliases
- Custom validation
- Help text and value descriptions
- Mandatory
- Hidden
- Option groups

### Resolving a Configuration

This is an overview of how a Configuration is resolved.

```mermaid
sequenceDiagram
    participant User Code
    participant OptionDefinitions
    participant Configuration
    participant ArgParser
    participant EnvVariables
    participant ConfigSourceProvider
    participant ConfigurationSource

    User Code->>OptionDefinitions: Define options
    User Code->>Configuration: Resolve with context (args, env, config, etc)
    Configuration->>ArgParser: Parse command-line args
    Configuration->>EnvVariables: Lookup environment variables
    Configuration->>ConfigSourceProvider: (if needed) getConfigSource(cfg)
    ConfigSourceProvider->>ConfigurationSource: Provide config data
    ConfigurationSource-->>Configuration: Value for key
    Configuration-->>User Code: Typed Configuration (with errors if any)
```

## Integration with commands

The config package has its own command framework, in the library
`package:config/command.dart`. Its `CommandRunner` and `Command` classes build
a command line application from a tree of commands, where each command has its
own options. A command reads the resolved `Configuration` of its options from
the context it is run with:

```dart
class LogCommand extends CommandImpl<LogOption, void> {
  LogCommand()
    : super(
        name: 'log',
        description: 'Show the logs.',
        options: LogOption.values,
      );

  @override
  void run(final CommandContext<LogOption, void> context) {
    final limit = context.config.value(LogOption.limit);
    final recentOpt = context.config.optionalValue(LogOption.recent);
    ...
  }
}
```

See [README_command.md](README_command.md), and the full example
[example/command_example.dart](example/command_example.dart).

The `BetterCommandRunner` and `BetterCommand` classes of the
[`cli_tools package`](https://pub.dev/packages/cli_tools) extend this framework
with standard global options, log level handling, and analytics.

## Using configuration files

To use configuration files as a source of option values,
a `ConfigurationBroker` needs to be provided when resolving the
`Configuration`.

```dart
  Configuration.resolve(
    options: options,
    args: args,
    env: envVariables,
    configBroker: FileConfigBroker(),
  );
```

A file-reading ConfigurationBroker can be implemented like this:

```dart
class FileConfigBroker implements ConfigurationBroker {
  ConfigurationSource? _configSource;

  FileConfigBroker();

  @override
  String? valueOrNull(final String key, final Configuration cfg) {
    // By lazy-loading the config, the file path can depend on another option
    _configSource ??= ConfigurationParser.fromFile(
      cfg.value(TimeSeriesOption.configFile).path,
    );
    final value = _configSource?.valueOrNull(key);
    return value is String ? value : null;
  }
}
```

To reference a value from the configuration broker in an option definition,
specify the `configKey`. In this example, the configuration file is a JSON or
YAML file and the JSON pointer syntax is used.

```dart
  interval(DurationOption(
    argName: 'interval',
    argAbbrev: 'i',
    configKey: '/interval', // JSON pointer
  ));
```

An option can look up values from multiple configuration sources by specifying
`configKeys` in order of precedence.
The first key that yields a value is used:

```dart
  dir(DirOption(
    argName: 'dir',
    configKeys: ['local:/dir', 'settings:/my_dir'],
    helpText: 'the local directory',
  )),
```

`configKey` can still be used for a single source. If both are specified,
`configKey` is tried first, then each key in `configKeys`.

See the full example in [example/config_file_example.dart](example/config_file_example.dart).

### Multiple configuration sources

By using the `MultiDomainConfigBroker`, configuration sources
from multiple providers can be used, called configuration *domains*.

They are distinguished by the format used in the config key,
which needs to specify a so-called *qualified key* -
qualifying the key with the domain it is found in.

Domains are matched using `Pattern`, e.g. string prefixes or regular expressions.
For example, a simple prefix and colon syntax can be used:

```dart
  dir(DirOption(
    argName: 'dir',
    configKey: 'local:/dir',
    helpText: 'the local directory',
  )),
  host(StringOption(
    argName: 'host',
    configKey: 'remote:/host',
    helpText: 'the remote host name',
  ));
```

The first domain that matches the qualified key is used to retrieve the value.
This means that the order of the domains is significant if the matching patterns
overlap.

#### RegExp domains

Advanced pattern matching is supported via `RegExp`, enabling complex qualifiers
including paths and URLs, such that the key pattern qualifies the domain.

When using regular expressions to identify the domain, the value key is derived
from the qualified key depending on the capturing groups in the regex.

- If the regex has no capturing groups:
  - If the regex matches a shorter string than the qualified key, the value key is the remainder after the match.\
    This makes prefix matching simple.
  - If the regex matches the entire qualified key, the value key is the entire qualified key.\
    This can be used for specific syntaxes like URLs.

- If the regex has one or more capturing groups:\
  The value key is the string captured by the first group.

For more information, see the
[`MultiDomainConfigBroker`](lib/src/config/multi_config_source.dart)
source documentation.

## Contributing to the Project

We are happy to accept contributions. To contribute, please do the following:

1. Fork the repository
2. Create a feature branch
3. Commit your changes
4. Push to the branch
5. Create a pull request
6. Discuss and modify the pull request as necessary
7. The pull request will be accepted and merged by the repository owner

Tests are required to accept any pull requests.

See also [CONTRIBUTING](/CONTRIBUTING.md).
