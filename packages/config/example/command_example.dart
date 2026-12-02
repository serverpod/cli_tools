import 'dart:io' show exitCode;
import 'dart:math' show Random;

import 'package:config/command.dart';
import 'package:config/config.dart';

/// A program with subcommands: `rnd` rolls dice and draws cards.
///
/// It shows the parts of an application that is built on [CommandRunner]:
/// - commands as a [CommandImpl] subclass, as run functions, and as a branch
///   command with subcommands
/// - global, persistent, and positional options
/// - the [CommandContext], with the option values and the objects of the run
/// - middlewares on the runner and on a branch command
/// - output sinks that a test can replace
///
/// Run this example program like so:
/// ```sh
/// dart run example/command_example.dart roll 3
/// dart run example/command_example.dart roll 2 --sides 20 --verbose
/// dart run example/command_example.dart --seed 42 cards draw 5
/// dart run example/command_example.dart cards shuffle --jokers
/// dart run example/command_example.dart cards draw 60
/// dart run example/command_example.dart help cards
/// ```
Future<void> main(final List<String> args) async {
  try {
    exitCode = await buildRunner().run(args) ?? 0;
  } on UsageException {
    // The error and the usage have already been printed.
    exitCode = 1;
  }
}

/// Builds the command tree. The entry point and the tests both call this.
///
/// The sinks default to stdout and stderr. A test passes its own, and reads
/// from them what the run has written:
/// ```dart
/// final err = StringBuffer();
/// final runner = buildRunner(err: err);
/// final result = await runner.run(['cards', 'draw', '60'], env: const {});
/// // result is 1, and err holds 'Error: The deck has only 52 cards.\n'
/// ```
CommandRunner<GlobalOption, int> buildRunner({
  final StringSink? out,
  final StringSink? err,
}) {
  final sinks = OutputSinks(out: out, err: err);
  return CommandRunner<GlobalOption, int>(
    'rnd',
    'Rolls dice and draws cards.',
    globalOptions: GlobalOption.values,
    subcommands: [RollCommand(), cardsCommand()],
    // Help, usage errors, and completion output go to the sinks as well.
    usageOutput: UsageOutputHandler(sinks: sinks),
    completion: CompletionSettings(sinks: sinks),
    // The middlewares of the runner wrap every run, the first one outermost.
    middlewares: [
      // Turns a failure that a command reports into a message and an exit code.
      Middlewares.onError((final error, final stackTrace, final context) {
        if (error is! RndException) {
          Error.throwWithStackTrace(error, stackTrace);
        }
        sinks.err.writeln('Error: ${error.message}');
        return 1;
      }),
      // Stores the objects of the run on the provider, where the commands
      // fetch them.
      Middlewares.onBeforeRun((final context) {
        final seed = context.config.optionalValue(GlobalOption.seed);
        context.provider
          ..store(sinks)
          ..store(Random(seed));
      }),
    ],
  );
}

/// The global options are valid anywhere on the command line.
enum GlobalOption<V extends Object> implements OptionDefinition<V> {
  seed(
    IntOption(
      argName: 'seed',
      envName: 'RND_SEED',
      helpText: 'The seed of the random numbers, for repeatable results.',
    ),
  ),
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

/// The objects of the run that every command uses. A middleware of the
/// runner stores them, see [buildRunner].
extension RndContext on CommandContext<OptionDefinition, int> {
  /// Where the commands write their output.
  StringSink get out => provider.fetch<OutputSinks>().out;

  /// The source of all random numbers.
  Random get random => provider.fetch<Random>();
}

/// A failure that a command reports to the user.
class RndException implements Exception {
  RndException(this.message);

  final String message;
}

///////////////
// The roll command: a command as a class

/// The options of a command are valid after its name.
enum RollOption<V extends Object> implements OptionDefinition<V> {
  dice(
    IntOption(
      argName: 'dice',
      argPos: 0,
      defaultsTo: 1,
      min: 1,
      helpText: 'The number of dice.',
    ),
  ),
  sides(
    IntOption(
      argName: 'sides',
      argAbbrev: 's',
      defaultsTo: 6,
      min: 2,
      helpText: 'The number of sides of each die.',
    ),
  );

