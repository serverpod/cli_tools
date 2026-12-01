import 'dart:async';

import 'package:config/command.dart';
import 'package:config/config.dart';
import 'package:test/test.dart';

import 'command_fixtures.dart';

void main() {
  group('Given a greet command', () {
    late List<String> trace;
    late Command<OptionDefinition, void> greet;
    late CommandLineRun? seen;
    late CommandRunner<OptionDefinition, void> runner;

    setUp(() {
      trace = [];
      seen = null;
      greet = CommandImpl.leafWithRunFunction<OptionDefinition, void>(
        name: 'greet',
        description: 'Greet someone',
        options: const [StringOption(argName: 'name', mandatory: true)],
        run: (final context) {
          trace.add('greet');
          seen ??= context.provider.fetch<CommandLineRun>();
        },
      );
      runner = CommandRunner<OptionDefinition, void>(
        'tool',
        'Tools',
        usageOutput: noUsageErrorOutput,
        subcommands: [greet],
        middlewares: [
          Middlewares.onBeforeRun((final context) {
            trace.add('middleware');
            seen = context.provider.fetch<CommandLineRun>();
          }),
        ],
      );
    });

    group('when greet is run with its name', () {
      setUp(() async {
        await runner.run(['greet', '--name', 'Ada']);
      });

      test('then the middleware sees the run before the command', () {
        expect(trace, ['middleware', 'greet']);
      });

      test('then the runnable is the greet command', () {
        expect(seen?.actionOption, isNull);
        expect(seen?.command, same(greet));
      });

      test('then the command line does not accept a partial line', () {
        expect(seen?.acceptsPartialCommandLine, isFalse);
      });

      test('then the command line is not partial', () {
        expect(seen?.isPartial, isFalse);
      });

      test('then the command line has no errors', () {
        expect(seen?.hasUsageErrors, isFalse);
      });

      test('then the command line is not invalid', () {
        expect(seen?.isInvalid, isFalse);
      });

      test('then the state of the command line is complete', () {
        expect(seen?.lineState, CommandLineState.complete);
      });

      test('then the run is not help', () {
        expect(seen?.isHelp, isFalse);
      });
    });

    group('when help is asked for the runner', () {
      setUp(() async {
        await runner.run(['help']);
      });

      test('then the run is the help command', () {
        expect(seen?.actionOption, isNull);
        expect(seen?.command, isA<HelpCommand<void>>());
        expect(seen?.isHelp, isTrue);
      });

      test('then the command line is not partial', () {
        expect(seen?.isPartial, isFalse);
      });

      test('then the command line has no errors', () {
        expect(seen?.hasUsageErrors, isFalse);
      });
    });

    group('when the name is missing', () {
      late ContextProvider provider;
      late UsageException? error;

      setUp(() async {
        provider = ContextProvider();
        error = await _captureUsageError(
          () => runner.run(['greet'], provider: provider),
        );
      });

      test('then the missing name is reported', () {
        expect(error, isA<UsageException>());
      });

      test('then the resolved run is stored', () {
        final run = provider.fetch<CommandLineRun>();
        expect(run.actionOption, isNull);
        expect(run.command, same(greet));
      });

      test('then the command line is partial', () {
        expect(provider.fetch<CommandLineRun>().isPartial, isTrue);
      });

      test('then the command line has errors', () {
        expect(provider.fetch<CommandLineRun>().hasUsageErrors, isTrue);
      });

      test('then the command line is not invalid', () {
        expect(provider.fetch<CommandLineRun>().isInvalid, isFalse);
      });

      test('then the state of the command line is partial', () {
        expect(
          provider.fetch<CommandLineRun>().lineState,
          CommandLineState.partial,
        );
      });

      test('then the run is not help', () {
        expect(provider.fetch<CommandLineRun>().isHelp, isFalse);
      });

      test('then the command does not run', () {
        expect(trace, isEmpty);
      });
    });

    group('when an unknown option is passed with the name', () {
      late ContextProvider provider;

      setUp(() async {
        provider = ContextProvider();
        await _captureUsageError(
          () => runner.run(
            ['greet', '--name', 'Ada', '--bogus'],
            provider: provider,
          ),
        );
      });

      test('then the command line is not partial', () {
        expect(provider.fetch<CommandLineRun>().isPartial, isFalse);
      });

      test('then the command line has errors', () {
        expect(provider.fetch<CommandLineRun>().hasUsageErrors, isTrue);
      });

      test('then the command line is invalid', () {
        expect(provider.fetch<CommandLineRun>().isInvalid, isTrue);
      });

      test('then the state of the command line is invalid', () {
        expect(
          provider.fetch<CommandLineRun>().lineState,
          CommandLineState.invalid,
        );
      });
    });

    group('when an unknown option is passed without the name', () {
      late ContextProvider provider;

      setUp(() async {
        provider = ContextProvider();
        await _captureUsageError(
          () => runner.run(['greet', '--bogus'], provider: provider),
        );
      });

      test('then the command line is not partial', () {
        expect(provider.fetch<CommandLineRun>().isPartial, isFalse);
      });

      test('then the command line has errors', () {
        expect(provider.fetch<CommandLineRun>().hasUsageErrors, isTrue);
      });

      test('then the command line is invalid', () {
        expect(provider.fetch<CommandLineRun>().isInvalid, isTrue);
      });
    });
  });

  group('Given a greet command with a version action option', () {
    late List<String> trace;
    late _VersionOption version;
    late CommandLineRun? seen;
    late CommandRunner<OptionDefinition, void> runner;

    setUp(() {
      trace = [];
      seen = null;
      version = const _VersionOption();
      final greet = CommandImpl.leafWithRunFunction<OptionDefinition, void>(
        name: 'greet',
        description: 'Greet someone',
        options: [
          version,
          const StringOption(argName: 'name', mandatory: true),
        ],
        run: (final _) => trace.add('greet'),
      );
      runner = CommandRunner<OptionDefinition, void>(
        'tool',
        'Tools',
        usageOutput: noUsageErrorOutput,
        subcommands: [greet],
        middlewares: [
          Middlewares.onBeforeRun((final context) {
            seen = context.provider.fetch<CommandLineRun>();
          }),
        ],
      );
    });

    group('when --version is passed without the name', () {
      setUp(() async {
        await runner.run(['greet', '--version']);
      });

      test('then the runnable is the version action option', () {
        expect(seen?.actionOption, same(version));
        expect(seen?.command.name, 'greet');
      });

      test('then the action option accepts a partial line', () {
        expect(seen?.acceptsPartialCommandLine, isTrue);
      });

      test('then the command line is partial', () {
        expect(seen?.isPartial, isTrue);
      });

      test('then the command line has errors', () {
        expect(seen?.hasUsageErrors, isTrue);
      });

      test('then the command line is not invalid', () {
        expect(seen?.isInvalid, isFalse);
      });

      test('then the run is not help', () {
        expect(seen?.isHelp, isFalse);
      });

      test('then greet does not run', () {
        expect(trace, isEmpty);
      });
    });

    group('when --version is passed with the name', () {
      setUp(() async {
        await runner.run(['greet', '--name', 'Ada', '--version']);
      });

      test('then the command line is not partial', () {
        expect(seen?.actionOption, same(version));
        expect(seen?.isPartial, isFalse);
      });

      test('then the command line has no errors', () {
        expect(seen?.hasUsageErrors, isFalse);
      });
    });
  });

  group('Given a global version action option and a greet command', () {
    late _VersionOption version;
    late CommandLineRun? seen;
    late CommandRunner<OptionDefinition, void> runner;

    setUp(() {
      seen = null;
      version = const _VersionOption();
      runner = CommandRunner<OptionDefinition, void>(
        'tool',
        'Tools',
        globalOptions: [version],
        subcommands: [
          CommandImpl.leafWithRunFunction<OptionDefinition, void>(
            name: 'greet',
            description: 'Greet someone',
            run: (final _) {},
          ),
        ],
        middlewares: [
          Middlewares.onBeforeRun((final context) {
            seen = context.provider.fetch<CommandLineRun>();
          }),
        ],
      );
    });

    group('when --version follows greet', () {
      setUp(() async {
        await runner.run(['greet', '--version']);
      });

      test('then the runnable is the version action option of the runner', () {
        expect(seen?.actionOption, same(version));
        expect(seen?.command, same(runner));
      });

      test('then the command line is not partial', () {
        expect(seen?.isPartial, isFalse);
      });

      test('then the command line has no errors', () {
        expect(seen?.hasUsageErrors, isFalse);
      });

      test('then the run is not help', () {
        expect(seen?.isHelp, isFalse);
      });
    });
  });

  group('Given a runner with a mandatory global option', () {
    const account = StringOption(argName: 'account', mandatory: true);

    late CommandLineRun? seen;
    late CommandRunner<OptionDefinition, void> runner;

    setUp(() {
      seen = null;
      runner = CommandRunner<OptionDefinition, void>(
        'tool',
        'Tools',
        globalOptions: const [account],
        canRunAsLeafCommand: true,
        middlewares: [
          Middlewares.onBeforeRun((final context) {
            seen = context.provider.fetch<CommandLineRun>();
          }),
        ],
      );
    });

    group('when --help is passed without the option', () {
      setUp(() async {
        await runner.run(['--help']);
      });

      test('then the runnable is the help action option', () {
        expect(seen?.actionOption, isA<HelpActionOption>());
        expect(seen?.command, same(runner));
      });

      test('then the command line is partial', () {
        expect(seen?.acceptsPartialCommandLine, isTrue);
        expect(seen?.isPartial, isTrue);
      });

      test('then the command line has errors', () {
        expect(seen?.hasUsageErrors, isTrue);
      });

      test('then the run is help', () {
        expect(seen?.isHelp, isTrue);
      });
    });

    group('when --help is passed with the option', () {
      setUp(() async {
        await runner.run(['--account', 'ada', '--help']);
      });

      test('then the command line is not partial', () {
        expect(seen?.actionOption, isA<HelpActionOption>());
        expect(seen?.isPartial, isFalse);
      });

      test('then the command line has no errors', () {
        expect(seen?.hasUsageErrors, isFalse);
      });

      test('then the run is help', () {
        expect(seen?.isHelp, isTrue);
      });
    });
  });

  group('Given a branch whose option is mandatory '
      'and a subcommand that accepts a partial line', () {
    const account = StringOption(argName: 'account', mandatory: true);

    late _PartialCommand ping;
    late CommandLineRun? seen;
    late CommandRunner<OptionDefinition, void> runner;

    setUp(() {
      seen = null;
      ping = _PartialCommand(name: 'ping', description: 'Ping');
      final remote = CommandImpl.branch<OptionDefinition, void>(
        name: 'remote',
        description: 'Remote',
        persistentOptions: const [account],
        subcommands: [ping],
      );
      runner = CommandRunner<OptionDefinition, void>(
        'tool',
        'Tools',
        usageOutput: noUsageErrorOutput,
        subcommands: [remote],
        middlewares: [
          Middlewares.onBeforeRun((final context) {
            seen = context.provider.fetch<CommandLineRun>();
          }),
        ],
      );
    });

    group('when ping is run without the option', () {
      setUp(() async {
        await runner.run(['remote', 'ping']);
      });

      test('then the runnable is ping', () {
        expect(seen?.actionOption, isNull);
        expect(seen?.command, same(ping));
      });

      test('then the command line is partial', () {
        expect(seen?.acceptsPartialCommandLine, isTrue);
        expect(seen?.isPartial, isTrue);
      });

      test('then the command line has errors', () {
        expect(seen?.hasUsageErrors, isTrue);
      });

      test('then the run is not help', () {
        expect(seen?.isHelp, isFalse);
      });
    });

    group('when ping is run with the option', () {
      setUp(() async {
        await runner.run(['remote', '--account', 'ada', 'ping']);
      });

      test('then the command line is not partial', () {
        expect(seen?.command, same(ping));
        expect(seen?.isPartial, isFalse);
      });

      test('then the command line has no errors', () {
        expect(seen?.hasUsageErrors, isFalse);
      });
    });
  });

  group('Given a greet command that is missing a mandatory option', () {
    late CommandLineRun? seen;
    late CommandRunner<OptionDefinition, void> runner;

    setUp(() {
      seen = null;
      runner = CommandRunner<OptionDefinition, void>(
        'tool',
        'Tools',
        usageOutput: noUsageErrorOutput,
        subcommands: [
          CommandImpl.leafWithRunFunction<OptionDefinition, void>(
            name: 'greet',
            description: 'Greet someone',
            options: const [StringOption(argName: 'name', mandatory: true)],
            run: (final _) {},
          ),
        ],
        middlewares: [
          Middlewares.onBeforeRun((final context) {
            seen = context.provider.fetch<CommandLineRun>();
          }),
        ],
      );
    });

    group('when help is asked for greet', () {
      setUp(() async {
        await runner.run(['help', 'greet']);
      });

      test('then the runnable is the help command for greet', () {
        expect(seen?.actionOption, isNull);
        expect(seen?.command.name, 'greet');
        expect(seen?.command.acceptsPartialCommandLine, isTrue);
      });

      test('then the command line is partial', () {
        expect(seen?.isPartial, isTrue);
      });

      test('then the command line has errors', () {
        expect(seen?.hasUsageErrors, isTrue);
      });

      test('then the run is help', () {
        expect(seen?.isHelp, isTrue);
      });
    });

    group('when --help follows greet', () {
      setUp(() async {
        await runner.run(['greet', '--help']);
      });

      test('then the runnable is the help action option', () {
        expect(seen?.actionOption, isA<HelpActionOption>());
      });

      test('then the command line is partial', () {
        expect(seen?.isPartial, isTrue);
      });

      test('then the command line has errors', () {
        expect(seen?.hasUsageErrors, isTrue);
      });

      test('then the run is help', () {
        expect(seen?.isHelp, isTrue);
      });
    });
  });

  group('Given a version action option that rejects a partial line', () {
    late ContextProvider provider;
    late CommandLineRun? seen;
    late CommandRunner<GlobalOption, void> runner;

    setUp(() {
      provider = ContextProvider();
      seen = null;
      runner = CommandRunner<GlobalOption, void>(
        'tool',
        'Tools',
        globalOptions: GlobalOption.values,
        usageOutput: noUsageErrorOutput,
        subcommands: [
          CommandImpl.leafWithRunFunction<OptionDefinition, void>(
            name: 'greet',
            description: 'Greet someone',
            options: const [StringOption(argName: 'name', mandatory: true)],
            run: (final _) {},
          ),
        ],
        middlewares: [
          Middlewares.onBeforeRun((final context) {
            seen = context.provider.fetch<CommandLineRun>();
          }),
        ],
      );
    });

    group('when --version is passed with the name', () {
      setUp(() async {
        await runner.run(
          ['greet', '--name', 'Ada', '--version'],
          provider: provider,
        );
      });

      test('then the runnable is the version action option of the runner', () {
        expect(seen?.actionOption, same(GlobalOption.version.option));
        expect(seen?.command, same(runner));
      });

      test('then the command line is not partial', () {
        expect(seen?.acceptsPartialCommandLine, isFalse);
        expect(seen?.isPartial, isFalse);
      });

      test('then the command line has no errors', () {
        expect(seen?.hasUsageErrors, isFalse);
      });

      test('then the run is not help', () {
        expect(seen?.isHelp, isFalse);
      });

      test('then the caller provider holds that run', () {
        expect(provider.fetch<CommandLineRun>(), same(seen));
      });
    });

    group('when --version is passed without the name', () {
      late UsageException? error;

      setUp(() async {
        error = await _captureUsageError(
          () => runner.run(['greet', '--version'], provider: provider),
        );
      });

      test('then the missing name is reported', () {
        expect(error, isA<UsageException>());
      });

      test('then the resolved run is stored', () {
        final run = provider.fetch<CommandLineRun>();
        expect(run.actionOption, same(GlobalOption.version.option));
        expect(run.command, same(runner));
      });

      test('then the command line is partial', () {
        expect(provider.fetch<CommandLineRun>().isPartial, isTrue);
      });

      test('then the command line has errors', () {
        expect(provider.fetch<CommandLineRun>().hasUsageErrors, isTrue);
      });

      test('then the run is not help', () {
        expect(provider.fetch<CommandLineRun>().isHelp, isFalse);
      });

      test('then no middleware runs', () {
        expect(seen, isNull);
      });
    });
  });

  group('Given a profile option of the runner '
      'and a greet command with optional options', () {
    late CommandLineRun? seen;
    late List<String> greetErrors;
    late CommandRunner<OptionDefinition, void> runner;

    setUp(() {
      seen = null;
      greetErrors = [];
      runner = CommandRunner<OptionDefinition, void>(
        'tool',
        'Tools',
        globalOptions: const [StringOption(argName: 'profile')],
        completion: CompletionSettings(
          sinks: OutputSinks(out: StringBuffer(), err: StringBuffer()),
        ),
        subcommands: [
          CommandImpl.leafWithRunFunction<OptionDefinition, void>(
            name: 'greet',
            description: 'Greet someone',
            options: const [
              StringOption(argName: 'name', argAbbrev: 'n'),
              IntOption(argName: 'times'),
              FlagOption(argName: 'verbose', argAbbrev: 'v'),
            ],
            run: (final _) {},
          ),
        ],
        middlewares: [
          Middlewares.onBeforeRun((final context) {
            seen = context.provider.fetch<CommandLineRun>();
            greetErrors = context.leaf().config.errors.toList();
          }),
        ],
      );
    });

    group('when the value of the name is completed as a separate word', () {
      setUp(() async {
        await runner.run(['__complete', 'greet', '--name', ''], env: const {});
      });

      test('then the middleware sees a command line with errors', () {
        expect(seen?.hasUsageErrors, isTrue);
      });

      test('then the command line is partial', () {
        expect(seen?.isPartial, isTrue);
      });

      test('then the command line is not invalid', () {
        expect(seen?.isInvalid, isFalse);
      });

      test('then the missing value stays an error of greet', () {
        expect(greetErrors, ['Missing value for option: --name']);
      });
    });

    group('when the value of the name is completed '
        'after its abbreviation in a cluster', () {
      setUp(() async {
        await runner.run(['__complete', 'greet', '-vn', ''], env: const {});
      });

      test('then the command line is partial', () {
        expect(seen?.isPartial, isTrue);
      });
    });

    group('when the value of the name is completed after an equals sign', () {
      setUp(() async {
        await runner.run(['__complete', 'greet', '--name='], env: const {});
      });

      test('then the middleware sees a command line without errors', () {
        expect(seen?.hasUsageErrors, isFalse);
      });
    });

    group('when the value of the name is completed '
        'after an invalid value of another option', () {
      setUp(() async {
        await runner.run(
          ['__complete', 'greet', '--times', 'x', '--name', ''],
          env: const {},
        );
      });

      test('then the command line is invalid', () {
        expect(seen?.isInvalid, isTrue);
      });

      test('then the command line is not partial', () {
        expect(seen?.isPartial, isFalse);
      });
    });

    group('when the value of the profile is completed '
        'before a subcommand is named', () {
      setUp(() async {
        await runner.run(['__complete', '--profile', ''], env: const {});
      });

      test('then the command line is partial', () {
        expect(seen?.isPartial, isTrue);
      });
    });
  });

  group('Given a runner with two options that are mutually exclusive '
      'and a greet command with an optional name', () {
    const server = StringOption(
      argName: 'server',
      group: MutuallyExclusive('target'),
    );
    const url = StringOption(
      argName: 'url',
      group: MutuallyExclusive('target'),
    );

    late CommandLineRun? seen;
    late String? serverError;
    late CommandRunner<OptionDefinition, void> runner;

    setUp(() {
      seen = null;
      serverError = null;
      runner = CommandRunner<OptionDefinition, void>(
        'tool',
        'Tools',
        globalOptions: const [server, url],
        completion: CompletionSettings(
          sinks: OutputSinks(out: StringBuffer(), err: StringBuffer()),
        ),
        subcommands: [
          CommandImpl.leafWithRunFunction<OptionDefinition, void>(
            name: 'greet',
            description: 'Greet someone',
            options: const [StringOption(argName: 'name')],
            run: (final _) {},
          ),
        ],
        middlewares: [
          Middlewares.onBeforeRun((final context) {
            seen = context.provider.fetch<CommandLineRun>();
            serverError = context.config.error(server);
          }),
        ],
      );
    });

    group('when the value of the name is completed '
        'after both of the exclusive options', () {
      setUp(() async {
        await runner.run(
          ['__complete', '--server', 'eu', '--url', 'u', 'greet', '--name='],
          env: const {},
        );
      });

      test('then the command line is invalid', () {
        expect(seen?.isInvalid, isTrue);
      });

      test('then the server option itself has no error', () {
        expect(serverError, isNull);
      });
    });

    group('when the value of the name is completed '
        'after one of the exclusive options', () {
      setUp(() async {
        await runner.run(
          ['__complete', '--server', 'eu', 'greet', '--name='],
          env: const {},
        );
      });

      test('then the command line has no errors', () {
        expect(seen?.hasUsageErrors, isFalse);
      });
    });
  });
}

