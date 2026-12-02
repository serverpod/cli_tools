import 'dart:io' show exitCode;

import 'package:config/command.dart';
import 'package:config/config.dart';

/// A small program that does one thing: it prints a series of timestamps.
///
/// A [CommandRunner] is all that it takes. The options are typed and validated,
/// and `--help`, usage errors, and shell completion are built in.
///
/// Run this example program like so:
/// ```sh
/// dart run example/main.dart 3
/// dart run example/main.dart 3 --interval 12h --start 2026-01-01
/// SERIES_INTERVAL=90m dart run example/main.dart --count 3
/// dart run example/main.dart --help
/// ```
Future<void> main(final List<String> args) async {
  try {
    exitCode = await SeriesRunner().run(args) ?? 0;
  } on UsageException {
    // The error and the usage have already been printed.
    exitCode = 1;
  }
}

/// The options of the program.
///
/// Each definition serves the command line, the environment, the usage text,
/// and the shell completion.
enum SeriesOption<V extends Object> implements OptionDefinition<V> {
  count(
    IntOption(
      argName: 'count',
      argAbbrev: 'c',
      argPos: 0, // can also be given as the first argument
      mandatory: true,
      min: 1,
      helpText: 'The number of timestamps.',
    ),
  ),
  interval(
    DurationOption(
      argName: 'interval',
      argAbbrev: 'i',
      envName: 'SERIES_INTERVAL', // can also be given in the environment
      defaultsTo: Duration(days: 1),
      helpText: 'The time between two timestamps.',
    ),
  ),
  start(
    DateTimeOption(
      argName: 'start',
      helpText: 'The first timestamp. The default is the current time.',
    ),
  );

  const SeriesOption(this.option);

  @override
  final ConfigOptionBase<V> option;
}

/// The program: a runner that has the options and does the work.
class SeriesRunner extends CommandRunner<SeriesOption, int> {
  SeriesRunner()
    : super(
        'series',
        'Prints a series of timestamps.',
        options: SeriesOption.values,
      );

  @override
  int runAsLeaf(final CommandContext<SeriesOption, int> context) {
    // An option that is mandatory or has a default is read with `value`.
    // Any other option is read with `optionalValue`, which is nullable.
    final count = context.config.value(SeriesOption.count);
    final interval = context.config.value(SeriesOption.interval);
    final start = context.config.optionalValue(SeriesOption.start);

    final first = start ?? DateTime.now();
    for (var i = 0; i < count; i++) {
      print(first.add(interval * i));
    }
    return 0;
  }
}
