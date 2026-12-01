import '../../config.dart' show OptionDefinition;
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
/// final run = context.provider.fetch<CommandLineRun<int>>();
/// ```
class CommandLineRun<T> {
  /// The command that runs, or the command on which [actionOption] was specified.
  final AbstractCommand<OptionDefinition, T> command;

  /// The action option that runs instead of [command], when one was specified.
  ///
  /// The run stops at the first command that has one. A global action option
  /// such as `--help` stops the run at the command that defined it.
  final ActionOptionMixin? actionOption;

  /// Whether a mandatory value was left out on some command.
  ///
  /// A mandatory option, a mandatory group, or a required subcommand is
  /// missing. When [acceptsPartialCommandLine] is true, those errors stay
  /// on the command contexts and the run still starts. Otherwise they are
  /// reported as a usage error before any middleware or command runs.
  final bool partial;

  const CommandLineRun({
    required this.command,
    required this.actionOption,
    required this.partial,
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