enum GlobalOption<V extends Object> implements OptionDefinition<V> {
  version(_StrictVersion());

  const GlobalOption(this.option);

  @override
  final ConfigOptionBase<V> option;
}

class _StrictVersion extends FlagOption with ActionOptionMixin<bool> {
  const _StrictVersion() : super(argName: 'version', negatable: false);

  @override
  bool get acceptsPartialCommandLine => false;

  @override
  FutureOr<R?> run<O extends OptionDefinition, R>(
    final CommandContext<O, R> context,
  ) => null;
}

class _VersionOption extends FlagOption with ActionOptionMixin<bool> {
  const _VersionOption() : super(argName: 'version', negatable: false);

  @override
  FutureOr<R?> run<O extends OptionDefinition, R>(
    final CommandContext<O, R> context,
  ) => null;
}

class _PartialCommand extends CommandImpl<OptionDefinition, void> {
  _PartialCommand({required super.name, required super.description});

  @override
  bool get acceptsPartialCommandLine => true;

  @override
  FutureOr<void> run(final CommandContext<OptionDefinition, void> context) =>
      null;
}

Future<UsageException?> _captureUsageError(
  final FutureOr<Object?> Function() body,
) async {
  try {
    await body();
  } on UsageException catch (error) {
    return error;
  }
  return null;
}
