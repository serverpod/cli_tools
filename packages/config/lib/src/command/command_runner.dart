import 'dart:async' show Future, FutureOr;
import 'dart:io' show Platform, stderr;

import '../../config.dart'
    show
        CommandAliasesDefinition,
        CommandDefinition,
        CommandUsageDefinition,
        Configuration,
        OptionDefinition,
        UsageException,
        ParsedArgs,
        ConfigOptionBase,
        FlagOption,
        MultiOption,
        ArgParseResult,
        DoubleDashHandling,
        ParserSettings,
        NewParsedArgs;
import 'abstract_command.dart';
import 'builtin_global_option.dart';
import 'command_context.dart';
import 'command_resolver.dart';
import 'completion/completion.dart';
import 'context_provider.dart';
import 'usage_generator.dart' show StandardRunnerUsageGenerator, UsageGenerator;
import 'usage_output.dart';

/// A command runner for a command line application.
///
/// Runs a command line by parsing the command line arguments, environment variables,
/// and configuration files, and running the commands on the command line.
///
/// Returns the result of the nested middleware chain for the commands on
/// the command line. Each ancestor's middleware wraps the commands that
/// follow it. Only the last command's [run] (or the action option's, if
/// present) is invoked.
///
/// T is the return type of the run methods of this runner and the commands.
/// [CommandRunner.run] returns the result of the nested middleware chain.
/// When each middleware returns the result of its next handler, that is the
/// result of the last command on the command line, or of the action option.
/// This means that T must match across the runner and all its commands.
/// Using int as T can be sensible in order to return the exit code that the
/// command executable should return.
///
/// ## Usage
///
/// ### Built-in options and commands
///
/// The built-in global option `--help` / `-h` is predefined,
/// as is `--completion <shell>` if the runner has no subcommands,
/// see [builtinPersistentOptions].
///
/// If the runner has subcommands, the built-in commands are added: `help`,
/// and if completion is enabled, `completion` and`__complete`.
///
/// ### Action options
///
/// Action options are arguments that have the syntax of an option flag but run
/// like a command. They are defined by an [OptionDefinition] with the
/// [ActionOptionMixin] mixin. If present, they run instead of a command.
/// A use case example is the `--version` option.
///
/// ### Pass-through arguments after `--`
///
/// To accept arguments written after `--`, pass
/// [DoubleDashHandling.passThroughRest].
/// In addition, the command that receives them must set
/// [ignoreUnexpectedPositionalArgs] to true.
/// It can then read the list from [Configuration.remainingPosArgs]:
///
/// ```dart
/// CommandRunner<OptionDefinition, void>(
///   'tool',
///   'Tools',
///   parserSettings: const ParserSettings(
///     doubleDashHandling: DoubleDashHandling.passThroughRest,
///   ),
/// );
/// @override
/// bool get ignoreUnexpectedPositionalArgs => true;
/// ...
/// // tool build -q -- --some --remaining
/// // context.config.remainingPosArgs == ['--some', '--remaining']
/// ```
///
/// ### Pass-through commands
///
/// A command that overrides [AbstractCommand.passThroughArgs] passes every
/// argument after it through unparsed, for example to another program.
/// It reads them from [Configuration.remainingPosArgs] and completes them
/// in [AbstractCommand.completePassThroughArgs].
///
/// ## Design
///
/// Uses the concept of middlewares to customize the execution logic
/// of the command tree. The legacy CommandRunner relied on method overrides
/// to customize the execution logic. This middleware approach allows for
/// cleaner composition.
///
/// Separates static configuration from dynamic execution. The command tree,
/// options, middlewares, settings for usage output and error handling are
/// configured statically. Execution performs configuration resolution and
/// command execution and these do not mutate the CommandRunner, Command, or
/// Option instances. This provides separation of concerns and makes the command
/// code reentrant.
///
/// ## Phases and Error Handling
///
/// There are three phases to the execution of a command runner that are run
/// in sequence and have distinct error handling:
/// 1. Validation: Checking the consistency of the commands and options
/// 2. Resolution: Resolving the configurations for the command line, env vars, and config files
/// 3. Execution: Running the command line and any middlewares
///
/// Configuration validation runs first and validates the consistency of all the
/// defined commands and options. Validation errors are considered programming
/// errors and if any errors are found a [ConfigDefinitionError] is thrown.
/// A completion request skips this check.
///
/// Configuration resolution runs next and resolves the current configurations
/// for the command line, env vars, and config files. Resolution errors are user
/// errors and if any errors are found, usage guidance is printed and a
/// [UsageException] is thrown (under the default settings).
///
/// Command execution is last and runs the current command line and any
/// middlewares defined in it. If any exceptions are thrown they will propagate
/// to the original caller unless intercepted by a middleware.
class CommandRunner<O extends OptionDefinition, T>
    extends AbstractCommand<O, T> {
  /// The name of the executable being run.
  ///
  /// Used for error reporting and [usageDefinition].
  final String executableName;

  /// The global option definitions (the root command's persistent options).
  List<O> get globalOptions => persistentOptions;

  /// The built-in global options, e.g. `--help`.
  List<BuiltinGlobalOption> get builtinPersistentOptions => [
    BuiltinGlobalOption.help,
    if (completion.enabled && subcommands.isEmpty)
      BuiltinGlobalOption.completion,
  ];

  @override
  List<OptionDefinition> allOptions({final bool onlyPersistent = false}) => [
    ...builtinPersistentOptions,
    ...persistentOptions,
    if (!onlyPersistent) ...options,
  ];

  /// The name of the executable being run.
  @override
  String get name => executableName;

  @override
  final CommandUsageDefinition usageDefinition;

  /// There are no aliases for the root command.
  @override
  final CommandAliasesDefinition aliasesDefinition =
      const CommandAliasesDefinition();

  /// Settings for scanning and parsing the command line.
  final ParserSettings parserSettings;

  /// The settings and behavior for the usage output -
  /// controls the help output and the usage exception output.
  final UsageOutputHandler usageOutput;

  /// The settings for the built-in shell completion support.
  ///
  /// Enabled by default, see [CompletionSettings].
  final CompletionSettings completion;

  /// Resolves the configurations for each command on the command line.
  late final CommandResolver<O, T> resolver = StandardCommandResolver(this);

  /// Creates a new command runner with the given executable name and description.
  ///
  /// [executableName] is the name of the executable being run, as presented in
  /// usage and error messages.
  ///
  /// [description] is the usage description of this root command
  /// (the executable).
  ///
  /// [invocation] overrides the default invocation synopsis of this root
  /// command (the executable).
  ///
  /// [rootFooter] is a string that will be added to this root command's usage
  /// footer.
  ///
  /// [globalOptions] is the list of global options. Global options are
  /// "persistent" which means they are valid anywhere on the command line.
  ///
  /// [options] is the list of regular options of this root command. They are
  /// valid before any subcommand, and may be positional if there are no
  /// subcommands.
  ///
  /// [subcommands] is a list of subcommands that will be added to the runner.
  /// Can also be added later using [addSubcommand].
  ///
  /// [middlewares] is a list of middlewares that will be added to the runner.
  ///
  /// [canRunAsLeafCommand] when true allows this command to run as a leaf
  /// command even if it has subcommands.
  ///
  /// [usageGenerator] overrides the [UsageGenerator] for this root command
  /// (not its subcommands, each command has its own).
  ///
  /// [parserSettings] overrides the default [ParserSettings] for this runner
  /// and its subcommands.
  ///
  /// [usageOutput] overrides the default [UsageOutputHandler] for this runner
  /// and its subcommands.
  ///
  /// [completion] configures the built-in shell completion support for this
  /// runner and its subcommands. See [CompletionSettings].
  CommandRunner(
    this.executableName,
    final String description, {
    final String? invocation,
    final String? rootFooter,
    final List<O>? globalOptions,
    super.options,
    super.subcommands,
    super.middlewares,
    super.canRunAsLeafCommand,
    final UsageGenerator? usageGenerator,
    final ParserSettings? parserSettings,
    final UsageOutputHandler? usageOutput,
    final CompletionSettings? completion,
  }) : usageDefinition = CommandUsageDefinition(
         description: description,
         usageFooter: rootFooter,
         invocation: invocation,
       ),
       usageOutput = usageOutput ?? UsageOutputHandler(),
       completion = completion ?? const CompletionSettings(),
       parserSettings = parserSettings ?? const ParserSettings(),
       super(
         usageGenerator: usageGenerator ?? const StandardRunnerUsageGenerator(),
         persistentOptions: globalOptions,
         builtinSubcommands: [
           if (completion?.enabled ?? true)
             CompletionCommand<T>(hidden: completion?.hideCommand ?? false),
         ],
       );

  /// Runs a command line by parsing [args] and [env] (and [configBroker], when
  /// available) and running the last command on the command line.
  ///
  /// Returns a [Future] with the result. Synchronous work runs immediately,
  /// and a synchronous command result is still delivered on the future.
  ///
  /// Resolves the global configuration and the individual command
  /// configurations before invoking the commands or their middlewares.
  /// Throws a [UsageException] on [args] parse errors and configuration
  /// resolution errors. All discovered parse and resolution errors are included
  /// in the message of that exception.
  ///
  /// The caller may provide a [ContextProvider], otherwise a default, empty
  /// one is created and used.
  ///
  /// Before the command line and its middlewares run, the resolved
  /// [CommandLineRun] is stored on the provider. It says which command or
  /// action option will run and whether the command line has errors / is partial.
  ///
  /// Note: A command line is only run if configuration errors are absent.
  /// An exception is runnables for which [acceptsPartialCommandLine] is true,
  /// where missing mandatory values / subcommands are ignored (but other errors
  /// are still reported and prevent the run). Another exception is running in
  /// completion mode which runs middlewares but not the runnable.
  ///
  /// Returns the result of the nested middleware chain for the commands on
  /// the command line. Each ancestor's middleware wraps the commands that
  /// follow it. Only the last command's [run] is invoked. When every
  /// middleware returns the result of its next handler, the result is that
  /// of the last command.
  ///
  /// An action option ends that chain at the command that defined it.
  /// Middleware runs up through that command, and the option runs instead of
  /// any command.
  ///
  /// When `--help` or `-h` is present, prints usage for the last command
  /// and returns `null` without running any command. Middleware still runs
  /// through the runner, which defines `--help`.
  ///
  /// To make a subcommand which is named like an option, simply define it
  /// like the following example. But typically it is better to define an
  /// action option instead.
  /// ```dart
  ///  CommandImpl.leafWithRunFunction(
  ///    name: 'version',
  ///    aliases: ['--version', '-v'],
  ///    description: 'Display the version',
  ///    run: (CommandContext context) {
  ///      print('version 1.0.0');
  ///    },
  ///  );
  /// ```
  ///
  /// Throws [ConfigDefinitionError] if any command or option *definition* is
  /// invalid, before running any middleware or commands.
  /// A completion request does not check definitions.
  ///
  /// Throws [UsageException] if any configuration input including arguments,
  /// environment variables, and configuration files is invalid,
  /// unless [UsageExceptionSettings.noUsageException] is true.
  Future<T?> run(
    final Iterable<String> args, {
    final Map<String, String>? env,
    final ContextProvider? provider,
  }) async {
    try {
      return await Future.sync(
        () => _run(args, env: env, customProvider: provider),
      );
    } on TypeError catch (error, stackTrace) {
      stderr.writeln(
        ">>> If this happens, O and T may need to be bound explicitly, due to limitations in Dart's generic type inference.\n"
        '    E.g. `CommandRunner<OptionDefinition, int>(...)`\n'
        '${error.runtimeType}: $error\n'
        '$stackTrace',
      );
      rethrow;
    }
  }

  Future<T?> _run(
    final Iterable<String> args, {
    final Map<String, String>? env,
    final ContextProvider? customProvider,
  }) {
    final envVars = env ?? Platform.environment;
    final argList = args.toList();
    final provider = customProvider ?? ContextProvider();

    if (completion.enabled) {
      if (argList.isNotEmpty && argList.first == completeRequestCommand) {
        return _serveCompletionRequest(argList.sublist(1), envVars, provider);
      }
    }

    final contexts = resolveConfigurations(argList, envVars, provider);
    if (contexts == null) return Future<T?>.value(null);

    contexts.provider.store(OriginalCommandLine(argList));

    return runCommandLine(contexts);
  }

  /// Serves a completion request from a shell completion script:
  /// writes the completion alternatives for the partial command line
  /// [words] to [CompletionSettings.sinks].
  ///
  /// Command and option definitions are not checked.
  ///
  /// Completing an option value resolves the configurations of the commands
  /// typed so far and runs their middleware in [CommandRunMode.completion].
  /// The command `run` methods are not called. Subcommand and option-name
  /// completion does not resolve or run middleware.
  ///
  /// The [env] map is used when resolving option values and is also passed
  /// through to custom `ConfigOptionBase.complete` implementations, as
  /// `CompletionContext.environment`.
  ///
  /// [provider] is the one passed to [run]. Completing an option value
  /// resolves configurations and runs middleware with it.
  ///
  /// Exits the process with 0 after writing the response if
  /// [CompletionSettings.exitAfterResponse] is true.
  Future<T?> _serveCompletionRequest(
    final List<String> words,
    final Map<String, String> env,
    final ContextProvider provider,
  ) async {
    final engine = CompletionEngine<O, T>(
      this,
      resolver: resolver,
      parserSettings: parserSettings,
      onError: (final error, final stackTrace) {
        completion.sinks.err.writeln(
          'Completion failed: $error\n$stackTrace',
        );
      },
    );
    final response = await engine.complete(
      words,
      environment: env,
      provider: provider,
    );
    await writeCompletionOutput(this, response.format());
    return null;
  }

  /// Resolves the configurations for all commands on the command line
  /// and returns the list of contexts for the commands.
  ///
  /// On configuration input errors (including command line arguments,
  /// environment variables, and configuration files), a usage error message
  /// is printed and a [UsageException] is thrown.
  /// This behavior can be changed by passing a custom [UsageOutputHandler]
  /// on construction, for example by suppressing UsageException from being
  /// thrown in which case null is returned instead.
  ///
  /// If null is returned, the runner returns null without running any command.
  ///
  /// This method can be overridden by subclasses.
  CommandContext<O, T>? resolveConfigurations(
    final Iterable<String> args,
    final Map<String, String>? env,
    final ContextProvider provider,
  ) {
    try {
      return resolver.resolveConfigurations(
        args,
        env,
        provider,
        runMode: CommandRunMode.execution,
      );
    } on UsageException catch (e, s) {
      final exception = usageOutput.onUsageException(e, fromCommand: this);
      if (exception == null) return null;
      Error.throwWithStackTrace(exception, s);
    }
  }

  @override
  CommandContext<O, T> resolveCmd(
    final ArgParseResult parseResult,
    final Map<String, String>? env,
    final ContextProvider provider,
    final CommandContext<OptionDefinition, T>? prevContext, {
    required final CommandRunMode runMode,
  }) {
    final parsedArgs = NewParsedArgs(parseResult);

    final validateDefinitions = runMode != CommandRunMode.completion;

    final Configuration<O> config = Configuration.resolveNoExcept(
      options: [...persistentOptions, ...options],
      parsedArgs: parsedArgs,
      env: env,
      configBroker: configBroker(prevContext),
      ignoreUnexpectedPositionalArgs: ignoreUnexpectedPositionalArgs,
      validateDefinitions: validateDefinitions,
    );

    // Note, parse errors and positional arguments of [parsedArgs] belong to the
    // regular configuration and are not reported again here.
    final builtinConfig = Configuration.resolveNoExcept(
      options: builtinPersistentOptions,
      parsedArgs: _FilteredParsedArgs(parsedArgs),
      env: env,
      validateDefinitions: validateDefinitions,
    );

    return CommandContext<O, T>(
      command: this,
      config: config,
      builtinConfig: builtinConfig,
      prev: prevContext,
      provider: provider,
      runMode: runMode,
    );
  }

  /// Runs the command line: the middlewares of the commands on the command
  /// line, then the tail command or an action option.
  ///
  /// If a command (or middleware) throws a [UsageException], it is handled by
  /// [usageOutput] the same way as for configuration input errors.
  Future<T?> runCommandLine(final CommandContext<O, T> contexts) async {
    try {
      return await innerRunCommandLine(contexts);
    } on UsageException catch (e, s) {
      // commands may implement custom usage checks and throw UsageException
      final exception = usageOutput.onUsageException(e, fromCommand: this);
      if (exception == null) return null;
      Error.throwWithStackTrace(exception, s);
    }
  }

  /// Runs the commands on the command line as one nested middleware chain.
  ///
  /// The first command's middleware is the outermost span. Each following
  /// command's middleware runs inside the previous command's middleware.
  /// Only the last command's [run] or the action option's [run] is invoked.
  Future<T?> innerRunCommandLine(final CommandContext<O, T> contexts) async {
    return _runNested(contexts);
  }

  /// Runs the remaining commands on the command line as one nested middleware chain.
  FutureOr<T?> _runNested(
    final CommandContext<OptionDefinition, T> context,
  ) {
    final actionOption = context.specifiedActionOption;
    if (actionOption != null) {
      return context.command.runCommand(
        context,
        runNextCommand: (final forwarded) => actionOption.run(forwarded),
      );
    }

    if (context.next == null) {
      return context.command.runCommand(context);
    }

    FutureOr<T?> next(final CommandContext<OptionDefinition, T> forwarded) {
      // (forwarded context may have been replaced by a middleware)
      final next = forwarded.next;
      if (next == null) {
        throw StateError(
          '${forwarded.command.name} has no following command.',
        );
      }
      return _runNested(next);
    }

    return context.command.runCommand(context, runNextCommand: next);
  }

  /// Runs this command runner when it is the last command on the command line.
  ///
  /// By default it prints the usage for the command, but this can be overridden
  /// by subclasses.
  /// See also [CommandDefinition.canRunAsLeafCommand], which needs to be true
  /// to allow this root command to run without any subcommands.
  @override
  FutureOr<T?> runAsLeaf(final CommandContext<O, T> context) {
    usageOutput.printUsage(context.command);
    return null;
  }
}

class OriginalCommandLine {
  final List<String> args;

  OriginalCommandLine(this.args);
}

/// The parsed option values of a command, without its parse errors and
/// positional arguments, which belong to the command's own configuration.
class _FilteredParsedArgs implements ParsedArgs {
  final ParsedArgs _args;

  _FilteredParsedArgs(this._args);

  @override
  bool wasParsed(final ConfigOptionBase option) => _args.wasParsed(option);

  @override
  bool flag(final FlagOption option) => _args.flag(option);

  @override
  String option(final ConfigOptionBase option) => _args.option(option);

  @override
  List<String> multiOption(final MultiOption option) =>
      _args.multiOption(option);

  @override
  List<String> get rest => const [];

  @override
  List<String> get parseErrors => const [];
}
