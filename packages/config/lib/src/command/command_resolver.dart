import '../../config.dart'
    show
        ArgParseResult,
        scanAndParseCommands,
        subcommandRequiredErrorPrefix,
        CommandDefinition,
        OptionDefinition,
        CommandUsageException,
        formatConfigError;
import 'abstract_command.dart';
import 'action_option.dart';
import 'command_context.dart';
import 'command_line_run.dart';
import 'command_runner.dart' show CommandRunner;
import 'context_provider.dart';

/// Interface for the command resolver, which resolves the configurations for
/// each command on the command line.
///
/// Custom implementations of this interface can be used to change the
/// standard command resolution process.
abstract interface class CommandResolver<O extends OptionDefinition, T> {
  /// Resolves the configurations for each command on the command line.
  ///
  /// Returns the chain of resolved command contexts for the commands on the
  /// command line. The first context is for the root command, and has the same
  /// option type [O] as the runner.
  ///
  /// Sets the [CommandLineRun] on the [ContextProvider] for the command line.
  /// It says which command or action option will run and whether the command
  /// line is partial / has usage errors.
  ///
  /// Throws [UsageException] on configuration input errors including
  /// command line arguments, environment variables, and configuration files.
  ///
  /// When [runMode] is [CommandRunMode.completion], those errors are left on
  /// the contexts and no exception is thrown, so a command line that is not
  /// finished can still be completed. Command and option definitions are not
  /// checked. [runMode] is recorded on every context in the chain.
  CommandContext<O, T> resolveConfigurations(
    final Iterable<String> args,
    final Map<String, String>? env,
    final ContextProvider provider, {
    required final CommandRunMode runMode,
  });
}

/// The standard command resolver.
class StandardCommandResolver<O extends OptionDefinition, T>
    implements CommandResolver<O, T> {
  /// The runner whose command tree and parser settings are resolved.
  final CommandRunner<O, T> runner;

  const StandardCommandResolver(this.runner);

  @override
  CommandContext<O, T> resolveConfigurations(
    final Iterable<String> args,
    final Map<String, String>? env,
    final ContextProvider provider, {
    required final CommandRunMode runMode,
  }) {
    final argParseResult = scanAndParseCommands(
      args,
      rootCommand: runner,
      settings: runner.parserSettings,
      validateDefinitions: runMode != CommandRunMode.completion,
    );

    final contextChain = resolveNext(
      argParseResult,
      env,
      provider,
      null,
      runMode: runMode,
    );

    final CommandContext<O, T> contexts = contextChain as CommandContext<O, T>;

    final resolvedRun = _resolveRun(contexts);
    provider.store(resolvedRun);

    throwIfConfigurationErrors(contexts, runMode, resolvedRun);

    return contexts;
  }

  CommandContext<OptionDefinition, T> resolveNext(
    final ArgParseResult<OptionDefinition> argParseResult,
    final Map<String, String>? env,
    final ContextProvider provider,
    final CommandContext<OptionDefinition, T>? prevContext, {
    required final CommandRunMode runMode,
  }) {
    final command = argParseResult.command;
    if (command == null) throw StateError('ArgParseResult.command is null');
    if (command is! AbstractCommand<OptionDefinition, T>) {
      throw StateError(
        'ArgParseResult.command is not an AbstractCommand: ${command.runtimeType}',
      );
    }

    final context = command.resolveCmd(
      argParseResult,
      env,
      provider,
      prevContext,
      runMode: runMode,
    );

    if (argParseResult.child case final ArgParseResult child) {
      final nextContext = resolveNext(
        child,
        env,
        provider,
        context,
        runMode: runMode,
      );
      context.next = nextContext;
    } else {
      context.next = null;
    }

    return context;
  }

  /// Throws a [CommandUsageException] if any command on the command line
  /// has configuration errors, including command line parse errors.
  void throwIfConfigurationErrors(
    final CommandContext contexts,
    final CommandRunMode runMode,
    final CommandLineRun resolvedRun,
  ) {
    // Completion mode: Resolves a partial command line. Errors stay on the
    // contexts for middleware and completion to inspect.
    if (runMode == CommandRunMode.completion) return;

    final commandErrors = <(CommandDefinition, Iterable<String>)>[];
    CommandContext? context = contexts;
    while (context != null) {
      final allErrors = context.config.errors.followedBy(
        context.builtinConfig.errors,
      );
      final errors = resolvedRun.acceptsPartialCommandLine
          ? allErrors.where((final error) => !_isMissingValueError(error))
          : allErrors;
      commandErrors.add((context.command, errors));
      context = context.next;
    }
    _throwIfErrors(commandErrors);
  }

  void _throwIfErrors(
    final Iterable<(CommandDefinition, Iterable<String>)> commandErrors,
  ) {
    final messages = <String>[];
    CommandDefinition? firstCommandWithErrors;

    for (final (command, errors) in commandErrors) {
      if (errors.isEmpty) continue;
      messages.addAll(
        errors.map(
          (final error) => '${command.name}: ${formatConfigError(error)}',
        ),
      );
      firstCommandWithErrors ??= command;
    }

    if (firstCommandWithErrors != null) {
      throw CommandUsageException(messages.join('\n'), firstCommandWithErrors);
    }
  }
}

/// Creates a [CommandLineRun] from the chain of [contexts]:
/// The command or action option that will be invoked, and whether the
/// contexts' resolution is partial.
CommandLineRun _resolveRun<T>(
  final CommandContext<OptionDefinition, T> contexts,
) {
  final runnable = _resolveRunnable(contexts);
  final errors = _allErrors(contexts);
  return CommandLineRun(
    command: runnable.command,
    actionOption: runnable.actionOption,
    hasUsageErrors: errors.isNotEmpty,
    isPartial: _isPartial(errors),
  );
}

/// The command at which a run of [head]'s chain stops, and the action
/// option that runs there, if one was specified.
({
  AbstractCommand<OptionDefinition, T> command,
  ActionOptionMixin? actionOption,
})
_resolveRunnable<T>(final CommandContext<OptionDefinition, T> head) {
  CommandContext<OptionDefinition, T> context = head;
  while (true) {
    final actionOption = context.specifiedActionOption;
    final next = context.next;
    if (actionOption != null || next == null) {
      return (command: context.command, actionOption: actionOption);
    }
    context = next;
  }
}

/// Returns all configuration errors from the chain of [contexts].
List<String> _allErrors<T>(
  final CommandContext<OptionDefinition, T> contexts,
) {
  final errors = <String>[];
  CommandContext? context = contexts;
  while (context != null) {
    errors.addAll(context.config.errors);
    errors.addAll(context.builtinConfig.errors);
    context = context.next;
  }
  return errors;
}

/// Whether any of [errors] reports a missing mandatory value.
///
/// An invalid value, such as an unknown option, does not count.
bool _isPartial(final List<String> errors) {
  return errors.any(_isMissingValueError);
}

/// Whether [error] reports a value that was never supplied.
///
/// `Missing value for option` stays reportable: that option was written
/// on the command line.
bool _isMissingValueError(final String error) {
  if (error.startsWith(subcommandRequiredErrorPrefix)) return true;
  if (error.endsWith('is mandatory')) return true;
  if (error.endsWith('requires one of the options to be provided')) {
    return true;
  }
  return false;
}
