import 'dart:io';

import 'package:config/config.dart';
import 'package:test/test.dart';

void main() {
  group('Given only hidden options', () {
    test('when generating usage then nothing is listed', () {
      expect(
        _generate(const [
          FlagOption(argName: 'trace', negatable: false, hide: true),
          StringOption(argName: 'token', hide: true),
        ]),
        isEmpty,
      );
    });
  });

  group('Given a mandatory named option', () {
    test('when generating usage then the option is marked mandatory', () {
      expect(
        _generate(const [
          StringOption(argName: 'name', mandatory: true),
        ]),
        _usage(const [
          '--name    ',
          '          (mandatory)',
        ]),
      );
    });
  });

  group('Given an abbreviation, a negatable flag, and a positional option', () {
    test(
      'when generating usage then each option is titled in its own form',
      () {
        expect(
          _generate(const [
            StringOption(argName: 'target', argAbbrev: 't'),
            FlagOption(argName: 'release', defaultsTo: false),
            StringOption(argPos: 0),
          ]),
          _usage(const [
            '-t, --target      ',
            '--[no-]release    ',
            '                  (defaults to "false")',
            '{0}               ',
          ]),
        );
      },
    );
  });

  group('Given an option set only by a single configuration key', () {
    test('when generating usage then the option is listed by its key', () {
      expect(
        _generate(const [
          StringOption(configKey: 'endpoint', helpText: 'Server endpoint'),
        ]),
        _usage(const [
          '{endpoint}    Server endpoint',
          '              key "endpoint"',
        ]),
      );
    });
  });

  group('Given an option with a single and several configuration keys', () {
    test(
      'when generating usage then all keys are listed, the single first',
      () {
        expect(
          _generate(const [
            StringOption(
              argName: 'endpoint',
              configKey: 'endpoint',
              configKeys: ['server.endpoint'],
            ),
          ]),
          _usage(const [
            '--endpoint    ',
            '              key "endpoint"',
            '              key "server.endpoint"',
          ]),
        );
      },
    );
  });

  group('Given options declared out of alphabetical order', () {
    test(
      'when generating usage then the options stay in declaration order',
      () {
        expect(
          _generate(const [
            FlagOption(argName: 'zebra', negatable: false),
            FlagOption(argName: 'alpha', negatable: false),
            FlagOption(argName: 'middle', negatable: false),
          ]),
          _usage(const [
            '--zebra     ',
            '--alpha     ',
            '--middle    ',
          ]),
        );
      },
    );
  });

  group('Given options assigned to option groups', () {
    const logging = OptionGroup('Logging');
    const output = OptionGroup('Output');
    const options = [
      FlagOption(argName: 'zebra', negatable: false),
      FlagOption(argName: 'verbose', negatable: false, group: logging),
      FlagOption(argName: 'alpha', negatable: false),
      FlagOption(argName: 'json', negatable: false, group: output),
      FlagOption(argName: 'quiet', negatable: false, group: logging),
      FlagOption(argName: 'text', negatable: false, group: output),
    ];

    test(
      'when generating usage then each group is a headline above its options',
      () {
        expect(
          _generate(options, addGroupSeparators: true),
          _usage(const [
            '--zebra      ',
            '--alpha      ',
            '',
            'Logging',
            '--verbose    ',
            '--quiet      ',
            '',
            'Output',
            '--json       ',
            '--text       ',
          ]),
        );
      },
    );
  });

  group('Given an enum option', () {
    test(
      'when generating usage then the enum values are listed without an allow-list',
      () {
        expect(
          _generate(const [
            EnumOption(
              enumParser: EnumParser(_Pace.values),
              argName: 'pace',
              helpText: 'How fast to go',
              defaultsTo: _Pace.slow,
            ),
          ]),
          _usage(const [
            '--pace    How fast to go',
            '          values: [fast, slow (default)]',
          ]),
        );
      },
    );
  });

  group('Given an enum option restricted to a subset', () {
    test('when generating usage then only the allowed values are listed', () {
      final usage = _generate(const [
        EnumOption(
          enumParser: EnumParser(_Pace.values),
          argName: 'pace',
          helpText: 'How fast to go',
          allowedValues: [_Pace.fast],
        ),
      ]);

      expect(usage, contains('values: [fast]'));
      expect(usage, isNot(contains('slow')));
    });
  });

  group('Given an option with allowed values and a default', () {
    test(
      'when generating usage then the default value is marked in the list',
      () {
        expect(
          _generate(const [
            StringOption(
              argName: 'suit',
              helpText: 'Like in cards',
              defaultsTo: 'clubs',
              allowedValues: ['spades', 'clubs', 'hearts', 'diamonds'],
            ),
          ]),
          _usage(const [
            '--suit    Like in cards',
            '          values: [spades, clubs (default), hearts, diamonds]',
          ]),
        );
      },
    );
  });

  group('Given a multi-option with allowed values and a default', () {
    late String usage;

    setUp(() {
      usage = _generate(const [
        MultiStringOption(
          argName: 'suits',
          helpText: 'Like in cards',
          defaultsTo: ['clubs', 'hearts'],
          allowedValues: ['spades', 'clubs', 'hearts', 'diamonds'],
        ),
      ]);
    });

    test('when generating usage then the allowed values are listed '
        'with each default value marked', () {
      expect(
        usage,
        contains(
          'values: [spades, clubs (default), hearts (default), diamonds]',
        ),
      );
    });

    test('when generating usage then the default is not listed on its own', () {
      expect(usage, isNot(contains('defaults to')));
    });
  });

  group('Given an option with allowed help and a default', () {
    test(
      'when generating usage then (default) is appended to its description',
      () {
        expect(
          _generate(const [
            StringOption(
              argName: 'suit',
              helpText: 'Like in cards',
              defaultsTo: 'clubs',
              allowedValues: ['spades', 'clubs', 'diamonds', 'hearts'],
              allowedHelp: {
                'spades': 'Swords of a soldier',
                'clubs': 'Weapons of war',
                'diamonds': 'Money for this art',
                'hearts': 'The shape of my heart',
              },
            ),
          ]),
          _usage(const [
            '--suit    Like in cards',
            '          [spades]    Swords of a soldier',
            '          [clubs]     Weapons of war (default)',
            '          [diamonds]  Money for this art',
            '          [hearts]    The shape of my heart',
          ]),
        );
      },
    );
  });

  group('Given a multi option with several defaults', () {
    test(
      'when generating usage then (default) is appended to each description',
      () {
        expect(
          _generate(const [
            MultiStringOption(
              argName: 'suit',
              helpText: 'Like in cards',
              defaultsTo: ['clubs', 'hearts'],
              allowedHelp: {
                'spades': 'Swords of a soldier',
                'clubs': 'Weapons of war',
                'diamonds': 'Money for this art',
                'hearts': 'The shape of my heart',
              },
            ),
          ]),
          _usage(const [
            '--suit    Like in cards',
            '          [spades]    Swords of a soldier',
            '          [clubs]     Weapons of war (default)',
            '          [diamonds]  Money for this art',
            '          [hearts]    The shape of my heart (default)',
          ]),
        );
      },
    );
  });

  group('Given a multi-option with an empty list as default', () {
    const option = MultiStringOption(
      argName: 'tag',
      helpText: 'A tag. May be repeated.',
      defaultsTo: [],
    );

    test('when generating usage then no default is shown', () {
      expect(
        _generate(const [option]),
        _usage(const [
          '--tag    A tag. May be repeated.',
        ]),
      );
    });

    test('when resolving without a value then the value is the empty list', () {
      final config = Configuration.resolve(options: const [option]);

      expect(config.value(option), isEmpty);
    });
  });

  group(
    'Given a multi-option with an empty list as default '
    'and custom default help text',
    () {
      test('when generating usage then the custom text is shown', () {
        expect(
          _generate(const [
            MultiStringOption(
              argName: 'tag',
              helpText: 'A tag. May be repeated.',
              defaultsTo: [],
              defaultValueHelp: 'no tags',
            ),
          ]),
          _usage(const [
            '--tag    A tag. May be repeated.',
            '         (defaults to "no tags")',
          ]),
        );
      });
    },
  );

  group('Given a multi-option with a non-empty list as default', () {
    test('when generating usage then the default is shown', () {
      expect(
        _generate(const [
          MultiStringOption(
            argName: 'tag',
            helpText: 'A tag. May be repeated.',
            defaultsTo: ['home', 'work'],
          ),
        ]),
        _usage(const [
          '--tag    A tag. May be repeated.',
          '         (defaults to "home,work")',
        ]),
      );
    });
  });

  group('Given a string option with the empty string as default', () {
    test('when generating usage then the default is shown', () {
      expect(
        _generate(const [
          StringOption(argName: 'prefix', defaultsTo: ''),
        ]),
        _usage(const [
          '--prefix    ',
          '            (defaults to "")',
        ]),
      );
    });
  });

  group('Given an option with custom default help text', () {
    test('when generating usage then the custom text is shown', () {
      expect(
        _generate(const [
          StringOption(
            argName: 'output-dir',
            argAbbrev: 'd',
            helpText: 'Override the directory to write the Dart source file to',
            defaultsTo: '/Users/myself/dev/cli_tools/packages/cli_tools',
            defaultValueHelp: '<package-root>/packages/cli_tools/',
          ),
        ]),
        _usage(const [
          '-d, --output-dir    '
              'Override the directory to write the Dart source file to',
          '                    (defaults to "<package-root>/packages/cli_tools/")',
        ]),
      );
    });
  });

  group('Given a directory option with custom default help text', () {
    test('when generating usage then the path description is shown', () {
      final usage = _generate([
        DirOption(
          argName: 'output-dir',
          defaultsTo: Directory('/tmp/generated'),
          defaultValueHelp: '<package-root>/lib/',
        ),
      ]);

      expect(usage, contains('(defaults to "<package-root>/lib/")'));
      expect(usage, isNot(contains('/tmp/generated')));
    });
  });

  group('Given a ranged option with custom default help text', () {
    test('when generating usage then the range uses the custom text', () {
      expect(
        _generate(const [
          IntOption(
            argName: 'count',
            helpText: 'How many',
            defaultsTo: 2,
            min: 1,
            max: 10,
            defaultValueHelp: 'a pair',
          ),
        ]),
        contains('values: [1 - 10] (defaults to "a pair")'),
      );
    });
  });

  group('Given allowed values and custom default help text', () {
    test(
      'when generating usage then the formatted default stays marked in the list',
      () {
        final usage = _generate(const [
          StringOption(
            argName: 'suit',
            helpText: 'Like in cards',
            defaultsTo: 'clubs',
            defaultValueHelp: 'the black suit',
            allowedValues: ['spades', 'clubs', 'hearts', 'diamonds'],
          ),
        ]);

        expect(
          usage,
          contains('values: [spades, clubs (default), hearts, diamonds]'),
        );
        expect(usage, isNot(contains('the black suit')));
      },
    );
  });

  group('Given an option with a range and a default', () {
    test('when generating usage then the range includes the default', () {
      expect(
        _generate(const [
          IntOption(
            argName: 'count',
            helpText: 'How many',
            defaultsTo: 2,
            min: 1,
            max: 10,
          ),
        ]),
        _usage(const [
          '--count    How many',
          '           integer',
          '           values: [1 - 10] (defaults to "2")',
        ]),
      );
    });
  });

  group('Given an option with allowed values, a range, and a default', () {
    test('when generating usage then only the allowed values are shown', () {
      expect(
        _generate(const [
          IntOption(
            argName: 'count',
            helpText: 'How many',
            defaultsTo: 2,
            min: 1,
            max: 10,
            allowedValues: [1, 2, 5],
          ),
        ]),
        _usage(const [
          '--count    How many',
          '           integer',
          '           values: [1, 2 (default), 5]',
        ]),
      );
    });
  });

  group('Given a usage line length', () {
    test(
      'when generating usage then option help is wrapped to that length',
      () {
        expect(
          _generate(
            const [
              FlagOption(
                argName: 'help',
                argAbbrev: 'h',
                negatable: false,
                helpText: 'Print this usage information.',
              ),
              FlagOption(
                argName: 'verbose',
                negatable: false,
                helpText:
                    'Print extra information while the command is running.',
              ),
            ],
            lineLength: 40,
          ),
          _usage(const [
            '-h, --help    Print this usage',
            '              information.',
            '--verbose     Print extra information',
            '              while the command is',
            '              running.',
          ]),
        );
      },
    );

    test(
      'when generating usage then a wrapped option lines up under its text',
      () {
        expect(
          _generate(
            const [
              FlagOption(
                argName: 'help',
                argAbbrev: 'h',
                negatable: false,
                helpText: 'Print this usage information.',
              ),
              FlagOption(
                argName: 'release',
                negatable: false,
                helpText:
                    'Compile with optimizations for a production release.',
              ),
            ],
            lineLength: 40,
          ),
          _usage(const [
            '-h, --help    Print this usage',
            '              information.',
            '--release     Compile with optimizations',
            '              for a production release.',
          ]),
        );
      },
    );
  });
}

enum _Pace { fast, slow }

String _generate(
  final Iterable<OptionDefinition> options, {
  final int? lineLength,
  final bool addGroupSeparators = false,
}) {
  return OptionsUsageGenerator(
    options,
    lineLength: lineLength,
    addGroupSeparators: addGroupSeparators,
  ).generate();
}

String _usage(final Iterable<String> lines) => '${lines.join('\n')}\n';
