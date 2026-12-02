import 'package:cli_tools/cli_tools.dart';
import 'package:test/test.dart';

import 'test_utils/io_helper.dart';

// Whether ANSI escapes are supported is decided at the first log call and then
// cached for the rest of the isolate. Each test file runs in its own isolate,
// so these tests are kept apart from the tests without ANSI support, and every
// test in this file must use `ansiSupported: true`.
void main() {
  const yellow = '\x1B[33m';
  const red = '\x1B[91m';
  const reset = '\x1B[0m';

  group('Given a StdOutLogger with ANSI support', () {
    final logger = StdOutLogger(LogLevel.debug);

    test('when logging a warning message '
        'then the message is colored without a level prefix', () async {
      final (:stdout, :stderr, :stdin) = await collectOutput(
        () => logger.warning('warning message'),
        ansiSupported: true,
      );

      expect(stdout.output, '${yellow}warning message$reset\n');
      expect(stderr.output, '');
    });

    test('when logging an info message in a box with a title '
        'then the box is not colored', () async {
      final (:stdout, :stderr, :stdin) = await collectOutput(
        () =>
            logger.info('info message', type: const BoxLogType(title: 'title')),
        ansiSupported: true,
      );

      expect(
        stdout.output,
        '┌─ title ──────┐\n'
        '│ info message │\n'
        '└──────────────┘\n',
      );
      expect(stderr.output, '');
    });

    test('when logging a warning message in a box with a title '
        'then the colored box has lines of equal width', () async {
      final (:stdout, :stderr, :stdin) = await collectOutput(
        () => logger.warning('warning', type: const BoxLogType(title: 'warn')),
        ansiSupported: true,
      );

      expect(
        stdout.output,
        '$yellow'
        '┌─ warn ──┐\n'
        '│ warning │\n'
        '└─────────┘'
        '$reset\n',
      );
      expect(stderr.output, '');
    });
    test('when logging a warning message that fits the terminal width '
        'then the colored message is not wrapped', () async {
      final message = '${'a' * 70} ${'b' * 9}';
      final (:stdout, :stderr, :stdin) = await collectOutput(
        () => logger.warning(message),
        ansiSupported: true,
      );

      expect(stdout.output, '$yellow$message$reset\n');
      expect(stderr.output, '');
    });
    test('when logging a warning message in a box '
        'with a reset code in the message '
        'then the level color continues after the reset', () async {
      final (:stdout, :stderr, :stdin) = await collectOutput(
        () => logger.warning(
          '\x1B[1mbold$reset text',
          type: const BoxLogType(),
        ),
        ansiSupported: true,
      );

      expect(
        stdout.output,
        '$yellow'
        '┌───────────┐\n'
        '│ \x1B[1mbold$reset$yellow text │\n'
        '└───────────┘'
        '$reset\n',
      );
      expect(stderr.output, '');
    });
    test('when logging a warning message with a trailing space '
        'that fits the terminal width without the space '
        'then the colored message is not wrapped', () async {
      final (:stdout, :stderr, :stdin) = await collectOutput(
        () => logger.warning('${'a' * 80} '),
        ansiSupported: true,
      );

      expect(stdout.output, '$yellow${'a' * 80}$reset\n');
      expect(stderr.output, '');
    });

    test('when logging an indented warning message '
        'with a word longer than the terminal width '
        'then the colored message keeps its indentation on one line', () async {
      final (:stdout, :stderr, :stdin) = await collectOutput(
        () => logger.warning('  ${'a' * 79}'),
        ansiSupported: true,
      );

      expect(stdout.output, '$yellow  ${'a' * 79}$reset\n');
      expect(stderr.output, '');
    });
  });

  group('Given a StdOutLogger with ANSI support '
      'and warning log-to-stderr threshold', () {
    final logger = StdOutLogger(
      LogLevel.debug,
      logToStderrLevelThreshold: LogLevel.warning,
    );

    test('when logging an error message in a box '
        'then the colored box is written to stderr', () async {
      final (:stdout, :stderr, :stdin) = await collectOutput(
        () => logger.error('error', type: const BoxLogType()),
        ansiSupported: true,
      );

      expect(stdout.output, '');
      expect(
        stderr.output,
        '$red'
        '┌───────┐\n'
        '│ error │\n'
        '└───────┘'
        '$reset\n',
      );
    });
  });
}