  const RollOption(this.option);

  @override
  final ConfigOptionBase<V> option;
}

class RollCommand extends CommandImpl<RollOption, int> {
  RollCommand()
    : super(
        name: 'roll',
        description: 'Rolls dice and prints their sum.',
        options: RollOption.values,
      );

  @override
  int run(final CommandContext<RollOption, int> context) {
    // The options of this command, and a global option.
    final dice = context.config.value(RollOption.dice);
    final sides = context.config.value(RollOption.sides);
    final verbose = context.root().config.value(GlobalOption.verbose);

    var sum = 0;
    for (var i = 1; i <= dice; i++) {
      final roll = context.random.nextInt(sides) + 1;
      if (verbose) context.out.writeln('Die $i: $roll');
      sum += roll;
    }
    context.out.writeln(sum);
    return 0;
  }
}

///////////////
// The cards command: a branch command with a middleware of its own

/// The persistent options of a command are valid after its name and after
/// its subcommands.
enum CardsOption<V extends Object> implements OptionDefinition<V> {
  jokers(
    FlagOption(
      argName: 'jokers',
      negatable: false,
      defaultsTo: false,
      helpText: 'Add two jokers to the deck.',
    ),
  );

  const CardsOption(this.option);

  @override
  final ConfigOptionBase<V> option;
}

enum DrawOption<V extends Object> implements OptionDefinition<V> {
  count(
    IntOption(
      argName: 'count',
      argPos: 0,
      defaultsTo: 1,
      min: 1,
      helpText: 'The number of cards.',
    ),
  );

  const DrawOption(this.option);

  @override
  final ConfigOptionBase<V> option;
}

/// A shuffled deck of cards.
class Deck {
  Deck(final Random random, {required final bool jokers})
    : cards = [
        for (final suit in _suits)
          for (final rank in _ranks) '$rank of $suit',
        if (jokers) ...['Joker', 'Joker'],
      ]..shuffle(random);

  final List<String> cards;

  static const _suits = ['Clubs', 'Diamonds', 'Hearts', 'Spades'];
  static final _ranks = 'Ace 2 3 4 5 6 7 8 9 10 Jack Queen King'.split(' ');
}

/// Builds the `cards` command with its subcommands, which are small enough
/// to be run functions.
///
/// In a larger application, the commands could be [CommandImpl] subclasses,
/// or extend from [Command] if full / advanced control is needed.
Command<CardsOption, int> cardsCommand() {
  return CommandImpl.branch<CardsOption, int>(
    name: 'cards',
    description: 'Draws from a shuffled deck of cards.',
    persistentOptions: CardsOption.values,
    // The middlewares of a command wrap the runs of its subcommands. They run
    // inside those of the runner, so the random numbers are in place.
    middlewares: [
      Middlewares.onBeforeRun((final context) {
        final jokers = context.config.value(CardsOption.jokers);
        context.provider.store(Deck(context.random, jokers: jokers));
      }),
    ],
    subcommands: [
      CommandImpl.leafWithRunFunction<DrawOption, int>(
        name: 'draw',
        description: 'Draws cards from the deck.',
        options: DrawOption.values,
        run: (final context) {
          final count = context.config.value(DrawOption.count);
          final deck = context.provider.fetch<Deck>();
          if (count > deck.cards.length) {
            throw RndException('The deck has only ${deck.cards.length} cards.');
          }
          deck.cards.take(count).forEach(context.out.writeln);
          return 0;
        },
      ),
      CommandImpl.leafWithRunFunction<OptionDefinition, int>(
        name: 'shuffle',
        description: 'Prints the whole deck in shuffled order.',
        run: (final context) {
          context.provider.fetch<Deck>().cards.forEach(context.out.writeln);
          return 0;
        },
      ),
    ],
  );
}
