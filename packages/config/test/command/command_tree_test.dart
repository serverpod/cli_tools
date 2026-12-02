import 'package:config/command.dart';
import 'package:config/config.dart';
import 'package:test/test.dart';

void main() {
  group('Given a command runner named tool', () {
    final runner = CommandRunner(
      'tool',
      'Builds artifacts',
      rootFooter: 'See docs',
    );

    test('when reading its name then the executable name is returned', () {
      expect(runner.name, 'tool');
    });

    test(
      'when reading the executable name '
      'then the name passed to the runner is returned',
      () {
        expect(runner.executableName, 'tool');
      },
    );

    test('when reading usage then the description is available', () {
      expect(runner.usageDefinition.description, 'Builds artifacts');
    });

    test('when reading usage then the footer is available', () {
      expect(runner.usageDefinition.usageFooter, 'See docs');
    });

    test('when reading subcommands then the list is empty', () {
      expect(runner.subcommands, isEmpty);
    });

    test('when reading canRunAsLeafCommand then it is false', () {
      expect(runner.canRunAsLeafCommand, isFalse);
    });

    test('when reading global options then there are none', () {
      expect(runner.globalOptions, isEmpty);
    });

    test(
      'when reading the built-in global options '
      'then the help flag and the completion option are included '
      'since there are no subcommands',
      () {
        expect(
          runner.builtinPersistentOptions.map(
            (final option) => option.option.argName,
          ),
          ['help', 'completion'],
        );
      },
    );

    test(
      'when a subcommand is added afterwards '
      'then the completion option gives way to the completion command',
      () {
        final runner = CommandRunner('tool', 'Tools')
          ..addSubcommand(
            CommandImpl.leafWithRunFunction(
              name: 'build',
              description: 'Build',
              run: (final _) => null,
            ),
          );
        expect(runner.builtinPersistentOptions, [BuiltinGlobalOption.help]);
        expect(runner.subcommands.map((final c) => c.name), [
          'build',
          'completion',
          'help',
        ]);
      },
    );
  });

  group('Given a runner with completion disabled', () {
    final runner = CommandRunner(
      'tool',
      'Tools',
      completion: CompletionSettings.disabled,
    );

    test(
      'when reading the built-in global options '
      'then only the help flag is included',
      () {
        expect(
          runner.builtinPersistentOptions.map(
            (final option) => option.option.argName,
          ),
          ['help'],
        );
      },
    );
  });

  group('Given a runner that can run as a leaf', () {
    final runner = CommandRunner(
      'tool',
      'Tools',
      canRunAsLeafCommand: true,
    );

    test('when reading canRunAsLeafCommand then it is true', () {
      expect(runner.canRunAsLeafCommand, isTrue);
    });
  });

  group('Given a runner with a global option', () {
    const verbose = FlagOption(argName: 'verbose', defaultsTo: false);
    final runner = CommandRunner(
      'tool',
      'Tools',
      globalOptions: [verbose],
    );

    test(
      'when reading global options '
      'then only the user option is included',
      () {
        expect(
          runner.globalOptions.map((final option) => option.option.argName),
          ['verbose'],
        );
      },
    );
  });

  group('Given a runner with a positional regular option', () {
    const path = StringOption(argName: 'path', argPos: 0, mandatory: true);
    final runner = CommandRunner<OptionDefinition, void>(
      'tool',
      'Tools',
      options: [path],
    );

    test('when reading options then the option is included', () {
      expect(runner.options, [path]);
    });

    test('when reading global options then there are none', () {
      expect(runner.globalOptions, isEmpty);
    });

    test(
      'when resolving a command line with a positional argument '
      'then the option has that value',
      () {
        final context = runner.resolveConfigurations(
          ['lib/main.dart'],
          const {},
          ContextProvider(),
        );

        expect(context?.config.value(path), 'lib/main.dart');
      },
    );
  });

  group('Given a runner with a build command', () {
    late Command<OptionDefinition, void> build;
    late CommandRunner<OptionDefinition, void> runner;

    setUp(() {
      build = CommandImpl.leafWithRunFunction(
        name: 'build',
        description: 'Build the app',
        run: (final context) {},
      );
      runner = CommandRunner(
        'tool',
        'Tools',
        subcommands: [build],
      );
    });

    test(
      'when reading subcommands '
      'then the command is followed by the built-in completion and help',
      () {
        expect(
          runner.subcommands.map((final command) => command.name),
          ['build', 'completion', 'help'],
        );
      },
    );

    test(
      'when reading subcommands '
      'then the injected help command is hidden',
      () {
        expect(runner.subcommands.last.usageDefinition.hidden, isTrue);
      },
    );

    test(
      'when reading subcommands '
      'then the injected help command is a help command',
      () {
        expect(runner.subcommands.last, isA<HelpCommand>());
      },
    );

    test('when another command is added then help stays last', () {
      final Command<OptionDefinition, void> testCommand =
          CommandImpl.leafWithRunFunction(
            name: 'test',
            description: 'Test the app',
            run: (final context) {},
          );
      runner.addSubcommand(testCommand);

      expect(
        runner.subcommands.map((final command) => command.name),
        ['build', 'test', 'completion', 'help'],
      );
    });
  });

  group('Given a branch command', () {
    late Command parent;
    late Command child;

    setUp(() {
      child = CommandImpl.leafWithRunFunction(
        name: 'check',
        description: 'Check the app',
        run: (final context) {},
      );
      parent = CommandImpl.leafWithRunFunction(
        name: 'build',
        description: 'Build the app',
        run: (final context) {},
      );
      // ignore: deprecated_member_use_from_same_package
      parent.addSubcommand(child);
    });

    test(
      'when reading the branch subcommands '
      'then the child is followed by its own help command',
      () {
        expect(
          parent.subcommands.map((final command) => command.name),
          ['check', 'help'],
        );
      },
    );

    test(
      'when the branch is added to a runner '
      'then the runner help command is separate',
      () {
        final runner = CommandRunner(
          'tool',
          'Tools',
          subcommands: [parent],
        );

        expect(
          runner.subcommands.map((final command) => command.name),
          ['build', 'completion', 'help'],
        );
      },
    );
  });

  group('Given a command that is a subcommand of a runner', () {
    late Command<OptionDefinition, void> build;
    late CommandRunner<OptionDefinition, void> runner;

    Command<OptionDefinition, void> leaf(final String name) =>
        CommandImpl.leafWithRunFunction(
          name: name,
          description: 'The $name command',
          run: (final context) {},
        );

    setUp(() {
      build = leaf('build');
      runner = CommandRunner('tool', 'Tools', subcommands: [build]);
    });

    test(
      'when it is passed to another runner then a state error is thrown',
      () {
        expect(
          () => CommandRunner<OptionDefinition, void>(
            'other',
            'Other tools',
            subcommands: [build],
          ),
          throwsStateError,
        );
      },
    );

    group('when it is added to another command', () {
      late Command<OptionDefinition, void> other;
      late Object? error;

      setUp(() {
        other = leaf('other');
        error = null;
        try {
          other.addSubcommand(build);
        } catch (e) {
          error = e;
        }
      });

      test('then a state error is thrown', () {
        expect(error, isStateError);
      });

      test('then the other command gains no subcommand', () {
        expect(other.subcommands, isEmpty);
      });

      test('then it remains a subcommand of the runner', () {
        expect(build.parent, same(runner));
      });
    });

    test('when its parent is set again then a state error is thrown', () {
      expect(() => build.parent = leaf('other'), throwsStateError);
    });
  });

  group('Given a command that already has a help command', () {
    late Command help;

    setUp(() {
      help = CommandImpl.leafWithRunFunction(
        name: 'help',
        description: 'Custom help',
        run: (final context) {},
      );
    });

    test('when reading subcommands then the custom help command is kept', () {
      final runner = CommandRunner(
        'tool',
        'Tools',
        subcommands: [help],
        completion: CompletionSettings.disabled,
      );

      expect(runner.subcommands, hasLength(1));
      expect(identical(runner.subcommands.single, help), isTrue);
    });
  });

  group('Given a leaf command created from parameters', () {
    late Command<OptionDefinition, void> command;

    setUp(() {
      command = CommandImpl.leafWithRunFunction(
        name: 'get',
        description: 'Download packages.\nMore detail here.',
        invocation: 'get <package>',
        summary: 'Download packages',
        ignoreUnexpectedPositionalArgs: true,
        run: (final _) {},
      );
    });

    test('when reading the usage definition then the summary is kept', () {
      expect(command.usageDefinition.summary, 'Download packages');
    });

    test('when reading the usage definition then the invocation is kept', () {
      expect(command.usageDefinition.invocation, 'get <package>');
    });

    test(
      'when reading the command '
      'then unexpected positional arguments are ignored',
      () {
        expect(command.ignoreUnexpectedPositionalArgs, isTrue);
      },
    );
  });

  group('Given a leaf command created without those parameters', () {
    late Command<OptionDefinition, void> command;

    setUp(() {
      command = CommandImpl.leafWithRunFunction(
        name: 'get',
        description: 'Download packages',
        run: (final _) {},
      );
    });

    test(
      'when reading the usage definition '
      'then the summary is left to the usage generator',
      () {
        expect(command.usageDefinition.summary, isNull);
      },
    );

    test(
      'when reading the usage definition '
      'then the invocation is left to the usage generator',
      () {
        expect(command.usageDefinition.invocation, isNull);
      },
    );

    test(
      'when reading the command '
      'then unexpected positional arguments are reported',
      () {
        expect(command.ignoreUnexpectedPositionalArgs, isFalse);
      },
    );
  });

  group('Given a branch command created from parameters', () {
    late Command<OptionDefinition, void> command;

    setUp(() {
      command = CommandImpl.branch(
        name: 'remote',
        description: 'Manage remotes.\nMore detail here.',
        invocation: 'remote <subcommand>',
        summary: 'Manage remotes',
        subcommands: [
          CommandImpl.leafWithRunFunction(
            name: 'add',
            description: 'Add a remote',
            run: (final _) {},
          ),
        ],
      );
    });

    test('when reading the usage definition then the summary is kept', () {
      expect(command.usageDefinition.summary, 'Manage remotes');
    });

    test('when reading the usage definition then the invocation is kept', () {
      expect(command.usageDefinition.invocation, 'remote <subcommand>');
    });
  });
}
