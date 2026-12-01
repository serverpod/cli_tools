import 'package:config/config.dart';
import 'package:test/test.dart';

void main() async {
  group('Given an option abbreviation without a full name', () {
    const projectIdOpt = StringOption(
      argAbbrev: 'p',
    );

    test('when validating the definition then it throws', () async {
      expect(
        () => validateOptions([projectIdOpt]),
        throwsA(
          allOf(
            isA<OptionDefinitionError>(),
            (final e) => e.toString().contains(
              "An argument option can't have an abbreviation but not a full name",
            ),
          ),
        ),
      );
    });
  });

  group('Given invalid configuration mandatory with default value', () {
    const projectIdOpt = StringOption(
      mandatory: true,
      defaultsTo: 'default',
    );

    test('when validating the definition then it throws', () async {
      expect(
        () => validateOptions([projectIdOpt]),
        throwsA(
          allOf(
            isA<OptionDefinitionError>(),
            (final e) => e.toString().contains(
              "Mandatory options can't have default values",
            ),
          ),
        ),
      );
    });
  });

  group(
    'Given invalid configuration mandatory with default value from function',
    () {
      const projectIdOpt = StringOption(
        mandatory: true,
        fromDefault: _defaultValueFunction,
      );

      test('when validating the definition then it throws', () async {
        expect(
          () => validateOptions([projectIdOpt]),
          throwsA(
            allOf(
              isA<OptionDefinitionError>(),
              (final e) => e.toString().contains(
                "Mandatory options can't have default values",
              ),
            ),
          ),
        );
      });
    },
  );

  group('Given an option with an invalid argument alias', () {
    test("when the alias contains '=' then definition validation throws", () {
      const option = StringOption(
        argName: 'name',
        argAliases: ['bad=name'],
      );

      expect(
        () => validateOptions([option]),
        throwsA(
          isA<OptionDefinitionError>().having(
            (final e) => e.message,
            'message',
            "An argument option alias can't contain '='",
          ),
        ),
      );
    });

    test(
      "when the alias starts with '-' then definition validation throws",
      () {
        const option = StringOption(
          argName: 'name',
          argAliases: ['-bad'],
        );

        expect(
          () => validateOptions([option]),
          throwsA(
            isA<OptionDefinitionError>().having(
              (final e) => e.message,
              'message',
              "An argument option alias can't start with '-'",
            ),
          ),
        );
      },
    );
  });

  group('Given a configuration option defined for all sources', () {
    const projectIdOpt = StringOption(
      argName: 'project',
      envName: 'PROJECT_ID',
      configKey: 'config:/projectId',
      fromCustom: _customValueFunction,
      fromDefault: _defaultValueFunction,
      defaultsTo: 'constDefaultValue',
    );

    test('when getting the usage from a list with the option '
        'then the usage is returned', () async {
      final options = [projectIdOpt];
      expect(
        options.usage,
        stringContainsInOrder([
          '--project',
          '(defaults to "defaultValueFunction")',
        ]),
      );
    });

    test('when getting the usage from a resolved configuration '
        'then the usage is returned', () async {
      final config = Configuration.resolveNoExcept(
        options: [projectIdOpt],
      );
      expect(
        config.usage,
        stringContainsInOrder([
          '--project',
          '(defaults to "defaultValueFunction")',
        ]),
      );
    });

    test('then command line argument has first precedence', () async {
      final args = ['--project', '123'];
      final envVars = {'PROJECT_ID': '456'};
      final config = Configuration.resolveNoExcept(
        options: [projectIdOpt],
        args: args,
        env: envVars,
        configBroker: _TestConfigBroker({
          'config:/projectId': 'configSourceValue',
        }),
      );
      expect(config.value(projectIdOpt), equals('123'));
    });

    test('then env variable has second precedence', () async {
      final args = <String>[];
      final envVars = {'PROJECT_ID': '456'};
      final config = Configuration.resolveNoExcept(
        options: [projectIdOpt],
        args: args,
        env: envVars,
        configBroker: _TestConfigBroker({
          'config:/projectId': 'configSourceValue',
        }),
      );
      expect(config.value(projectIdOpt), equals('456'));
    });

    test('then configKey has third precedence', () async {
      final args = <String>[];
      final envVars = <String, String>{};
      final config = Configuration.resolveNoExcept(
        options: [projectIdOpt],
        args: args,
        env: envVars,
        configBroker: _TestConfigBroker({
          'config:/projectId': 'configSourceValue',
        }),
      );
      expect(config.value(projectIdOpt), equals('configSourceValue'));
    });

    test('then fromCustom function has fourth precedence', () async {
      final args = <String>[];
      final envVars = <String, String>{};
      final config = Configuration.resolveNoExcept(
        options: [projectIdOpt],
        args: args,
        env: envVars,
        configBroker: _TestConfigBroker({}),
      );
      expect(config.value(projectIdOpt), equals('customValueFunction'));
    });

    test(
      'when provided twice via args '
      'then it reports that the option cannot be specified more than once',
      () async {
        final args = ['--project', '123', '--project', '456'];
        expect(
          () => Configuration.resolve(
            options: [projectIdOpt],
            args: args,
          ),
          throwsA(
            isA<UsageException>().having(
              (final e) => e.message,
              'message',
              'Option --project cannot be specified more than once.',
            ),
          ),
        );
      },
    );
  });

  group('Given a single-value date option', () {
    const from = DateTimeOption(
      argName: 'from',
      dateOnly: true,
      mandatory: true,
    );

    test(
      'when --from value is repeated '
      'then it reports that the option cannot be specified more than once',
      () {
        expect(
          () => Configuration.resolve(
            options: [from],
            args: ['--from', '2026-01-01', '--from', '2026-02-01'],
          ),
          throwsA(
            isA<UsageException>().having(
              (final e) => e.message,
              'message',
              'Option --from cannot be specified more than once.',
            ),
          ),
        );
      },
    );

    test(
      'when --from=value is repeated '
      'then it reports that the option cannot be specified more than once',
      () {
        expect(
          () => Configuration.resolve(
            options: [from],
            args: ['--from=2026-01-01', '--from=2026-02-01'],
          ),
          throwsA(
            isA<UsageException>().having(
              (final e) => e.message,
              'message',
              'Option --from cannot be specified more than once.',
            ),
          ),
        );
      },
    );

    test(
      'when a separate value is followed by an attached value '
      'then it reports that the option cannot be specified more than once',
      () {
        expect(
          () => Configuration.resolve(
            options: [from],
            args: ['--from', '2026-01-01', '--from=2026-02-01'],
          ),
          throwsA(
            isA<UsageException>().having(
              (final e) => e.message,
              'message',
              'Option --from cannot be specified more than once.',
            ),
          ),
        );
      },
    );

    test('when --from value appears once then that date is used', () {
      final config = Configuration.resolve(
        options: [from],
        args: ['--from', '2026-01-01'],
      );

      expect(config.value(from), DateTime(2026, 1, 1));
    });

    test('when --from=value appears once then that date is used', () {
      final config = Configuration.resolve(
        options: [from],
        args: ['--from=2026-02-01'],
      );

      expect(config.value(from), DateTime(2026, 2, 1));
    });
  });

  group('Given a configuration option with a defaultsTo value', () {
    const projectIdOpt = StringOption(
      argName: 'project',
      envName: 'PROJECT_ID',
      configKey: 'config:/projectId',
      fromCustom: _customNullFunction,
      defaultsTo: 'constDefaultValue',
    );

    test('then command line argument has first precedence', () async {
      final args = ['--project', '123'];
      final envVars = {'PROJECT_ID': '456'};
      final config = Configuration.resolveNoExcept(
        options: [projectIdOpt],
        args: args,
        env: envVars,
        configBroker: _TestConfigBroker({
          'config:/projectId': 'configSourceValue',
        }),
      );
      expect(config.value(projectIdOpt), equals('123'));
    });

    test('then env variable has second precedence', () async {
      final args = <String>[];
      final envVars = {'PROJECT_ID': '456'};
      final config = Configuration.resolveNoExcept(
        options: [projectIdOpt],
        args: args,
        env: envVars,
        configBroker: _TestConfigBroker({
          'config:/projectId': 'configSourceValue',
        }),
      );
      expect(config.value(projectIdOpt), equals('456'));
    });

    test('then configKey has third precedence', () async {
      final args = <String>[];
      final envVars = <String, String>{};
      final config = Configuration.resolveNoExcept(
        options: [projectIdOpt],
        args: args,
        env: envVars,
        configBroker: _TestConfigBroker({
          'config:/projectId': 'configSourceValue',
        }),
      );
      expect(config.value(projectIdOpt), equals('configSourceValue'));
    });

    test('then defaultsTo value has last precedence', () async {
      final args = <String>[];
      final envVars = <String, String>{};
      final config = Configuration.resolveNoExcept(
        options: [projectIdOpt],
        args: args,
        env: envVars,
        configBroker: _TestConfigBroker({}),
      );
      expect(config.value(projectIdOpt), equals('constDefaultValue'));
    });
  });

  group('Given an option with defaultValueHelp', () {
    const projectIdOpt = StringOption(
      argName: 'project',
      defaultsTo: 'constDefaultValue',
      defaultValueHelp: '<project>',
    );

    test('then the usage text replaces the formatted default', () {
      expect(projectIdOpt.defaultValueString(), '<project>');
    });

    test('when getting the usage then the custom text is shown', () {
      expect(
        [projectIdOpt].usage,
        stringContainsInOrder([
          '--project',
          '(defaults to "<project>")',
        ]),
      );
    });

    test('when resolving with no arguments then the value is unchanged', () {
      final config = Configuration.resolve(
        options: [projectIdOpt],
        args: const [],
      );

      expect(config.value(projectIdOpt), 'constDefaultValue');
    });
  });

  group('Given defaultValueHelp and allowed values', () {
    const suit = StringOption(
      argName: 'suit',
      helpText: 'Like in cards',
      defaultsTo: 'clubs',
      defaultValueHelp: 'the black suit',
      allowedValues: ['spades', 'clubs', 'hearts', 'diamonds'],
    );

    test('when getting the usage then the formatted default stays marked', () {
      expect(
        [suit].usage,
        stringContainsInOrder([
          '--suit',
          'Like in cards',
          '[spades, clubs (default), hearts, diamonds]',
        ]),
      );
    });
  });

  group('Given defaultValueHelp without a default value', () {
    const option = StringOption(
      argName: 'name',
      defaultValueHelp: '<name>',
    );

    test('when validating the definition then it throws', () {
      expect(
        () => validateOptions([option]),
        throwsA(
          isA<OptionDefinitionError>().having(
            (final e) => e.message,
            'message',
            'defaultValueHelp requires defaultsTo or fromDefault',
          ),
        ),
      );
    });
  });

  group('Given a multi option with defaultValueHelp', () {
    const suits = MultiStringOption(
      argName: 'suit',
      defaultsTo: ['clubs', 'hearts'],
      defaultValueHelp: 'the red and black suits',
    );

    test('when getting the usage then the custom text is shown', () {
      expect(
        [suits].usage,
        stringContainsInOrder([
          '--suit',
          '(defaults to "the red and black suits")',
        ]),
      );
    });
  });

  group('Given a flag with defaultValueHelp', () {
    const color = FlagOption(
      argName: 'color',
      helpText: 'Colorize output',
      defaultsTo: true,
      defaultValueHelp: 'when stdout is a terminal',
    );

    test('when getting the usage then the custom text is shown', () {
      expect(
        [color].usage,
        stringContainsInOrder([
          '--[no-]color',
          'Colorize output',
          '(defaults to "when stdout is a terminal")',
        ]),
      );
    });
  });

  group('Given a flag without defaultValueHelp', () {
    const verbose = FlagOption(
      argName: 'verbose',
      helpText: 'Emit more logs',
      defaultsTo: true,
    );

    test('when getting the usage then the boolean default is shown', () {
      expect(
        [verbose].usage,
        stringContainsInOrder([
          '--[no-]verbose',
          'Emit more logs',
          '(defaults to "true")',
        ]),
      );
    });
  });

  group('Given a configuration option with multiple configKeys', () {
    const projectIdOpt = StringOption(
      configKeys: ['primary:/projectId', 'fallback:/projectId'],
    );

    test('then allConfigKeys lists the keys in order', () async {
      expect(
        projectIdOpt.allConfigKeys,
        equals(['primary:/projectId', 'fallback:/projectId']),
      );
    });

    test('then qualifiedString mentions all keys', () async {
      expect(
        projectIdOpt.qualifiedString(),
        equals(
          'configuration keys `primary:/projectId`, `fallback:/projectId`',
        ),
      );
    });

    test('when both keys have values then the first key is used', () async {
      final config = Configuration.resolveNoExcept(
        options: [projectIdOpt],
        configBroker: _TestConfigBroker({
          'primary:/projectId': 'primaryValue',
          'fallback:/projectId': 'fallbackValue',
        }),
      );
      expect(config.optionalValue(projectIdOpt), equals('primaryValue'));
    });

    test('when only the second key has a value '
        'then the second key is used', () async {
      final config = Configuration.resolveNoExcept(
        options: [projectIdOpt],
        configBroker: _TestConfigBroker({
          'fallback:/projectId': 'fallbackValue',
        }),
      );
      expect(config.optionalValue(projectIdOpt), equals('fallbackValue'));
    });

    test('when neither key has a value then the option has no value', () async {
      final config = Configuration.resolveNoExcept(
        options: [projectIdOpt],
        configBroker: _TestConfigBroker({}),
      );
      expect(config.optionalValue(projectIdOpt), isNull);
    });

    test('when finding the option via the first config key '
        'then it succeeds', () async {
      final config = Configuration.resolveNoExcept(
        options: [projectIdOpt],
        configBroker: _TestConfigBroker({
          'primary:/projectId': 'primaryValue',
        }),
      );
      expect(
        config.findValueOf(configKey: 'primary:/projectId'),
        equals('primaryValue'),
      );
    });

    test('when finding the option via the second config key '
        'then it succeeds', () async {
      final config = Configuration.resolveNoExcept(
        options: [projectIdOpt],
        configBroker: _TestConfigBroker({
          'fallback:/projectId': 'fallbackValue',
        }),
      );
      expect(
        config.findValueOf(configKey: 'fallback:/projectId'),
        equals('fallbackValue'),
      );
    });

    test('when finding the option on the option list via a configKeys entry '
        'then it succeeds', () {
      expect(
        [projectIdOpt].findOption(configKey: 'fallback:/projectId'),
        same(projectIdOpt),
      );
    });
  });

  group('Given a configuration option with both configKey and configKeys', () {
    const projectIdOpt = StringOption(
      configKey: 'primary:/projectId',
      configKeys: ['fallback:/projectId'],
    );

    test('then allConfigKeys starts with configKey', () async {
      expect(
        projectIdOpt.allConfigKeys,
        equals(['primary:/projectId', 'fallback:/projectId']),
      );
    });

    test('when configKey has a value '
        'then it takes precedence over configKeys', () async {
      final config = Configuration.resolveNoExcept(
        options: [projectIdOpt],
        configBroker: _TestConfigBroker({
          'primary:/projectId': 'primaryValue',
          'fallback:/projectId': 'fallbackValue',
        }),
      );
      expect(config.optionalValue(projectIdOpt), equals('primaryValue'));
    });

    test('when configKey is missing '
        'then configKeys are tried in order', () async {
      final config = Configuration.resolveNoExcept(
        options: [projectIdOpt],
        configBroker: _TestConfigBroker({
          'fallback:/projectId': 'fallbackValue',
        }),
      );
      expect(config.optionalValue(projectIdOpt), equals('fallbackValue'));
    });
  });

  group('Given an option list with several options', () {
    const firstOpt = StringOption(
      argName: 'first',
      argPos: 0,
      envName: 'FIRST',
      configKey: 'config:/first',
      configKeys: ['config:/first-fallback'],
    );
    const keysOnlyOpt = StringOption(
      configKeys: ['config:/keys-only', 'config:/keys-only-fallback'],
    );
    const lastOpt = StringOption(
      argName: 'last',
      argPos: 2,
      envName: 'LAST',
      configKey: 'config:/last',
    );
    final options = <OptionDefinition>[
      firstOpt,
      _TestOption.intOpt,
      keysOnlyOpt,
      lastOpt,
    ];
    final config = Configuration<OptionDefinition>.fromValues(
      values: {
        firstOpt: 'first',
        _TestOption.intOpt: 2,
        keysOnlyOpt: null,
        lastOpt: 'last',
      },
    );

    test('when finding by the first option argument name '
        'then that option is returned', () {
      expect(options.findOption(argName: 'first'), same(firstOpt));
      expect(config.findOption(argName: 'first'), same(firstOpt));
    });

    test('when finding by the last option argument name '
        'then that option is returned', () {
      expect(options.findOption(argName: 'last'), same(lastOpt));
      expect(config.findOption(argName: 'last'), same(lastOpt));
    });

    test('when finding by an unknown argument name '
        'then no option is returned', () {
      expect(options.findOption(argName: 'missing'), isNull);
      expect(config.findOption(argName: 'missing'), isNull);
    });

    test('when finding by the middle option enum name '
        'then that option is returned', () {
      expect(
        options.findOption(enumName: _TestOption.intOpt.name),
        same(_TestOption.intOpt),
      );
      expect(
        config.findOption(enumName: _TestOption.intOpt.name),
        same(_TestOption.intOpt),
      );
    });

    test('when finding by an unknown enum name '
        'then no option is returned', () {
      expect(options.findOption(enumName: 'missing'), isNull);
      expect(config.findOption(enumName: 'missing'), isNull);
    });

    test('when finding by the first option position '
        'then that option is returned', () {
      expect(options.findOption(argPos: 0), same(firstOpt));
      expect(config.findOption(argPos: 0), same(firstOpt));
    });

    test('when finding by the last option position '
        'then that option is returned', () {
      expect(options.findOption(argPos: 2), same(lastOpt));
      expect(config.findOption(argPos: 2), same(lastOpt));
    });

    test('when finding by an unknown position '
        'then no option is returned', () {
      expect(options.findOption(argPos: 3), isNull);
      expect(config.findOption(argPos: 3), isNull);
    });

    test('when finding by the first option environment name '
        'then that option is returned', () {
      expect(options.findOption(envName: 'FIRST'), same(firstOpt));
      expect(config.findOption(envName: 'FIRST'), same(firstOpt));
    });

    test('when finding by the last option environment name '
        'then that option is returned', () {
      expect(options.findOption(envName: 'LAST'), same(lastOpt));
      expect(config.findOption(envName: 'LAST'), same(lastOpt));
    });

    test('when finding by an unknown environment name '
        'then no option is returned', () {
      expect(options.findOption(envName: 'MISSING'), isNull);
      expect(config.findOption(envName: 'MISSING'), isNull);
    });

    test('when finding by the first option config key '
        'then that option is returned', () {
      expect(options.findOption(configKey: 'config:/first'), same(firstOpt));
      expect(config.findOption(configKey: 'config:/first'), same(firstOpt));
    });

    test('when finding by a later config key of the first option '
        'then that option is returned', () {
      expect(
        options.findOption(configKey: 'config:/first-fallback'),
        same(firstOpt),
      );
      expect(
        config.findOption(configKey: 'config:/first-fallback'),
        same(firstOpt),
      );
    });

    test('when finding by the middle option config key '
        'then that option is returned', () {
      expect(
        options.findOption(configKey: 'config:/int'),
        same(_TestOption.intOpt),
      );
      expect(
        config.findOption(configKey: 'config:/int'),
        same(_TestOption.intOpt),
      );
    });

    test('when finding by the first key of an option that has only configKeys '
        'then that option is returned', () {
      expect(
        options.findOption(configKey: 'config:/keys-only'),
        same(keysOnlyOpt),
      );
      expect(
        config.findOption(configKey: 'config:/keys-only'),
        same(keysOnlyOpt),
      );
    });

    test('when finding by a later key of an option that has only configKeys '
        'then that option is returned', () {
      expect(
        options.findOption(configKey: 'config:/keys-only-fallback'),
        same(keysOnlyOpt),
      );
      expect(
        config.findOption(configKey: 'config:/keys-only-fallback'),
        same(keysOnlyOpt),
      );
    });

    test('when finding by the last option config key '
        'then that option is returned', () {
      expect(options.findOption(configKey: 'config:/last'), same(lastOpt));
      expect(config.findOption(configKey: 'config:/last'), same(lastOpt));
    });

    test('when finding by an unknown config key '
        'then no option is returned', () {
      expect(options.findOption(configKey: 'config:/missing'), isNull);
      expect(config.findOption(configKey: 'config:/missing'), isNull);
    });

    test('when two options share a config key '
        'then the earlier option is returned', () {
      const earlier = StringOption(configKeys: ['config:/shared']);
      const later = StringOption(configKey: 'config:/shared');
      final shared = <OptionDefinition>[earlier, later];
      final sharedConfig = Configuration<OptionDefinition>.fromValues(
        values: {earlier: 'earlier', later: 'later'},
      );

      expect(shared.findOption(configKey: 'config:/shared'), same(earlier));
      expect(
        sharedConfig.findOption(configKey: 'config:/shared'),
        same(earlier),
      );
    });

    test('when the option list is empty then no option is returned', () {
      expect(<OptionDefinition>[].findOption(argName: 'first'), isNull);
    });
  });

  group('Given a configuration flag option', () {
    const verboseFlag = FlagOption(
      argName: 'verbose',
      envName: 'VERBOSE',
      defaultsTo: false,
    );

    test('then command line argument has first precedence', () async {
      final args = ['--verbose'];
      final envVars = {'VERBOSE': 'false'};
      final config = Configuration.resolveNoExcept(
        options: [verboseFlag],
        args: args,
        env: envVars,
      );
      expect(config.value(verboseFlag), isTrue);
    });

    test('then env variable has second precedence', () async {
      final args = <String>[];
      final envVars = {'VERBOSE': 'true'};
      final config = Configuration.resolveNoExcept(
        options: [verboseFlag],
        args: args,
        env: envVars,
      );
      expect(config.value(verboseFlag), isTrue);
    });
  });

  group('Given a configuration flag option', () {
    const verboseFlag = FlagOption(
      argName: 'verbose',
      envName: 'VERBOSE',
      defaultsTo: true,
    );

    test('then defaultsTo value has last precedence', () async {
      final args = <String>[];
      final envVars = <String, String>{};
      final config = Configuration.resolveNoExcept(
        options: [verboseFlag],
        args: args,
        env: envVars,
      );
      expect(config.errors, isEmpty);
      expect(config.value(verboseFlag), isTrue);
    });
  });

  group('Given an optional configuration option', () {
    const projectIdOpt = StringOption(
      argName: 'project',
      envName: 'PROJECT_ID',
    );

    test(
      'when provided as argument then value() still throws StateError',
      () async {
        final args = ['--project', '123'];
        final envVars = <String, String>{};
        final config = Configuration.resolveNoExcept(
          options: [projectIdOpt],
          args: args,
          env: envVars,
        );
        expect(() => config.value(projectIdOpt), throwsA(isA<StateError>()));
      },
    );

    test(
      'when provided as env variable then value() still throws StateError',
      () async {
        final args = <String>[];
        final envVars = {'PROJECT_ID': '456'};
        final config = Configuration.resolveNoExcept(
          options: [projectIdOpt],
          args: args,
          env: envVars,
        );
        expect(() => config.value(projectIdOpt), throwsA(isA<StateError>()));
      },
    );

    test('when not provided then calling value() throws StateError', () async {
      final args = <String>[];
      final envVars = <String, String>{};
      final config = Configuration.resolveNoExcept(
        options: [projectIdOpt],
        args: args,
        env: envVars,
      );
      expect(() => config.value(projectIdOpt), throwsA(isA<StateError>()));
    });

    test('when provided as argument then parsing succeeds', () async {
      final args = ['--project', '123'];
      final envVars = <String, String>{};
      final config = Configuration.resolveNoExcept(
        options: [projectIdOpt],
        args: args,
        env: envVars,
      );
      expect(config.optionalValue(projectIdOpt), equals('123'));
    });

    test('when provided as env variable then parsing succeeds', () async {
      final args = <String>[];
      final envVars = {'PROJECT_ID': '456'};
      final config = Configuration.resolveNoExcept(
        options: [projectIdOpt],
        args: args,
        env: envVars,
      );
      expect(config.optionalValue(projectIdOpt), equals('456'));
    });

    test(
      'when not provided then parsing succeeds and results in null',
      () async {
        final args = <String>[];
        final envVars = <String, String>{};
        final config = Configuration.resolveNoExcept(
          options: [projectIdOpt],
          args: args,
          env: envVars,
        );
        expect(config.optionalValue(projectIdOpt), isNull);
      },
    );
  });

  group('Given a mandatory configuration option', () {
    const projectIdOpt = StringOption(
      argName: 'project',
      envName: 'PROJECT_ID',
      mandatory: true,
    );

    test('when not provided and calling resolveNoExcept '
        'then it returns normally with a registered error message', () async {
      final args = <String>[];
      final envVars = <String, String>{};
      final config = Configuration.resolveNoExcept(
        options: [projectIdOpt],
        args: args,
        env: envVars,
      );
      expect(config.errors, hasLength(1));
      expect(config.errors.first, 'option "--project" is mandatory');
      expect(
        () => config.value(projectIdOpt),
        throwsA(
          isA<StateError>().having(
            (final e) => e.message,
            'message',
            contains(
              'No value available for option "--project" due to previous errors',
            ),
          ),
        ),
      );
    });

    test('when not provided and calling resolve '
        'then it throws a UsageException', () async {
      final args = <String>[];
      final envVars = <String, String>{};
      expect(
        () => Configuration.resolve(
          options: [projectIdOpt],
          args: args,
          env: envVars,
        ),
        throwsA(
          isA<UsageException>()
              .having(
                (final e) => e.message,
                'message',
                contains('Option "--project" is mandatory.'),
              )
              .having(
                (final e) => e.usage,
                'usage',
                stringContainsInOrder([
                  '--project',
                  '(mandatory)',
                ]),
              ),
        ),
      );
    });
  });

  group('Given a mandatory configuration option', () {
    const projectIdOpt = StringOption(
      argName: 'project',
      envName: 'PROJECT_ID',
      mandatory: true,
    );

    test('when provided as argument then parsing succeeds', () async {
      final args = ['--project', '123'];
      final envVars = <String, String>{};
      final config = Configuration.resolveNoExcept(
        options: [projectIdOpt],
        args: args,
        env: envVars,
      );
      expect(config.errors, isEmpty);
      expect(config.value(projectIdOpt), equals('123'));
    });

    test('when provided as env variable then parsing succeeds', () async {
      final args = <String>[];
      final envVars = {'PROJECT_ID': '456'};
      final config = Configuration.resolveNoExcept(
        options: [projectIdOpt],
        args: args,
        env: envVars,
      );
      expect(config.errors, isEmpty);
      expect(config.value(projectIdOpt), equals('456'));
    });

    test('when not provided then parsing has error', () async {
      final args = <String>[];
      final envVars = <String, String>{};
      final config = Configuration.resolveNoExcept(
        options: [projectIdOpt],
        args: args,
        env: envVars,
      );
      expect(config.errors, hasLength(1));
      expect(config.errors.first, 'option "--project" is mandatory');
      expect(
        () => config.value(projectIdOpt),
        throwsA(
          isA<StateError>().having(
            (final e) => e.message,
            'message',
            contains(
              'No value available for option "--project" due to previous errors',
            ),
          ),
        ),
      );
    });
  });

  group('Given a mandatory env-only configuration option', () {
    const projectIdOpt = StringOption(
      envName: 'PROJECT_ID',
      mandatory: true,
    );

    test('when provided as argument then parsing fails', () async {
      expect(
        () => Configuration.resolve(
          options: [projectIdOpt],
          args: ['--project', '123'],
        ),
        throwsA(
          isA<UsageException>().having(
            (final e) => e.message,
            'message',
            stringContainsInOrder([
              'Unknown option: --project',
              'Environment variable `PROJECT_ID` is mandatory.',
              "Unexpected positional argument(s): '123'",
            ]),
          ),
        ),
      );
    });

    test('when provided as env variable then parsing succeeds', () async {
      final args = <String>[];
      final envVars = {'PROJECT_ID': '456'};
      final config = Configuration.resolveNoExcept(
        options: [projectIdOpt],
        args: args,
        env: envVars,
      );
      expect(config.errors, isEmpty);
      expect(config.value(projectIdOpt), equals('456'));
    });

    test('when not provided then parsing has error', () async {
      final args = <String>[];
      final envVars = <String, String>{};
      final config = Configuration.resolveNoExcept(
        options: [projectIdOpt],
        args: args,
        env: envVars,
      );
      expect(config.errors, hasLength(1));
      expect(
        config.errors.first,
        'environment variable `PROJECT_ID` is mandatory',
      );
      expect(
        () => config.value(projectIdOpt),
        throwsA(
          isA<StateError>().having(
            (final e) => e.message,
            'message',
            contains(
              'No value available for environment variable `PROJECT_ID` due to previous errors',
            ),
          ),
        ),
      );
    });
  });

  group('Given a negatable flag whose name starts with no-', () {
    const noColor = FlagOption(argName: 'no-color');

    test('when validating the definition then it throws', () async {
      expect(
        () => validateOptions([noColor]),
        throwsA(
          allOf(
            isA<OptionDefinitionError>(),
            (final e) => e.toString().contains(
              "A flag whose name starts with 'no-' can't be negatable",
            ),
          ),
        ),
      );
    });
  });

  group('Given a non-negatable flag whose name starts with no-', () {
    const noColor = FlagOption(argName: 'no-color', negatable: false);

    test('when validating the definition then it is accepted', () {
      expect(validateOptions([noColor]), [noColor]);
    });
  });

  group('Given a non-negatable flag with an alias that starts with no-', () {
    const color = FlagOption(
      argName: 'color',
      negatable: false,
      argAliases: ['no-color'],
    );

    test('when validating the definition then it is accepted', () {
      expect(validateOptions([color]), [color]);
    });
  });

  group('Given a negatable flag whose alias is its negation', () {
    const color = FlagOption(
      argName: 'color',
      argAliases: ['no-color'],
    );

    test('when validating the definition then it throws', () async {
      expect(
        () => validateOptions([color]),
        throwsA(
          allOf(
            isA<OptionDefinitionError>(),
            (final e) => e.toString().contains(
              'Duplicate argument name: alias "no-color"',
            ),
          ),
        ),
      );
    });
  });

  group('Given invalid combinations of options', () {
    const argNameOpt = StringOption(
      argName: 'arg-name',
    );
    const envNameOpt = StringOption(
      envName: 'env-name',
    );
    const duplicateOpt = StringOption(
      argName: 'arg-name',
      envName: 'env-name',
      argPos: 0,
    );
    const argPosOpt = StringOption(
      argPos: 0,
    );
    const argPos2Opt = StringOption(
      argPos: 2,
    );

    test(
      'when duplicate arg names specified then OptionDefinitionError is thrown',
      () async {
        expect(
          () => validateOptions([argNameOpt, duplicateOpt]),
          throwsA(isA<OptionDefinitionError>()),
        );
      },
    );

    test(
      'when duplicate abbreviations specified then OptionDefinitionError is thrown',
      () async {
        const first = StringOption(argName: 'first', argAbbrev: 'x');
        const second = StringOption(argName: 'second', argAbbrev: 'x');

        expect(
          () => validateOptions([first, second]),
          throwsA(
            allOf(
              isA<OptionDefinitionError>(),
              (final e) => e.toString().contains(
                'Duplicate argument abbreviation: "x"',
              ),
            ),
          ),
        );
      },
    );

    test(
      'when duplicate env names specified then OptionDefinitionError is thrown',
      () async {
        expect(
          () => validateOptions([envNameOpt, duplicateOpt]),
          throwsA(isA<OptionDefinitionError>()),
        );
      },
    );

    test(
      'when duplicate arg positions specified then OptionDefinitionError is thrown',
      () async {
        expect(
          () => validateOptions([argPosOpt, duplicateOpt]),
          throwsA(isA<OptionDefinitionError>()),
        );
      },
    );

    test(
      'when non-consecutive arg positions specified then OptionDefinitionError is thrown',
      () async {
        expect(
          () => validateOptions([argPosOpt, argPos2Opt]),
          throwsA(isA<OptionDefinitionError>()),
        );
      },
    );

    test(
      'when first arg position does not start at 0 then OptionDefinitionError is thrown',
      () async {
        expect(
          () => validateOptions([argPos2Opt]),
          throwsA(isA<OptionDefinitionError>()),
        );
      },
    );
  });

  group('Given an optional positional argument option', () {
    const positionalOpt = StringOption(
      argPos: 0,
    );
    const projectIdOpt = StringOption(
      argName: 'project',
    );
    final options = [positionalOpt, projectIdOpt];

    test(
      'when provided as lone positional argument then parsing succeeds',
      () async {
        final args = ['pos-arg'];
        final envVars = <String, String>{};
        final config = Configuration.resolveNoExcept(
          options: options,
          args: args,
          env: envVars,
        );
        expect(config.errors, isEmpty);
        expect(config.optionalValue(positionalOpt), equals('pos-arg'));
      },
    );

    test('when provided before named argument then parsing succeeds', () async {
      final args = ['pos-arg', '--project', '123'];
      final envVars = <String, String>{};
      final config = Configuration.resolveNoExcept(
        options: options,
        args: args,
        env: envVars,
      );
      expect(config.errors, isEmpty);
      expect(config.optionalValue(positionalOpt), equals('pos-arg'));
    });

    test('when provided after named argument then parsing succeeds', () async {
      final args = ['--project', '123', 'pos-arg'];
      final envVars = <String, String>{};
      final config = Configuration.resolveNoExcept(
        options: options,
        args: args,
        env: envVars,
      );
      expect(config.errors, isEmpty);
      expect(config.optionalValue(positionalOpt), equals('pos-arg'));
    });

    test(
      'when not provided then parsing succeeds and value() throws StateError',
      () async {
        final args = <String>[];
        final envVars = <String, String>{};
        final config = Configuration.resolveNoExcept(
          options: options,
          args: args,
          env: envVars,
        );
        expect(config.errors, isEmpty);
        expect(() => config.value(positionalOpt), throwsA(isA<StateError>()));
      },
    );

    test(
      'when not provided then parsing succeeds and its value is null',
      () async {
        final args = <String>[];
        final envVars = <String, String>{};
        final config = Configuration.resolveNoExcept(
          options: options,
          args: args,
          env: envVars,
        );
        expect(config.errors, isEmpty);
        expect(config.optionalValue(positionalOpt), isNull);
      },
    );
  });

  group('Given a mandatory positional argument option', () {
    const positionalOpt = StringOption(
      argPos: 0,
      mandatory: true,
    );
    const projectIdOpt = StringOption(
      argName: 'project',
    );
    final options = [positionalOpt, projectIdOpt];

    test(
      'when provided as lone positional argument then parsing succeeds',
      () async {
        final args = ['pos-arg'];
        final envVars = <String, String>{};
        final config = Configuration.resolveNoExcept(
          options: options,
          args: args,
          env: envVars,
        );
        expect(config.errors, isEmpty);
        expect(config.value(positionalOpt), equals('pos-arg'));
      },
    );

    test('when provided before named argument then parsing succeeds', () async {
      final args = ['pos-arg', '--project', '123'];
      final envVars = <String, String>{};
      final config = Configuration.resolveNoExcept(
        options: options,
        args: args,
        env: envVars,
      );
      expect(config.errors, isEmpty);
      expect(config.value(positionalOpt), equals('pos-arg'));
    });

    test('when provided after named argument then parsing succeeds', () async {
      final args = ['--project', '123', 'pos-arg'];
      final envVars = <String, String>{};
      final config = Configuration.resolveNoExcept(
        options: options,
        args: args,
        env: envVars,
      );
      expect(config.errors, isEmpty);
      expect(config.value(positionalOpt), equals('pos-arg'));
    });

    test('when not provided then parsing has error', () async {
      final args = <String>[];
      final envVars = <String, String>{};
      final config = Configuration.resolveNoExcept(
        options: options,
        args: args,
        env: envVars,
      );
      expect(config.errors, hasLength(1));
      expect(config.errors.first, 'positional argument {0} is mandatory');
      expect(
        () => config.value(positionalOpt),
        throwsA(
          isA<StateError>().having(
            (final e) => e.message,
            'message',
            contains(
              'No value available for positional argument {0} due to previous errors',
            ),
          ),
        ),
      );
    });
  });

  group('Given two argument options that can be both positional and named', () {
    const firstOpt = StringOption(
      argName: 'first',
      argPos: 0,
    );
    const secondOpt = StringOption(
      argName: 'second',
      argPos: 1,
    );
    final options = [firstOpt, secondOpt];

    test(
      'when provided as lone positional argument then parsing succeeds',
      () async {
        final args = ['1st-arg'];
        final envVars = <String, String>{};
        final config = Configuration.resolveNoExcept(
          options: options,
          args: args,
          env: envVars,
        );
        expect(config.errors, isEmpty);
        expect(config.optionalValue(firstOpt), equals('1st-arg'));
        expect(config.optionalValue(secondOpt), isNull);
      },
    );

    test(
      'when provided as lone named argument then parsing succeeds',
      () async {
        final args = ['--first', '1st-arg'];
        final envVars = <String, String>{};
        final config = Configuration.resolveNoExcept(
          options: options,
          args: args,
          env: envVars,
        );
        expect(config.errors, isEmpty);
        expect(config.optionalValue(firstOpt), equals('1st-arg'));
        expect(config.optionalValue(secondOpt), isNull);
      },
    );

    test(
      'when second pos arg is provided as lone named argument then parsing succeeds',
      () async {
        final args = ['--second', '2st-arg'];
        final envVars = <String, String>{};
        final config = Configuration.resolveNoExcept(
          options: options,
          args: args,
          env: envVars,
        );
        expect(config.errors, isEmpty);
        expect(config.optionalValue(firstOpt), isNull);
        expect(config.optionalValue(secondOpt), equals('2st-arg'));
      },
    );

    test(
      'when provided as two positional args then parsing succeeds',
      () async {
        final args = ['1st-arg', '2nd-arg'];
        final envVars = <String, String>{};
        final config = Configuration.resolveNoExcept(
          options: options,
          args: args,
          env: envVars,
        );
        expect(config.errors, isEmpty);
        expect(config.optionalValue(firstOpt), equals('1st-arg'));
        expect(config.optionalValue(secondOpt), equals('2nd-arg'));
      },
    );

    test(
      'when provided as 1 positional & 1 named argument then parsing succeeds',
      () async {
        final args = ['1st-arg', '--second', '2nd-arg'];
        final envVars = <String, String>{};
        final config = Configuration.resolveNoExcept(
          options: options,
          args: args,
          env: envVars,
        );
        expect(config.errors, isEmpty);
        expect(config.optionalValue(firstOpt), equals('1st-arg'));
        expect(config.optionalValue(secondOpt), equals('2nd-arg'));
      },
    );

    test(
      'when provided as 1 named & 1 positional argument then parsing succeeds',
      () async {
        final args = ['--first', '1st-arg', '2nd-arg'];
        final envVars = <String, String>{};
        final config = Configuration.resolveNoExcept(
          options: options,
          args: args,
          env: envVars,
        );
        expect(config.errors, isEmpty);
        expect(config.optionalValue(firstOpt), equals('1st-arg'));
        expect(config.optionalValue(secondOpt), equals('2nd-arg'));
      },
    );

    test(
      'when provided as 1 named & 1 positional argument in reverse order then parsing succeeds',
      () async {
        final args = ['2nd-arg', '--first', '1st-arg'];
        final envVars = <String, String>{};
        final config = Configuration.resolveNoExcept(
          options: options,
          args: args,
          env: envVars,
        );
        expect(config.errors, isEmpty);
        expect(config.optionalValue(firstOpt), equals('1st-arg'));
        expect(config.optionalValue(secondOpt), equals('2nd-arg'));
      },
    );

    test('when provided as 2 named arguments then parsing succeeds', () async {
      final args = ['--first', '1st-arg', '--second', '2nd-arg'];
      final envVars = <String, String>{};
      final config = Configuration.resolveNoExcept(
        options: options,
        args: args,
        env: envVars,
      );
      expect(config.errors, isEmpty);
      expect(config.optionalValue(firstOpt), equals('1st-arg'));
      expect(config.optionalValue(secondOpt), equals('2nd-arg'));
    });

    test(
      'when provided as 2 named arguments in reverse order then parsing succeeds',
      () async {
        final args = ['--second', '2nd-arg', '--first', '1st-arg'];
        final envVars = <String, String>{};
        final config = Configuration.resolveNoExcept(
          options: options,
          args: args,
          env: envVars,
        );
        expect(config.errors, isEmpty);
        expect(config.optionalValue(firstOpt), equals('1st-arg'));
        expect(config.optionalValue(secondOpt), equals('2nd-arg'));
      },
    );

    test('when not provided then parsing succeeds and both are null', () async {
      final args = <String>[];
      final envVars = <String, String>{};
      final config = Configuration.resolveNoExcept(
        options: options,
        args: args,
        env: envVars,
      );
      expect(config.errors, isEmpty);
      expect(config.optionalValue(firstOpt), isNull);
      expect(config.optionalValue(secondOpt), isNull);
    });

    test(
      'when superfluous positional argument provided then parsing has error',
      () async {
        final args = ['1st-arg', '2nd-arg', '3rd-arg'];
        final envVars = <String, String>{};

        final config = Configuration.resolveNoExcept(
          options: options,
          args: args,
          env: envVars,
        );
        expect(config.errors, hasLength(1));
        expect(
          config.errors.first,
          "Unexpected positional argument(s): '3rd-arg'",
        );
        expect(config.optionalValue(firstOpt), equals('1st-arg'));
        expect(config.optionalValue(secondOpt), equals('2nd-arg'));
      },
    );

    test(
      'when superfluous positional argument provided after named args then parsing has error',
      () async {
        final args = ['--first', '1st-arg', '--second', '2nd-arg', '3rd-arg'];
        final envVars = <String, String>{};

        final config = Configuration.resolveNoExcept(
          options: options,
          args: args,
          env: envVars,
        );
        expect(config.errors, hasLength(1));
        expect(
          config.errors.first,
          "Unexpected positional argument(s): '3rd-arg'",
        );
        expect(config.optionalValue(firstOpt), equals('1st-arg'));
        expect(config.optionalValue(secondOpt), equals('2nd-arg'));
      },
    );
  });

  group('Given a configuration with one positional option', () {
    const positionalOpt = StringOption(
      argPos: 0,
    );
    const projectOpt = StringOption(
      argName: 'project',
    );
    final options = [positionalOpt, projectOpt];

    group('when every positional argument is consumed', () {
      late Configuration<StringOption> config;

      setUp(() {
        config = Configuration.resolveNoExcept(
          options: options,
          args: ['pos-arg', '--project', '123'],
        );
      });

      test('then remaining positional arguments are empty', () {
        expect(config.remainingPosArgs, isEmpty);
      });

      test('then the positional option has its argument', () {
        expect(config.optionalValue(positionalOpt), equals('pos-arg'));
      });
    });

    group('when no arguments are provided', () {
      late Configuration<StringOption> config;

      setUp(() {
        config = Configuration.resolveNoExcept(
          options: options,
          args: <String>[],
        );
      });

      test('then remaining positional arguments are empty', () {
        expect(config.remainingPosArgs, isEmpty);
      });
    });

    group('when an extra positional argument is provided', () {
      late Configuration<StringOption> config;

      setUp(() {
        config = Configuration.resolveNoExcept(
          options: options,
          args: ['pos-arg', 'extra'],
        );
      });

      test(
        'then remaining positional arguments contain the extra argument',
        () {
          expect(config.remainingPosArgs, equals(['extra']));
        },
      );

      test('then the extra argument is reported as unexpected', () {
        expect(
          config.errors,
          equals(["Unexpected positional argument(s): 'extra'"]),
        );
      });

      test('then the positional option still has its argument', () {
        expect(config.optionalValue(positionalOpt), equals('pos-arg'));
      });
    });

    group('when several extra positional arguments are provided', () {
      late Configuration<StringOption> config;

      setUp(() {
        config = Configuration.resolveNoExcept(
          options: options,
          args: ['pos-arg', 'extra-a', 'extra-b'],
        );
      });

      test('then remaining positional arguments keep their order', () {
        expect(config.remainingPosArgs, equals(['extra-a', 'extra-b']));
      });

      test('then every extra argument is reported as unexpected', () {
        expect(
          config.errors,
          equals(["Unexpected positional argument(s): 'extra-a', 'extra-b'"]),
        );
      });
    });

    group('when extra positional arguments are ignored', () {
      late Configuration<StringOption> config;

      setUp(() {
        config = Configuration.resolve(
          options: options,
          args: ['pos-arg', '--project', '123', 'extra-a', 'extra-b'],
          ignoreUnexpectedPositionalArgs: true,
        );
      });

      test('then remaining positional arguments keep their order', () {
        expect(config.remainingPosArgs, equals(['extra-a', 'extra-b']));
      });

      test('then there are no resolution errors', () {
        expect(config.errors, isEmpty);
      });

      test('then named and positional options keep their values', () {
        expect(config.optionalValue(positionalOpt), equals('pos-arg'));
        expect(config.optionalValue(projectOpt), equals('123'));
      });
    });

    group(
      'when the positional option is preset and a positional argument remains',
      () {
        late Configuration<StringOption> config;

        setUp(() {
          config = Configuration.resolveNoExcept(
            options: options,
            args: ['from-args', 'extra'],
            presetValues: {positionalOpt: 'preset'},
            ignoreUnexpectedPositionalArgs: true,
          );
        });

        test(
          'then remaining positional arguments include the unconsumed arguments',
          () {
            expect(config.remainingPosArgs, equals(['from-args', 'extra']));
          },
        );

        test('then the positional option keeps the preset value', () {
          expect(config.optionalValue(positionalOpt), equals('preset'));
        });
      },
    );
  });

  group('Given a configuration with only a named option', () {
    const projectOpt = StringOption(
      argName: 'project',
    );

    group('when positional arguments are provided', () {
      late Configuration<StringOption> config;

      setUp(() {
        config = Configuration.resolveNoExcept(
          options: [projectOpt],
          args: ['--project', '123', 'left', 'over'],
        );
      });

      test('then remaining positional arguments contain those arguments', () {
        expect(config.remainingPosArgs, equals(['left', 'over']));
      });

      test('then those arguments are reported as unexpected', () {
        expect(
          config.errors,
          equals(["Unexpected positional argument(s): 'left', 'over'"]),
        );
      });

      test('then the named option keeps its value', () {
        expect(config.optionalValue(projectOpt), equals('123'));
      });
    });
  });

  group('Given two positional options supplied by name', () {
    const firstOpt = StringOption(
      argName: 'first',
      argPos: 0,
    );
    const secondOpt = StringOption(
      argName: 'second',
      argPos: 1,
    );
    final options = [firstOpt, secondOpt];

    group('when one positional argument follows the named arguments', () {
      late Configuration<StringOption> config;

      setUp(() {
        config = Configuration.resolveNoExcept(
          options: options,
          args: ['--first', '1st-arg', '--second', '2nd-arg', 'extra'],
          ignoreUnexpectedPositionalArgs: true,
        );
      });

      test('then remaining positional arguments contain that argument', () {
        expect(config.remainingPosArgs, equals(['extra']));
      });

      test('then both options keep their named values', () {
        expect(config.optionalValue(firstOpt), equals('1st-arg'));
        expect(config.optionalValue(secondOpt), equals('2nd-arg'));
      });
    });

    group(
      'when the first option is named and further positional arguments follow',
      () {
        late Configuration<StringOption> config;

        setUp(() {
          config = Configuration.resolveNoExcept(
            options: options,
            args: ['--first', '1st-arg', '2nd-arg', 'extra'],
            ignoreUnexpectedPositionalArgs: true,
          );
        });

        test('then the next positional argument fills the second option', () {
          expect(config.optionalValue(secondOpt), equals('2nd-arg'));
        });

        test('then the last positional argument remains', () {
          expect(config.remainingPosArgs, equals(['extra']));
        });
      },
    );
  });

  group(
    'Given a configuration copied from one with remaining positional arguments',
    () {
      late Configuration<StringOption> config;

      setUp(() {
        const positionalOpt = StringOption(argPos: 0);
        config = Configuration.resolveNoExcept(
          options: [positionalOpt],
          args: ['pos-arg', 'extra-a', 'extra-b'],
          ignoreUnexpectedPositionalArgs: true,
        );
      });

      test('then the copy has the same remaining positional arguments', () {
        final copy = Configuration.from(configuration: config);

        expect(copy.remainingPosArgs, equals(['extra-a', 'extra-b']));
      });

      test('then changing the copy does not change the original', () {
        final copy = Configuration.from(configuration: config);

        copy.remainingPosArgs.add('mutated');

        expect(config.remainingPosArgs, equals(['extra-a', 'extra-b']));
        expect(
          copy.remainingPosArgs,
          equals(['extra-a', 'extra-b', 'mutated']),
        );
      });
    },
  );

  group('Given a configuration built from preset values', () {
    test('then remaining positional arguments are empty', () {
      const projectOpt = StringOption(argName: 'project');
      final config = Configuration.fromValues(
        values: {projectOpt: '123'},
      );

      expect(config.remainingPosArgs, isEmpty);
    });
  });

  group('Given argument parsing fails', () {
    const projectOpt = StringOption(argName: 'project');

    test(
      'then resolveNoExcept registers an error but does not throw a usage exception',
      () {
        final config = Configuration.resolveNoExcept(
          options: [projectOpt],
          args: ['--not-an-option'],
        );

        expect(config.errors, hasLength(1));
        expect(config.errors.first, 'Unknown option: --not-an-option');
      },
    );

    test('then resolve throws a usage exception', () {
      expect(
        () => Configuration.resolve(
          options: [projectOpt],
          args: ['--not-an-option'],
        ),
        throwsA(
          isA<UsageException>().having(
            (final e) => e.message,
            'message',
            'Unknown option: --not-an-option.',
          ),
        ),
      );
    });
  });

  group('Given two options that have aliases', () {
    const firstOpt = StringOption(
      argName: 'first',
      argAliases: ['alias-first-a', 'alias-first-b'],
    );
    const secondOpt = StringOption(
      argName: 'second',
      argAliases: ['alias-second-a', 'alias-second-b'],
    );
    final options = [firstOpt, secondOpt];

    test(
      'when the first option is provided using primary name then parsing succeeds',
      () async {
        final args = ['--first', '1st-arg'];
        final config = Configuration.resolveNoExcept(
          options: options,
          args: args,
        );
        expect(config.errors, isEmpty);
        expect(config.optionalValue(firstOpt), equals('1st-arg'));
        expect(config.optionalValue(secondOpt), isNull);
      },
    );

    test(
      'when the first option is provided using first alias then parsing succeeds',
      () async {
        final args = ['--alias-first-a', '1st-arg'];
        final config = Configuration.resolveNoExcept(
          options: options,
          args: args,
        );
        expect(config.errors, isEmpty);
        expect(config.optionalValue(firstOpt), equals('1st-arg'));
        expect(config.optionalValue(secondOpt), isNull);
      },
    );

    test(
      'when the first option is provided using second alias then parsing succeeds',
      () async {
        final args = ['--alias-first-b', '1st-arg'];
        final config = Configuration.resolveNoExcept(
          options: options,
          args: args,
        );
        expect(config.errors, isEmpty);
        expect(config.optionalValue(firstOpt), equals('1st-arg'));
        expect(config.optionalValue(secondOpt), isNull);
      },
    );

    test(
      'when the first option is provided twice using aliases '
      'then it reports that the option cannot be specified more than once',
      () async {
        final args = [
          '--alias-first-a',
          '1st-arg',
          '--alias-first-b',
          '2nd-arg',
        ];
        final config = Configuration.resolveNoExcept(
          options: options,
          args: args,
        );
        expect(config.errors, hasLength(1));
        expect(
          config.errors.first,
          'Option --first cannot be specified more than once',
        );
      },
    );

    test(
      'when both options are provided using their aliases then parsing succeeds',
      () async {
        final args = [
          '--alias-first-a',
          '1st-arg',
          '--alias-second-b',
          '2nd-arg',
        ];
        final config = Configuration.resolveNoExcept(
          options: options,
          args: args,
        );
        expect(config.errors, isEmpty);
        expect(config.optionalValue(firstOpt), equals('1st-arg'));
        expect(config.optionalValue(secondOpt), equals('2nd-arg'));
      },
    );
  });

  group('Given two options that are mutually exclusive, disallowing defaults,', () {
    const firstOpt = StringOption(
      argName: 'first',
      envName: 'FIRST',
      group: MutuallyExclusive('mutex-group'),
    );
    const secondOpt = StringOption(
      argName: 'second',
      envName: 'SECOND',
      group: MutuallyExclusive('mutex-group'),
    );
    final options = [firstOpt, secondOpt];

    test(
      'when the first of the mut-ex options is provided as argument then parsing succeeds',
      () async {
        final args = ['--first', '1st-arg'];
        final config = Configuration.resolveNoExcept(
          options: options,
          args: args,
        );
        expect(config.errors, isEmpty);
        expect(config.optionalValue(firstOpt), equals('1st-arg'));
        expect(config.optionalValue(secondOpt), isNull);
      },
    );

    test(
      'when the second of the mut-ex options is provided as argument then parsing succeeds',
      () async {
        final args = ['--second', '2nd-arg'];
        final config = Configuration.resolveNoExcept(
          options: options,
          args: args,
        );
        expect(config.errors, isEmpty);
        expect(config.optionalValue(firstOpt), isNull);
        expect(config.optionalValue(secondOpt), equals('2nd-arg'));
      },
    );

    test(
      'when the first of the mut-ex options is provided as env var then parsing succeeds',
      () async {
        final config = Configuration.resolveNoExcept(
          options: options,
          env: {'FIRST': '1st-arg'},
        );
        expect(config.errors, isEmpty);
        expect(config.optionalValue(firstOpt), equals('1st-arg'));
        expect(config.optionalValue(secondOpt), isNull);
      },
    );

    test(
      'when the second of the mut-ex options is provided as env var then parsing succeeds',
      () async {
        final config = Configuration.resolveNoExcept(
          options: options,
          env: {'SECOND': '2nd-arg'},
        );
        expect(config.errors, isEmpty);
        expect(config.optionalValue(firstOpt), isNull);
        expect(config.optionalValue(secondOpt), equals('2nd-arg'));
      },
    );

    test(
      'when both mut-ex options are provided as arguments then parsing has error',
      () async {
        final args = ['--first', '1st-arg', '--second', '2nd-arg'];
        final config = Configuration.resolveNoExcept(
          options: options,
          args: args,
        );
        expect(config.errors, hasLength(1));
        expect(
          config.errors.single,
          'These options are mutually exclusive: --first, --second',
        );
      },
    );

    test(
      'when both mut-ex options are provided as arg and env var then parsing has error',
      () async {
        final config = Configuration.resolveNoExcept(
          options: options,
          args: ['--first', '1st-arg'],
          env: {'SECOND': '2nd-arg'},
        );
        expect(config.errors, hasLength(1));
        expect(
          config.errors.single,
          'These options are mutually exclusive: --first, --second',
        );
      },
    );

    test(
      'when neither of the mut-ex options are provided then parsing succeeds',
      () async {
        final config = Configuration.resolveNoExcept(
          options: options,
        );
        expect(config.errors, isEmpty);
        expect(config.optionalValue(firstOpt), isNull);
        expect(config.optionalValue(secondOpt), isNull);
      },
    );
  });

  group('Given two options that are mutually exclusive, mandatory,', () {
    const group = MutuallyExclusive(
      'mutex-group',
      mode: MutuallyExclusiveMode.mandatory,
    );
    const firstOpt = StringOption(
      argName: 'first',
      envName: 'FIRST',
      group: group,
    );
    const secondOpt = StringOption(
      argName: 'second',
      envName: 'SECOND',
      group: group,
    );
    final options = [firstOpt, secondOpt];

    test(
      'when the first of the mut-ex options is provided as argument then parsing succeeds',
      () async {
        final args = ['--first', '1st-arg'];
        final config = Configuration.resolveNoExcept(
          options: options,
          args: args,
        );
        expect(config.errors, isEmpty);
        expect(config.optionalValue(firstOpt), equals('1st-arg'));
        expect(config.optionalValue(secondOpt), isNull);
      },
    );

    test(
      'when the second of the mut-ex options is provided as argument then parsing succeeds',
      () async {
        final args = ['--second', '2nd-arg'];
        final config = Configuration.resolveNoExcept(
          options: options,
          args: args,
        );
        expect(config.errors, isEmpty);
        expect(config.optionalValue(firstOpt), isNull);
        expect(config.optionalValue(secondOpt), equals('2nd-arg'));
      },
    );

    test(
      'when the first of the mut-ex options is provided as env var then parsing succeeds',
      () async {
        final config = Configuration.resolveNoExcept(
          options: options,
          env: {'FIRST': '1st-arg'},
        );
        expect(config.errors, isEmpty);
        expect(config.optionalValue(firstOpt), equals('1st-arg'));
        expect(config.optionalValue(secondOpt), isNull);
      },
    );

    test(
      'when the second of the mut-ex options is provided as env var then parsing succeeds',
      () async {
        final config = Configuration.resolveNoExcept(
          options: options,
          env: {'SECOND': '2nd-arg'},
        );
        expect(config.errors, isEmpty);
        expect(config.optionalValue(firstOpt), isNull);
        expect(config.optionalValue(secondOpt), equals('2nd-arg'));
      },
    );

    test(
      'when both mut-ex options are provided as arguments then parsing has error',
      () async {
        final args = ['--first', '1st-arg', '--second', '2nd-arg'];
        final config = Configuration.resolveNoExcept(
          options: options,
          args: args,
        );
        expect(config.errors, hasLength(1));
        expect(
          config.errors.single,
          'These options are mutually exclusive: --first, --second',
        );
      },
    );

    test(
      'when both mut-ex options are provided as arg and env var then parsing has error',
      () async {
        final config = Configuration.resolveNoExcept(
          options: options,
          args: ['--first', '1st-arg'],
          env: {'SECOND': '2nd-arg'},
        );
        expect(config.errors, hasLength(1));
        expect(
          config.errors.single,
          'These options are mutually exclusive: --first, --second',
        );
      },
    );

    test(
      'when neither of the mut-ex options are provided then parsing has error',
      () async {
        final config = Configuration.resolveNoExcept(
          options: options,
          args: [],
          env: {},
        );
        expect(config.errors, hasLength(1));
        expect(
          config.errors.single,
          'Option group mutex-group requires one of the options to be provided',
        );
      },
    );
  });

  group('Given two options that are mutually exclusive, mandatory, '
      'and one has a default value,', () {
    const group = MutuallyExclusive(
      'mutex-group',
      mode: MutuallyExclusiveMode.mandatory,
    );
    const firstOpt = StringOption(
      argName: 'first',
      defaultsTo: 'default-first',
      group: group,
    );
    const secondOpt = StringOption(
      argName: 'second',
      group: group,
    );
    final options = [firstOpt, secondOpt];

    test('then option group validation throws error', () async {
      expect(
        () => Configuration.resolveNoExcept(
          options: options,
          args: [],
        ),
        throwsA(
          isA<OptionDefinitionError>().having(
            (final e) => e.message,
            'message',
            'Option group `mutex-group` does not allow defaults',
          ),
        ),
      );
    });
  });

  group('Given two options that are mutually exclusive, allowing defaults, '
      'and first has a default value,', () {
    const group = MutuallyExclusive(
      'mutex-group',
      mode: MutuallyExclusiveMode.allowDefaults,
    );
    const firstOpt = StringOption(
      argName: 'first',
      defaultsTo: 'default-first',
      group: group,
    );
    const secondOpt = StringOption(
      argName: 'second',
      group: group,
    );
    final options = [firstOpt, secondOpt];

    test(
      'when the first of the mut-ex options is provided as argument then parsing succeeds',
      () async {
        final args = ['--first', '1st-arg'];
        final config = Configuration.resolveNoExcept(
          options: options,
          args: args,
        );
        expect(config.errors, isEmpty);
        expect(config.optionalValue(firstOpt), equals('1st-arg'));
        expect(config.optionalValue(secondOpt), isNull);
      },
    );

    test(
      'when the second of the mut-ex options is provided as argument then both have values',
      () async {
        final args = ['--second', '2nd-arg'];
        final config = Configuration.resolveNoExcept(
          options: options,
          args: args,
        );
        expect(config.errors, isEmpty);
        expect(config.optionalValue(firstOpt), equals('default-first'));
        expect(config.optionalValue(secondOpt), equals('2nd-arg'));
      },
    );

    test(
      'when both mut-ex options are provided as arguments then parsing has error',
      () async {
        final args = ['--first', '1st-arg', '--second', '2nd-arg'];
        final config = Configuration.resolveNoExcept(
          options: options,
          args: args,
        );
        expect(config.errors, hasLength(1));
        expect(
          config.errors.single,
          'These options are mutually exclusive: --first, --second',
        );
      },
    );

    test(
      'when neither of the mut-ex options are provided then parsing succeeds with default value',
      () async {
        final config = Configuration.resolveNoExcept(
          options: options,
          args: [],
        );
        expect(config.errors, isEmpty);
        expect(config.optionalValue(firstOpt), equals('default-first'));
        expect(config.optionalValue(secondOpt), isNull);
      },
    );
  });

  group('Given two options in groups of the same name but different types', () {
    const plainOpt = StringOption(
      argName: 'plain',
      group: OptionGroup('same-name'),
    );
    const mutexOpt = StringOption(
      argName: 'mutex',
      group: MutuallyExclusive('same-name'),
    );

    test('when the plain group is defined first '
        'then option group validation throws error', () async {
      expect(
        () => Configuration.resolveNoExcept(
          options: [plainOpt, mutexOpt],
          args: [],
        ),
        throwsA(
          isA<OptionDefinitionError>().having(
            (final e) => e.message,
            'message',
            'Option group `same-name` is defined as both '
                'OptionGroup and MutuallyExclusive',
          ),
        ),
      );
    });

    test('when the mutually exclusive group is defined first '
        'then option group validation throws error', () async {
      expect(
        () => Configuration.resolveNoExcept(
          options: [mutexOpt, plainOpt],
          args: [],
        ),
        throwsA(
          isA<OptionDefinitionError>().having(
            (final e) => e.message,
            'message',
            'Option group `same-name` is defined as both '
                'MutuallyExclusive and OptionGroup',
          ),
        ),
      );
    });
  });

  group('Given two options in mutually exclusive groups of the same name '
      'but different modes', () {
    const optionalOpt = StringOption(
      argName: 'optional',
      group: MutuallyExclusive('same-name'),
    );
    const mandatoryOpt = StringOption(
      argName: 'mandatory',
      group: MutuallyExclusive(
        'same-name',
        mode: MutuallyExclusiveMode.mandatory,
      ),
    );

    test('when the non-mandatory group is defined first '
        'then option group validation throws error', () async {
      expect(
        () => Configuration.resolveNoExcept(
          options: [optionalOpt, mandatoryOpt],
          args: [],
        ),
        throwsA(
          isA<OptionDefinitionError>().having(
            (final e) => e.message,
            'message',
            'Option group `same-name` is defined with both '
                'mode noDefaults and mode mandatory',
          ),
        ),
      );
    });

    test('when the mandatory group is defined first '
        'then option group validation throws error', () async {
      expect(
        () => Configuration.resolveNoExcept(
          options: [mandatoryOpt, optionalOpt],
          args: [],
        ),
        throwsA(
          isA<OptionDefinitionError>().having(
            (final e) => e.message,
            'message',
            'Option group `same-name` is defined with both '
                'mode mandatory and mode noDefaults',
          ),
        ),
      );
    });
  });

  group('Given four mutually exclusive options in two option groups', () {
    const firstOpt = StringOption(
      argName: 'first',
      group: MutuallyExclusive('mutex-group-a'),
    );
    const secondOpt = StringOption(
      argName: 'second',
      group: MutuallyExclusive('mutex-group-a'),
    );
    const thirdOpt = StringOption(
      argName: 'third',
      group: MutuallyExclusive('mutex-group-b'),
    );
    const fourthOpt = StringOption(
      argName: 'fourth',
      group: MutuallyExclusive('mutex-group-b'),
    );
    final options = [firstOpt, secondOpt, thirdOpt, fourthOpt];

    test(
      'when one option from each group is provided then parsing succeeds',
      () async {
        final args = ['--first', '1st-arg', '--third', '3rd-arg'];
        final config = Configuration.resolveNoExcept(
          options: options,
          args: args,
        );
        expect(config.errors, isEmpty);
        expect(config.optionalValue(firstOpt), equals('1st-arg'));
        expect(config.optionalValue(secondOpt), isNull);
        expect(config.optionalValue(thirdOpt), equals('3rd-arg'));
        expect(config.optionalValue(fourthOpt), isNull);
      },
    );

    test(
      'when two options from the same group are provided then parsing has error',
      () async {
        final args = ['--first', '1st-arg', '--second', '2nd-arg'];
        final config = Configuration.resolveNoExcept(
          options: options,
          args: args,
        );
        expect(config.errors, hasLength(1));
        expect(
          config.errors.single,
          'These options are mutually exclusive: --first, --second',
        );
      },
    );
  });

  group(
    'Given a configuration source option that depends on another option',
    () {
      const projectIdOpt = StringOption(
        configKey: 'config:/project/projectId',
      );
      const configFileOpt = StringOption(
        argName: 'file',
        envName: 'FILE',
        defaultsTo: 'config.yaml',
      );
      final configSource = _dependentConfigBroker(
        {'config:/project/projectId': '123'},
        configFileOpt,
      );

      test(
        'when dependee is specified after depender then parsing succeeds',
        () async {
          final options = [configFileOpt, projectIdOpt];

          final config = Configuration.resolveNoExcept(
            options: options,
            args: ['--file', 'config.yaml'],
            env: <String, String>{},
            configBroker: configSource,
          );
          expect(config.errors, isEmpty);
          expect(config.optionalValue(projectIdOpt), equals('123'));
        },
      );

      test(
        'when dependee is specified before depender '
        'then resolution throws an out-of-order dependency error',
        () async {
          final options = [projectIdOpt, configFileOpt];

          expect(
            () => Configuration.resolveNoExcept(
              options: options,
              args: ['--file', 'config.yaml'],
              env: <String, String>{},
              configBroker: configSource,
            ),
            throwsA(
              isA<OptionDefinitionError>().having(
                (final e) => e.message,
                'message',
                'Out-of-order dependency on not-yet-resolved option "--file"',
              ),
            ),
          );
        },
      );
    },
  );

  group('Given two typed argument options', () {
    const strOpt = StringOption(
      argName: 'string',
    );
    const intOpt = IntOption(
      argName: 'int',
    );

    test('when constructing Configuration '
        'with direct option values of correct type '
        'then it succeeds', () async {
      final config = Configuration.fromValues(
        values: <OptionDefinition, Object>{
          strOpt: '1',
          intOpt: 2,
        },
      );

      expect(config.errors, isEmpty);
      expect(config.optionalValue(strOpt), equals('1'));
      expect(config.optionalValue(intOpt), equals(2));
    });

    test('when constructing Configuration '
        'with direct option values of incorrect type '
        'then construction throws TypeError', () async {
      expect(
        () => Configuration.fromValues(
          values: <OptionDefinition, Object>{
            strOpt: 1,
            intOpt: '2',
          },
        ),
        throwsA(
          isA<TypeError>().having(
            (final e) => e.toString(),
            'toString()',
            contains(
              "type 'int' is not a subtype of type 'String?' of 'value'",
            ),
          ),
        ),
      );
    });

    test('when accessing an unknown option '
        'then an ArgumentError is thrown', () async {
      final config = Configuration.fromValues(
        values: <OptionDefinition, Object>{
          strOpt: '1',
          intOpt: 2,
        },
      );

      const unknownOption = IntOption(argName: 'otherInt');
      expect(
        () => config.optionalValue(unknownOption),
        throwsA(
          isA<ArgumentError>().having(
            (final e) => e.message,
            'message',
            'option "--otherInt" is not part of this configuration',
          ),
        ),
      );
    });
  });

  group('Given many named options that each derive their value '
      'from the option declared before', () {
    // More options than the SDK sorts with its stable insertion sort.
    final options = <StringOption>[
      const StringOption(argName: 'opt0', defaultsTo: 'value'),
    ];
    for (var i = 1; i < 100; i++) {
      final previous = options.last;
      options.add(
        StringOption(
          argName: 'opt$i',
          fromCustom: (final cfg) => cfg.optionalValue(previous),
        ),
      );
    }

    test('when resolving '
        'then every option gets the value of the first option', () async {
      final config = Configuration.resolveNoExcept(options: options);

      expect(options.map(config.optionalValue), everyElement('value'));
    });

    test('when a positional option is declared first '
        'then it reads the named options that are declared after it', () async {
      final positional = StringOption(
        argPos: 0,
        fromCustom: (final cfg) => cfg.optionalValue(options.last),
      );

      final config = Configuration.resolveNoExcept(
        options: [positional, ...options],
      );

      expect(config.optionalValue(positional), 'value');
    });
  });

  group('Given a mandatory string option and an optional int option', () {
    const serverOpt = StringOption(argName: 'server', mandatory: true);
    const portOpt = IntOption(argName: 'port');
    const options = <OptionDefinition>[serverOpt, portOpt];

    group('when both options are given valid values', () {
      final config = Configuration.resolveNoExcept(
        options: options,
        args: ['--server', 'eu', '--port', '80'],
      );

      test('then the error of the string option is null', () async {
        expect(config.error(serverOpt), isNull);
      });

      test('then the error of the int option is null', () async {
        expect(config.error(portOpt), isNull);
      });
    });

    group('when the optional option is left out', () {
      final config = Configuration.resolveNoExcept(
        options: options,
        args: ['--server', 'eu'],
      );

      test('then the error of the optional option is null', () async {
        expect(config.error(portOpt), isNull);
      });
    });

    group('when the mandatory option is left out', () {
      final config = Configuration.resolveNoExcept(
        options: options,
        args: ['--port', '80'],
      );

      test('then the error of the mandatory option '
          'says that it is mandatory', () async {
        expect(config.error(serverOpt), 'option "--server" is mandatory');
      });

      test('then the error of the mandatory option '
          'is among the errors of the configuration', () async {
        expect(config.errors, contains(config.error(serverOpt)));
      });

      test('then the error of the other option is null', () async {
        expect(config.error(portOpt), isNull);
      });

      test('then the value of the other option is available', () async {
        expect(config.optionalValue(portOpt), 80);
      });
    });

    group('when the int option is given a value that is not an integer', () {
      final config = Configuration.resolveNoExcept(
        options: options,
        args: ['--server', 'eu', '--port', 'x'],
      );

      test('then the error of the int option '
          'says that the value is invalid', () async {
        expect(
          config.error(portOpt),
          startsWith('Invalid value for option "--port" <integer>'),
        );
      });

      test('then the error of the int option '
          'is among the errors of the configuration', () async {
        expect(config.errors, contains(config.error(portOpt)));
      });

      test('then the error of the other option is null', () async {
        expect(config.error(serverOpt), isNull);
      });
    });

    test('when the error of an option outside the configuration is requested '
        'then an ArgumentError is thrown', () async {
      final config = Configuration.resolveNoExcept(
        options: options,
        args: ['--server', 'eu'],
      );

      const unknownOption = IntOption(argName: 'otherInt');
      expect(
        () => config.error(unknownOption),
        throwsA(
          isA<ArgumentError>().having(
            (final e) => e.message,
            'message',
            'option "--otherInt" is not part of this configuration',
          ),
        ),
      );
    });
  });

  group('Given an option that derives its value from another option', () {
    const sourceOpt = IntOption(argName: 'source');
    final derivedOpt = IntOption(
      argName: 'derived',
      fromCustom: (final cfg) => cfg.optionalValue(sourceOpt),
    );

    group('when the other option is given an invalid value', () {
      final config = Configuration.resolveNoExcept(
        options: <OptionDefinition>[sourceOpt, derivedOpt],
        args: ['--source', 'x'],
      );

      test('then the error of the deriving option '
          'says that the other option has no value', () async {
        expect(
          config.error(derivedOpt),
          'No value available for option "--source" due to previous errors',
        );
      });

      test('then the errors of the configuration '
          'has the error of the other option only', () async {
        expect(config.errors, [config.error(sourceOpt)]);
      });
    });
  });

  group('Given a Configuration with an options enum', () {
    final Configuration<_TestOption> config = Configuration.fromValues(
      values: <_TestOption, Object>{
        _TestOption.stringOpt: '1',
        _TestOption.intOpt: 2,
      },
    );

    test('when getting the string option value via the enum name '
        'then it succeeds', () async {
      final value = config.findValueOf(enumName: _TestOption.stringOpt.name);
      expect(value, equals('1'));
    });

    test('when getting the string option value via the arg name '
        'then it succeeds', () async {
      final value = config.findValueOf(argName: 'string');
      expect(value, equals('1'));
    });

    test('when getting the string option value via the arg pos  '
        'then it succeeds', () async {
      final value = config.findValueOf(argPos: 0);
      expect(value, equals('1'));
    });

    test('when getting the string option value via the env name '
        'then it succeeds', () async {
      final value = config.findValueOf(envName: 'STRING');
      expect(value, equals('1'));
    });

    test('when getting the string option value via the config key '
        'then it succeeds', () async {
      final value = config.findValueOf(configKey: 'config:/string');
      expect(value, equals('1'));
    });

    test('when getting the int option value via the enum name '
        'then it succeeds', () async {
      final value = config.findValueOf(enumName: _TestOption.intOpt.name);
      expect(value, equals(2));
    });

    test('when getting the int option value via the arg name '
        'then it succeeds', () async {
      final value = config.findValueOf(argName: 'int');
      expect(value, equals(2));
    });

    test('when getting the int option value via the arg pos '
        'then it succeeds', () async {
      final value = config.findValueOf(argPos: 1);
      expect(value, equals(2));
    });

    test('when getting the int option value via the env name '
        'then it succeeds', () async {
      final value = config.findValueOf(envName: 'INT');
      expect(value, equals(2));
    });

    test('when getting the int option value via the config key '
        'then it succeeds', () async {
      final value = config.findValueOf(configKey: 'config:/int');
      expect(value, equals(2));
    });

    test('when getting an unknown option value via the enum name '
        'then it returns null', () async {
      final value = config.findValueOf(enumName: 'unknown');
      expect(value, isNull);
    });

    test('when getting an unknown option value via the arg name '
        'then it returns null', () async {
      final value = config.findValueOf(argName: 'unknown');
      expect(value, isNull);
    });

    test('when getting an unknown option value via the arg pos '
        'then it returns null', () async {
      final value = config.findValueOf(argPos: 2);
      expect(value, isNull);
    });

    test('when getting an unknown option value via the env name '
        'then it returns null', () async {
      final value = config.findValueOf(envName: 'UNKNOWN');
      expect(value, isNull);
    });

    test('when getting an unknown option value via the config key '
        'then it returns null', () async {
      final value = config.findValueOf(configKey: 'config:/unknown');
      expect(value, isNull);
    });
  });
}

