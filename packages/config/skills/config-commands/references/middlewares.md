# Middlewares and the objects of one run

`ApiClient`, `AppException`, and `AppCommand` stand for the types of the application. The result type of the runner is `int` in the examples.

- [Forms](#forms)
- [Order](#order)
- [Reach and guards](#reach-and-guards)
- [Objects of one run](#objects-of-one-run)
- [Error mapping](#error-mapping)

## Forms

Each middleware has one responsibility. A login check, an error mapping, and the creation of a client are three middlewares. The setup and the teardown of one object are one responsibility and share one `withHooks`.

| Form | Use |
|---|---|
| `Middlewares.onBeforeRun((context) { ... })` | Runs before. Keeps the context. |
| `Middlewares.onRun((context) => context)` | Runs before. Returns the context to pass on, for example from `copyWith`. |
| `Middlewares.onReturn((context, result) => result)` | Runs after a normal return. Returns the result to pass back. |
| `Middlewares.onError((error, stackTrace, context) => ...)` | Runs after a throw. Returns a result to recover, or throws. |
| `Middlewares.onFinally((context) { ... })` | Runs last in both cases. Its own errors are ignored. |
| `Middlewares.withHooks(onRun:, onReturn:, onError:, onFinally:)` | The setup and teardown of one responsibility. |
| `class X extends CommandMiddlewareHooks<O, T>`, used as `X().middleware` | A named unit with its own tests. |
| `(next) => (context) async { ...; return next(context); }` | The raw form. Only this form can skip the rest of the run and return normally, by not calling `next`. |

The class form overrides the hooks that it needs. What it depends on comes in through its constructor. What it creates during a run goes on the provider, because one middleware object serves every run:

```dart
/// Reports how long the run of a command took.
class TimingMiddleware<O extends OptionDefinition>
    extends CommandMiddlewareHooks<O, int> {
  const TimingMiddleware(this.report);

  final void Function(String command, Duration elapsed) report;

  @override
  CommandContext<O, int> onRun(CommandContext<O, int> context) {
    if (executedCommand(context) != null) {
      context.provider.store(Stopwatch()..start());
    }
    return context;
  }

  @override
  void onFinally(CommandContext<O, int> context) {
    final stopwatch = context.provider.maybeFetch<Stopwatch>();
    if (stopwatch == null) return;
    report(context.leaf().command.name, stopwatch.elapsed);
  }
}
```

`O` is the option type of the command that the middleware is on. On the runner it is the enum of the global options: `TimingMiddleware<GlobalOption>(report).middleware`.

## Order

The `onRun` hooks run in this order:

1. The middlewares of the runner: the `middlewares:` list in list order, then those added with `addMiddleware`.
2. The middlewares of each further command on the command line, from the root to the last command.
3. The `run` of the last command, or of the action option.

The `onReturn`, `onError`, and `onFinally` hooks run in the reverse order.

- An `onError` hook sees the errors of everything inside it: the later middlewares and the command. It does not see the errors of earlier middlewares or of its own `onRun`.
- An `onFinally` hook runs when the `onRun` of the same middleware has completed. That is why the setup and the teardown of one object share one `withHooks`.

## Reach and guards

| Command line | Middlewares of the runner | Middlewares of the other commands on the line | Command `run` |
|---|---|---|---|
| A command of the application, on a valid command line | Yes | Yes | The last command only |
| `--help` or `-h`, anywhere on the line | Yes | No | No |
| `help <command>` | Yes. `context.leaf().command` is a built-in help command. | Those of the commands before `help` | No |
| No arguments, on a runner with `canRunAsLeafCommand: true` | Yes. `context.leaf().command` is the runner. | | The `runAsLeaf` of the runner, which prints the usage. |
| A global action option | Yes | No | No |
| An action option of a command | Yes | From the root through the command that defines it | No |
| The built-in `completion` command, including `install` | Yes. Stdout is the script or the install steps, so a middleware writes nothing there. | | Built-in |
| A completion request for an option value | Yes. `context.runMode` is `CommandRunMode.completion`. | Yes | No |
| A completion request for a command name or an option name | No | No | No |
| A usage error: an unknown command or option, a missing or invalid value, a missing subcommand | No | No | No |

Choose the guard by what the middleware does:

| The middleware | Guard |
|---|---|
| Stores an object that commands or option completers read. No output, no prompt. | None |
| Reads option values from a configuration | Fetch the `CommandLineRun` that the runner stored on the provider, and skip the read when `run.hasUsageErrors`. |
| Reads option values, and the object must still be there on a partial line: option completers read it, or a command or action option that accepts a partial line needs it | Skip the read when `run.isInvalid`, or when `context.config.error(option)` is non-null for an option that it reads, as shown below. Only this kind of middleware needs the finer guard. |
| Writes output, prompts, or does slow work | Returns at once when `context.runMode == CommandRunMode.completion`. Stdout carries the completion response then. |
| Is a middleware of the runner and writes to stdout | Writes nothing when the built-in `completion` command runs. That command writes the script to stdout, and a shell reads the script from there. `context.runMode` is `CommandRunMode.execution`. The command after the runner is a `CompletionCommand`. |
| Applies when a command of the application runs: a login check, an update check, timing | `executedCommand(context)` below |

The `CommandLineRun` describes the command line of the run:

`lineState` is the state of the line by the worst error on it: `CommandLineState.complete`, `partial`, or `invalid`. Three getters read it:

| Getter | True when |
|---|---|
| `hasUsageErrors` | A configuration on the line has an error: the line is partial or invalid. Reading an option that has an error throws an `InvalidParseStateError`. A run starts with errors when a command or action option that accepts a partial command line is missing a mandatory value. An option-value completion can also retain errors: `--url <TAB>` leaves a missing value, while `--url=<TAB>` on an otherwise complete line often has none. |
| `isPartial` | The only errors are values that were left out: a mandatory option, a mandatory group, or a required subcommand. In a run that reaches the middlewares outside completion, it is the same as `hasUsageErrors`. In completion, the value that is being completed as a separate word, as in `--url <TAB>`, counts as left out too. |
| `isInvalid` | Something was written wrongly: an unknown option or subcommand, an invalid value, options that exclude each other. A middleware sees this in completion only. |

`isHelp` is true when `--help` or the `help` command runs, also on a complete line. A middleware that leaves help alone checks it in addition.

A line that is being completed often has an error somewhere, so a middleware with the `run.hasUsageErrors` guard seldom stores its object during completion. That suits most middlewares, and it is the simplest guard. A middleware whose object must still be there on a partial line — for option completers, or for a command or action option that accepts a partial line and needs it — takes a finer one:

```dart
Middlewares.onBeforeRun((context) {
  final run = context.provider.fetch<CommandLineRun>();
  if (run.isInvalid) return;
  if (context.config.error(GlobalOption.server) != null) return;
  final server = context.config.value(GlobalOption.server);
  context.provider.store(createApiClient(server));
}),
```

- `isInvalid` stops it when something on the line was written wrongly. Two options that exclude each other have no error of their own, so only this check catches them.
- Values that are left out are normal on a partial line, and the middleware runs all the same.
- `error` returns the error of that one option, or null. It tells whether an option that the middleware reads is among the values left out. Check every option that it reads.
- The completer fetches the object with `maybeFetch`.

A middleware of the runner that writes to stdout stays silent for a completion request and for the built-in `completion` command:

```dart
Middlewares.onBeforeRun((context) {
  if (context.runMode == CommandRunMode.completion) return;
  if (context.root().next?.command is CompletionCommand) return;
  stdout.writeln('starting');
}),
```

`executedCommand` needs a base class for the commands of the application:

```dart
abstract class AppCommand<O extends OptionDefinition>
    extends CommandImpl<O, int> {
  AppCommand({required super.name, required super.description, super.options});

  /// Whether the command needs a logged in user.
  bool get requireLogin => true;
}

/// The application command that this run executes, or null when the run
/// prints help, runs an action option, or serves a completion request.
AppCommand? executedCommand<T>(CommandContext<OptionDefinition, T> context) {
  if (context.runMode == CommandRunMode.completion) return null;
  final run = context.provider.fetch<CommandLineRun>();
  if (run.actionOption != null) return null;
  return switch (run.command) {
    final AppCommand command => command,
    _ => null,
  };
}
```

A property of a command, such as `requireLogin`, is a definition and stays on the command class. The middleware reads it:

```dart
Middlewares.onBeforeRun((context) async {
  final command = executedCommand(context);
  if (command == null || !command.requireLogin) return;
  if (!await context.apiClient.isLoggedIn()) {
    throw AppException('Log in first.');
  }
}),
```

The `CommandLineRun` names what runs: `actionOption` when an action option such as `--help` runs, and otherwise `command`, the last command on the line.

## Objects of one run

| The object | Where it lives |
|---|---|
| Exists before `run`, such as a logger of the entry point | The caller stores it on a provider and passes that to `run`: `runner.run(args, provider: ContextProvider()..store<Logger>(logger))`. |
| Is created from the resolved options, and several commands read it | A middleware creates it, stores it on `context.provider`, and releases it in the `onFinally` of the same `withHooks`. |
| Is created and read by one command | A local variable in its `run`. |

```dart
Middlewares.withHooks(
  onRun: (context) {
    final run = context.provider.fetch<CommandLineRun>();
    if (run.hasUsageErrors) return context;
    final server = context.config.value(GlobalOption.server);
    context.provider.store(createApiClient(server));
    return context;
  },
  onFinally: (context) => context.provider.maybeFetch<ApiClient>()?.close(),
),
```

`createApiClient` is a parameter of the function that builds the runner. Tests pass a function that returns a fake. The `onFinally` closes resources the middleware opened, such as connections or files. The caller owns the provider and may read what remains after the run.

The provider is keyed by the type argument:

- `store<Logger>(StdoutLogger())` is read with `fetch<Logger>()`. Give `store` the type argument whenever the value is a subtype or a fake.
- `fetch` throws a `ContextValueNotFound`. Use `maybeFetch` where an empty slot is a valid state, such as in an `onFinally` whose `onRun` stores the object only sometimes.
- Two values of one type share a slot. A derived value, such as a resolved project directory, gets its own class.

When several commands read the same values, an extension on `CommandContext` gives them getters:

```dart
extension AppContext<O extends OptionDefinition, T> on CommandContext<O, T> {
  String get server => root().config.value(GlobalOption.server);

  ApiClient get apiClient => provider.fetch<ApiClient>();
}
```

## Error mapping

```dart
Middlewares.onError((error, stackTrace, context) {
  if (error is! AppException) {
    Error.throwWithStackTrace(error, stackTrace);
  }
  stderr.writeln('Error: ${error.message}');
  return 1;
}),
```

- It is the first middleware of the runner, so that it also maps the errors of the middlewares after it.
- It maps the failures that the application expects, and rethrows everything else unchanged. A `UsageException` goes on to the framework, which prints it. A bug stays visible with its stack trace.
- The returned value is the result of `run`, here the exit code.
