import 'dart:async' show FutureOr;

import 'package:collection/collection.dart';

import '../../config.dart'
    show OptionDefinition, CommandUsageDefinition, CommandAliasesDefinition;
import 'abstract_command.dart' show AbstractCommand;
import 'command.dart' show Command;
import 'command_context.dart' show CommandContext;

/// Standard built-in help command.
///
/// This command is hidden (not shown in the help output) but automatically
/// added as subcommand to all commands that have subcommands.
/// This enables the syntax `help build` for all commands in the command tree.
///
/// When specified last on the command line it will show the help for the prior
/// command, e.g. `build help`. By extending this class and overriding [run]
/// this help output can be customized. Some command systems provide a more
/// extensive user guide when help is specified last in this way.
class HelpCommand<T> extends Command<OptionDefinition, T> {
  @override
  final String name = 'help';

  HelpCommand()
    : super(
        usageDefinition: const CommandUsageDefinition(
          description: 'Show help for a command.',
          hidden: true,
          invocation: 'help [<command>]',
        ),
        aliasesDefinition: const CommandAliasesDefinition(),
      );

  /// Help is shown for partial command lines, e.g. when the preceding
  /// command is missing mandatory options or a subcommand.
  @override
  bool get acceptsPartialCommandLine => true;

  @override
  bool get canRunAsLeafCommand => true;

  /// The sibling commands of this help command, i.e. the commands it can
  /// show help for (including itself, i.e. `help help`), wrapped so that
  /// `help <command>` shows usage.
  @override
  List<Command<OptionDefinition, T>> get subcommands => [
    ..._helpSubcommands(
      this,
      parent.subcommands.whereNot((final command) => command.name == name),
    ),
    _HelpSubcommand(parent: this, subcommand: this),
  ];

  @override
  FutureOr<T?> run(final CommandContext context) {
    // If run is called, this is the last command on the command line -
    // show the help for the previous command.
    final parent = context.prev;
    if (parent == null) throw StateError('A parent command is expected');
    printCommandUsage(parent);
    return null;
  }
}

/// Wraps the visible [commands] in [_HelpSubcommand]s.
List<Command<OptionDefinition, T>> _helpSubcommands<T>(
  final AbstractCommand<OptionDefinition, T> parent,
  final Iterable<Command<OptionDefinition, T>> commands,
) {
  return commands
      .whereNot((final command) => command.usageDefinition.hidden)
      .map(
        (final command) => _HelpSubcommand(
          parent: parent,
          subcommand: command,
        ),
      )
      .toList();
}

/// Wrapper that represents each actual subcommand but produces its usage help
/// instead of running it. By representing each subcommand to the parser,
/// it will correctly validate the command line with a 'help' command.
class _HelpSubcommand<T> extends Command<OptionDefinition, T> {
  @override
  String get name => _subcommand.name;

  @override
  CommandUsageDefinition get usageDefinition => _subcommand.usageDefinition;

  @override
  CommandAliasesDefinition get aliasesDefinition =>
      _subcommand.aliasesDefinition;

  @override
  List<OptionDefinition> get persistentOptions => _subcommand.persistentOptions;

  @override
  List<OptionDefinition> get options => _subcommand.options;

  /// The subcommands are wrapped as well, so that `help a b` shows the help
  /// for the nested command `b` instead of running it.
  @override
  List<Command<OptionDefinition, T>> get subcommands =>
      _helpSubcommands(this, _subcommand.subcommands);

  /// The usage of the represented command, as shown by its `--help` option.
  @override
  String get usage => _subcommand.usage;

  final Command<OptionDefinition, T> _subcommand;

  _HelpSubcommand({
    required final AbstractCommand<OptionDefinition, T> parent,
    required final Command<OptionDefinition, T> subcommand,
  }) : _subcommand = subcommand {
    this.parent = parent;
  }

  /// Help is shown for a command whether or not it requires a subcommand.
  @override
  bool get canRunAsLeafCommand => true;

  /// The represented command's options are mirrored for parsing but need
  /// not be complete or valid to show its usage.
  @override
  bool get acceptsPartialCommandLine => true;

  @override
  FutureOr<T?> run(final CommandContext context) {
    printCommandUsage(context);
    return null;
  }
}

/// Provides a convenient way to check if a command is a help command.
extension IsHelpCommand on AbstractCommand {
  /// Whether this command is a help command.
  bool get isHelpCommand => this is HelpCommand || this is _HelpSubcommand;
}

/// Prints the usage of the contest's command to the usage output,
/// via the root command's [UsageOutputHandler].
void printCommandUsage(final CommandContext context) {
  context.command.runner.usageOutput.printUsage(context.command);
}