enum _TestOption<V> implements OptionDefinition<V> {
  stringOpt(
    StringOption(
      argName: 'string',
      argPos: 0,
      envName: 'STRING',
      configKey: 'config:/string',
    ),
  ),
  intOpt(
    IntOption(
      argName: 'int',
      argPos: 1,
      envName: 'INT',
      configKey: 'config:/int',
    ),
  );

  const _TestOption(this.option);

  @override
  final ConfigOptionBase<V> option;
}

class _TestConfigBroker implements ConfigurationBroker {
  final Map<String, String> entries;
  final StringOption? requiredOption;

  _TestConfigBroker(
    this.entries, {
    this.requiredOption,
  });

  @override
  String? valueOrNull(final String key, final Configuration cfg) {
    if (requiredOption != null) {
      if (cfg.optionalValue(requiredOption!) == null) {
        return null;
      }
    }
    return entries[key];
  }
}

/// Makes a [ConfigurationBroker] that returns the values from the given map.
/// The returned value is null if the required option does not have a value.
ConfigurationBroker _dependentConfigBroker(
  final Map<String, String> entries,
  final StringOption requiredOption,
) {
  return _TestConfigBroker(entries, requiredOption: requiredOption);
}

/// Default value function for testing.
/// Needs to be a top-level function (or static method) in order to use it with a const constructor.
String _defaultValueFunction() {
  return 'defaultValueFunction';
}

/// Custom value function for testing.
/// Needs to be a top-level function (or static method) in order to use it with a const constructor.
String? _customValueFunction(final Configuration cfg) {
  return 'customValueFunction';
}

/// Custom value function for testing.
/// Needs to be a top-level function (or static method) in order to use it with a const constructor.
String? _customNullFunction(final Configuration cfg) {
  return null;
}
