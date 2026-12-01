import 'abstract_command.dart';
import 'action_option.dart';
import 'builtin_global_option.dart' show HelpActionOption;
import 'context_provider.dart';
import 'help_command.dart' show IsHelpCommand;

/// What one run of a command line will invoke, and whether that line is partial.
///
/// `CommandRunner` stores one on the [ContextProvider] before it invokes the
/// command line and its middlewares. Fetch it from any of them:
///
/// ```dart
/// final run = context.provider.fetch<CommandLineRun>();
/// ```
///
/// Note: A command line is only run if configuration errors are absent.
/// An exception is runnables for which [acceptsPartialCommandLine] is true,
/// where missing mandatory values / subcommands are ignored (but other errors
/// are still reported and prevent the run). Another exception is running in
/// completion mode which runs middlewares but not the runnable.
class CommandLineRun {
  /// The command that runs, or the command on which [actionOption] was specified.
  final AbstractCommand command;

  /// The action option that runs instead of [command], when one was specified.
  ///
  /// The run stops at the first command that has one. A global action option
  /// such as `--help` stops the run at the command that defined it.
  final ActionOptionMixin? actionOption;

  /// Whether usage errors are present.
  /// During a run, this can only be true when [acceptsPartialCommandLine] is
  /// true or when running in completion mode.
  final bool hasUsageErrors;

  /// Whether a mandatory value was left out on some command.
  ///
  /// A mandatory option, a mandatory group, or a required subcommand is
  /// missing. When [acceptsPartialCommandLine] is true, those errors stay
  /// on the command contexts and the run still starts.
  ///
  /// If this is true, [hasUsageErrors] is also true.
  final bool isPartial;

  const CommandLineRun({
    required this.command,
    required this.actionOption,
    required this.hasUsageErrors,
    required this.isPartial,
  });

  /// Whether [command] / [actionOption] accepts a partial command line.
  bool get acceptsPartialCommandLine =>
      actionOption?.acceptsPartialCommandLine ??
      command.acceptsPartialCommandLine;

  /// Whether this run is a help command / help action option.
  ///
  /// Note: Help runs often have partial command lines.
  bool get isHelp => actionOption is HelpActionOption || command.isHelpCommand;
}
