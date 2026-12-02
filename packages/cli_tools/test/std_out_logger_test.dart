import 'package:cli_tools/cli_tools.dart';
import 'package:test/test.dart';

import 'test_utils/io_helper.dart';

void main() {
  group('Given a StdOutLogger with default settings', () {
    final logger = StdOutLogger(LogLevel.debug);

    test('when logging debug message '
        'then log output is written to stdout and correct', () async {
      final (:stdout, :stderr, :stdin) = await collectOutput(
        () => logger.debug('debug message'),
      );
      expect(stdout.output, 'DEBUG: debug message\n');
      expect(stderr.output, '');
    });

    test('when logging info message '
        'then log output is written to stdout and correct', () async {
      final (:stdout, :stderr, :stdin) = await collectOutput(
        () => logger.info('info message'),
      );
      expect(stdout.output, 'info message\n');
      expect(stderr.output, '');
    });

    test('when logging warning message '
        'then log output is written to stdout and correct', () async {
      final (:stdout, :stderr, :stdin) = await collectOutput(
        () => logger.warning('warning message'),
      );
      expect(stdout.output, 'WARNING: warning message\n');
      expect(stderr.output, '');
    });

    test('when logging error message via log method'
        'then log output is written to stdout and correct', () async {
      final (:stdout, :stderr, :stdin) = await collectOutput(
        () => logger.log('error message', LogLevel.error),
      );
      expect(stdout.output, 'ERROR: error message\n');
      expect(stderr.output, '');
    });

    test('when logging debug message via log method'
        'then log output is written to stdout and correct', () async {
      final (:stdout, :stderr, :stdin) = await collectOutput(
        () => logger.log('debug message', LogLevel.debug),
      );
      expect(stdout.output, 'DEBUG: debug message\n');
      expect(stderr.output, '');
    });

    test('when logging info message via log method'
        'then log output is written to stdout and correct', () async {
      final (:stdout, :stderr, :stdin) = await collectOutput(
        () => logger.log('info message', LogLevel.info),
      );
      expect(stdout.output, 'info message\n');
      expect(stderr.output, '');
    });

    test('when logging warning message via log method'
        'then log output is written to stdout and correct', () async {
      final (:stdout, :stderr, :stdin) = await collectOutput(
        () => logger.log('warning message', LogLevel.warning),
      );
      expect(stdout.output, 'WARNING: warning message\n');
      expect(stderr.output, '');
    });

    test('when logging error message '
        'then log output is written to stdout and correct', () async {
      final (:stdout, :stderr, :stdin) = await collectOutput(
        () => logger.error('error message'),
      );
      expect(stdout.output, 'ERROR: error message\n');
      expect(stderr.output, '');
    });
  });

  group('Given a StdOutLogger with warning log-to-stderr threshold', () {
    final logger = StdOutLogger(
      LogLevel.debug,
      logToStderrLevelThreshold: LogLevel.warning,
    );

    test('when logging debug message '
        'then log output is written to stdout and correct', () async {
      final (:stdout, :stderr, :stdin) = await collectOutput(
        () => logger.debug('debug message'),
      );
      expect(stdout.output, 'DEBUG: debug message\n');
      expect(stderr.output, '');
    });

    test('when logging info message '
        'then log output is written to stdout and correct', () async {
      final (:stdout, :stderr, :stdin) = await collectOutput(
        () => logger.info('info message'),
      );
      expect(stdout.output, 'info message\n');
      expect(stderr.output, '');
    });

    test('when logging warning message '
        'then log output is written to stderr and correct', () async {
      final (:stdout, :stderr, :stdin) = await collectOutput(
        () => logger.warning('warning message'),
      );
      expect(stdout.output, '');
      expect(stderr.output, 'WARNING: warning message\n');
    });

    test('when logging error message '
        'then log output is written to stderr and correct', () async {
      final (:stdout, :stderr, :stdin) = await collectOutput(
        () => logger.error('error message'),
      );
      expect(stdout.output, '');
      expect(stderr.output, 'ERROR: error message\n');
    });
  });

  group('Given a StdOutLogger without ANSI support', () {
    final logger = StdOutLogger(LogLevel.debug);

    test('when logging an info message in a box with a title '
        'then the box frames the message', () async {
      final (:stdout, :stderr, :stdin) = await collectOutput(
        () =>
            logger.info('hello world', type: const BoxLogType(title: 'title')),
      );

      expect(
        stdout.output,
        '┌─ title ─────┐\n'
        '│ hello world │\n'
        '└─────────────┘\n',
      );
      expect(stderr.output, '');
    });

    test('when logging a warning message in a box without a title '
        'then the box frames the message without a level prefix', () async {
      final (:stdout, :stderr, :stdin) = await collectOutput(
        () => logger.warning('warning message', type: const BoxLogType()),
      );

      expect(
        stdout.output,
        '┌─────────────────┐\n'
        '│ warning message │\n'
        '└─────────────────┘\n',
      );
      expect(stderr.output, '');
    });

    test('when logging a message with ANSI escape codes in a box '
        'then the escape codes do not count toward the line widths', () async {
      final (:stdout, :stderr, :stdin) = await collectOutput(
        () => logger.info(
          'plain line\n\x1B[1mbold\x1B[0m',
          type: const BoxLogType(title: '\x1B[36mtitle\x1B[0m'),
        ),
      );

      expect(
        stdout.output,
        '┌─ \x1B[36mtitle\x1B[0m ────┐\n'
        '│ plain line │\n'
        '│ \x1B[1mbold\x1B[0m       │\n'
        '└────────────┘\n',
      );
      expect(stderr.output, '');
    });

    test('when logging a message longer than the terminal width '
        'then the message is wrapped at spaces', () async {
      final (:stdout, :stderr, :stdin) = await collectOutput(
        () => logger.info('  ${'a' * 70} ${'b' * 9} c'),
      );

      expect(stdout.output, '  ${'a' * 70}\n${'b' * 9} c\n');
      expect(stderr.output, '');
    });

    test('when logging a message with ANSI escape codes '
        'that fits the terminal width '
        'then the message is not wrapped', () async {
      final (:stdout, :stderr, :stdin) = await collectOutput(
        () => logger.info('\x1B[1m${'a' * 70}\x1B[0m ${'b' * 9}'),
      );

      expect(stdout.output, '\x1B[1m${'a' * 70}\x1B[0m ${'b' * 9}\n');
      expect(stderr.output, '');
    });

    test('when logging a message with ANSI escape codes in a box '
        'that fits the box width '
        'then the message is not wrapped', () async {
      final (:stdout, :stderr, :stdin) = await collectOutput(
        () => logger.info(
          '\x1B[1m${'a' * 66}\x1B[0m ${'b' * 9}',
          type: const BoxLogType(),
        ),
      );

      expect(
        stdout.output,
        '┌${'─' * 78}┐\n'
        '│ \x1B[1m${'a' * 66}\x1B[0m ${'b' * 9} │\n'
        '└${'─' * 78}┘\n',
      );
      expect(stderr.output, '');
    });

    test('when logging a message with an ANSI escape sequence '
        'that contains a space '
        'then the message is not wrapped inside the sequence', () async {
      final message = '\x1B]0;${'a' * 75} b\x07hello';
      final (:stdout, :stderr, :stdin) = await collectOutput(
        () => logger.info(message, type: const BoxLogType()),
      );

      expect(
        stdout.output,
        '┌───────┐\n'
        '│ $message │\n'
        '└───────┘\n',
      );
      expect(stderr.output, '');
    });
  });
}
