import 'package:args/args.dart' show ArgResults;
import 'package:collection/collection.dart';

import 'arg_parser_facade.dart'
    show ParsedArgs, legacyParsedArgsFromArgResults, newParsedArgs;
import 'configuration_broker.dart';
import 'exceptions.dart';
import 'option_resolution_impl.dart';
import 'options.dart';
import 'output_formatting.dart';
import 'source_type.dart';

/// A configuration object that holds the values for a set of configuration options.
///
/// The typical usage pattern is to use an enum with the options
/// and implement the configuration like so:
/// ```dart
/// import 'dart:io' show Platform;
/// import 'package:config/config.dart';
///
/// enum MyAppOption<V> implements OptionDefinition<V> {
///   username(StringOption(
///     argName: 'username',
///     envName: 'USERNAME',
///     mandatory: true,
///   ));
///
///   const MyAppOption(this.option);
///
///   @override
///   final ConfigOptionBase<V> option;
/// }
///
/// void main(final List<String> args) async {
///   final config = Configuration.resolve(
///     options: MyAppOption.values,
///     args: args,
///     env: Platform.environment,
///   );
///
///   final username = config.value(MyAppOption.username);
///   print('Provided username is $username');
/// }
/// ```
class Configuration<O extends OptionDefinition> {
  final List<O> _options;
  final Map<O, OptionResolutionImpl> _config;
  final List<String> _errors;

  /// The remaining positional arguments that were not parsed as options.
  /// If non-empty and [ignoreUnexpectedPositionalArgs] is false,
  /// such arguments will also be registered as errors.
  ///
  /// Empty when argument parsing fails before any arguments can be classified.
  late final List<String> remainingPosArgs;

  /// Creates a configuration with the provided option values.
  ///
  /// This does not throw upon value parsing or validation errors,
  /// instead the caller is responsible for checking if [errors] is non-empty.
  Configuration.fromValues({
    required final Map<O, Object?> values,
  }) : this.resolveNoExcept(
         options: values.keys,
         presetValues: values,
       );

  /// Creates a configuration by copying the contents from another.
  ///
  /// This is a 1:1 copy including the errors.
  Configuration.from({
    required final Configuration<O> configuration,
  }) : _options = List.from(configuration._options),
       _config = Map.from(configuration._config),
       _errors = List.from(configuration._errors),
       remainingPosArgs = List.from(configuration.remainingPosArgs);

  /// {@template Configuration.resolveNoExcept}
  /// Creates a configuration with option values resolved from the provided context.
  ///
  /// [argResults] is used if provided, however it is deprecated and will be
  /// removed in a future version, use [parsedArgs] or [args] instead.
  /// If both [args] and [parsedArgs] are provided, [args] has precedence.
  /// If neither [argResults], [parsedArgs], nor [args] are provided, the
  /// configuration will be resolved without command line arguments.
  ///
  /// If [presetValues] is provided, the values present will override the other sources,
  /// including if they are null.
  ///
  /// If [ignoreUnexpectedPositionalArgs] is true, unexpected positional
  /// arguments will be ignored, and available as [remainingPosArgs].
  /// If false they will be reported as errors.
  ///
  /// When [validateDefinitions] is false, option definitions are not checked
  /// and an invalid definition does not throw.
  /// {@endtemplate}
  ///
  /// This does not throw upon value parsing or validation errors,
  /// instead the caller is responsible for checking if [errors] is non-empty.
  Configuration.resolveNoExcept({
    required final Iterable<O> options,
    @Deprecated('Use parsedArgs or args instead') final ArgResults? argResults,
    ParsedArgs? parsedArgs,
    final Iterable<String>? args,
    final Map<String, String>? env,
    final ConfigurationBroker? configBroker,
    final Map<O, Object?>? presetValues,
    final bool ignoreUnexpectedPositionalArgs = false,
    final bool validateDefinitions = true,
  }) : _options = List<O>.from(options),
       _config = <O, OptionResolutionImpl>{},
       _errors = <String>[] {
    if (argResults != null) {
      parsedArgs = legacyParsedArgsFromArgResults(argResults);
    } else if (args != null) {
      parsedArgs = newParsedArgs(
        options,
        args,
        validateDefinitions: validateDefinitions,
      );
    }

    _resolveWithArgResults(
      parsedArgs: parsedArgs,
      env: env,
      configBroker: configBroker,
      presetValues: presetValues,
      ignoreUnexpectedPositionalArgs: ignoreUnexpectedPositionalArgs,
      validateDefinitions: validateDefinitions,
    );
  }

  /// {@macro Configuration.resolveNoExcept}
  ///
  /// Throws a [UsageException] with error and correct usage information
  /// if there were any errors during configuration resolution.
  /// A caller can use [resolveNoExcept] instead to handle the errors themselves.
  Configuration.resolve({
    required final Iterable<O> options,
    @Deprecated('Use parsedArgs or args instead') final ArgResults? argResults,
    ParsedArgs? parsedArgs,
    final Iterable<String>? args,
    final Map<String, String>? env,
    final ConfigurationBroker? configBroker,
    final Map<O, Object?>? presetValues,
    final bool ignoreUnexpectedPositionalArgs = false,
    final bool validateDefinitions = true,
  }) : _options = List<O>.from(options),
       _config = <O, OptionResolutionImpl>{},
       _errors = <String>[] {
    if (argResults != null) {
      parsedArgs = legacyParsedArgsFromArgResults(argResults);
    } else if (args != null) {
      parsedArgs = newParsedArgs(
        options,
        args,
        validateDefinitions: validateDefinitions,
      );
    }

    _resolveWithArgResults(
      parsedArgs: parsedArgs,
      env: env,
      configBroker: configBroker,
      presetValues: presetValues,
      ignoreUnexpectedPositionalArgs: ignoreUnexpectedPositionalArgs,
      validateDefinitions: validateDefinitions,
    );

    throwExceptionOnErrors();
  }

  /// Throws a [UsageException] with error and correct usage information
  /// if there were any errors during configuration resolution.
  /// Can be overridden to change the exception or its content.
  void throwExceptionOnErrors() {
    if (_errors.isNotEmpty) {
      final buffer = StringBuffer();
      final errors = formattedErrors;
      buffer.writeAll(errors, '\n');
      throw UsageException(buffer.toString(), usage);
    }
  }

  /// Returns the usage help text for the options of this configuration.
  String get usage => _options.usage;

  /// Gets the option definitions for this configuration.
  Iterable<O> get options => _config.keys;

  /// Gets the errors that occurred during configuration resolution.
  Iterable<String> get errors => _errors;

  /// Gets the errors that occurred during configuration resolution with regularized formatting.
  Iterable<String> get formattedErrors => _errors.map(formatConfigError);

  /// Returns the option definition for the given enum name,
  /// or any provided argument name, position,
  /// environment variable name, or configuration key.
  /// The first one that matches is returned, or null if none match.
  ///
  /// The recommended practice is to define options as enums and identify them by the enum name.
  O? findOption({
    final String? enumName,
    final String? argName,
    final int? argPos,
    final String? envName,
    final String? configKey,
  }) {
    return _options.firstWhereOrNull((final o) {
      return (enumName != null && o is Enum && (o as Enum).name == enumName) ||
          (argName != null && o.option.argName == argName) ||
          (argPos != null && o.option.argPos == argPos) ||
          (envName != null && o.option.envName == envName) ||
          (configKey != null && o.option.allConfigKeys.contains(configKey));
    });
  }

  /// Returns the value of a configuration option
  /// identified by name, position, or key.
  ///
  /// Returns `null` if the option is not found or is not set.
  V? findValueOf<V>({
    final String? enumName,
    final String? argName,
    final int? argPos,
    final String? envName,
    final String? configKey,
  }) {
    final option = findOption(
      enumName: enumName,
      argName: argName,
      argPos: argPos,
      envName: envName,
      configKey: configKey,
    );
    if (option == null) return null;
    return optionalValue<V>(option as OptionDefinition<V>);
  }

  /// Returns the options that have a value matching
  /// the source type test.
  Iterable<O> optionsWhereSource(
    final bool Function(ValueSourceType source) test,
  ) {
    return _config.entries
        .where((final e) => test(e.value.source))
        .map((final e) => e.key);
  }

  /// Returns the value of a configuration option
  /// that is guaranteed to be non-null.
  ///
  /// If called for an option that is neither mandatory nor has defaults,
  /// [StateError] is thrown. See also [optionalValue].
  ///
  /// Throws [InvalidParseStateError] if the option has no value due to previous errors.
  ///
  /// Throws [ArgumentError] if the option is unknown.
  V value<V>(final OptionDefinition<V> option) {
    if (!(option.option.mandatory ||
        option.option.fromDefault != null ||
        option.option.defaultsTo != null)) {
      throw StateError(
        "Can't invoke non-nullable value() for ${option.qualifiedString()} "
        'which is neither mandatory nor has a default value.',
      );
    }
    final val = optionalValue(option);
    if (val != null) return val;

    throw InvalidParseStateError(
      'No value available for ${option.qualifiedString()} due to previous errors',
    );
  }

  /// Returns the value of an optional configuration option.
  /// Returns `null` if the option is not set.
  ///
  /// Throws [ArgumentError] if the option is unknown.
  V? optionalValue<V>(final OptionDefinition<V> option) {
    final resolution = _getOptionResolution(option);

    return resolution.value as V?;
  }

  /// Returns the source type of the given option's value.
  ///
  /// Throws [ArgumentError] if the option is unknown.
  ValueSourceType valueSourceType(final O option) {
    final resolution = _getOptionResolution(option);

    return resolution.source;
  }

  /// Returns the error message for the given option's value, if any.
  ///
  /// If non-null, accessing the option's value will throw an [InvalidParseStateError].
  ///
  /// Throws [ArgumentError] if the option is unknown.
  String? error(final O option) {
    final resolution = _lookupOptionResolution(option);

    return resolution.error;
  }

  OptionResolutionImpl _lookupOptionResolution<V>(
    final OptionDefinition<V> option,
  ) {
    if (!_options.contains(option)) {
      throw ArgumentError(
        '${option.qualifiedString()} is not part of this configuration',
      );
    }

    final resolution = _config[option];

    if (resolution == null) {
      throw OptionDefinitionError(
        option,
        'Out-of-order dependency on not-yet-resolved ${option.qualifiedString()}',
      );
    }

    return resolution;
  }

  OptionResolutionImpl _getOptionResolution<V>(
    final OptionDefinition<V> option,
  ) {
    final resolution = _lookupOptionResolution(option);

    if (resolution.error != null) {
      throw InvalidParseStateError(
        'No value available for ${option.qualifiedString()} due to previous errors',
      );
    }

    return resolution;
  }

  void _resolveWithArgResults({
    final ParsedArgs? parsedArgs,
    final Map<String, String>? env,
    final ConfigurationBroker? configBroker,
    final Map<O, Object?>? presetValues,
    final bool ignoreUnexpectedPositionalArgs = false,
    final bool validateDefinitions = true,
  }) {
    if (validateDefinitions) {
      validateOptions(_options);
    }

    _errors.addAll(parsedArgs?.parseErrors ?? []);

    final posArgs = (parsedArgs?.rest ?? []).iterator;
    final orderedOpts = _options.toList();
    mergeSort(
      orderedOpts,
      compare: (final a, final b) =>
          (a.option.argPos ?? -1).compareTo(b.option.argPos ?? -1),
    );

    final optionGroups = <OptionGroup, Map<O, OptionResolutionImpl>>{};

    for (final opt in orderedOpts) {
      OptionResolutionImpl resolution;
      try {
        if (presetValues != null && presetValues.containsKey(opt)) {
          resolution = _resolvePresetValue(opt, presetValues[opt]);
        } else {
          resolution = opt.option.resolveValue(
            this,
            args: parsedArgs,
            posArgs: posArgs,
            env: env,
            configBroker: configBroker,
          );
        }

        final group = opt.option.group;
        if (group != null) {
          optionGroups.update(
            group,
            (final value) => {...value, opt: resolution},
            ifAbsent: () => {opt: resolution},
          );
        }

        final error = resolution.error;
        if (error != null) {
          _errors.add(error);
        }
      } on InvalidParseStateError catch (e) {
        // Represents an option resolution that depends on another option
        // whose resolution failed, so this resolution fails in turn.
        // Not adding to _errors to avoid double reporting.
        resolution = OptionResolutionImpl.error(e.message);
      }

      _config[opt] = resolution;
    }

    _validateGroups(optionGroups);

    remainingPosArgs = posArgs.restAsList();
    if (remainingPosArgs.isNotEmpty && !ignoreUnexpectedPositionalArgs) {
      _errors.add(
        "Unexpected positional argument(s): '${remainingPosArgs.join("', '")}'",
      );
    }
  }

  OptionResolutionImpl _resolvePresetValue(
    final O option,
    final Object? value,
  ) {
    final resolution = value == null
        ? const OptionResolutionImpl.noValue()
        : OptionResolutionImpl(value: value, source: ValueSourceType.preset);

    final error = option.option.validateOptionValue(value);
    if (error != null) return resolution.copyWithError(error);
    if (value == null) return resolution;

    final stored = option.option.valueToStore(value);
    if (stored == value) return resolution;
    return resolution.copyWithValue(stored);
  }

  void _validateGroups(
    final Map<OptionGroup, Map<O, OptionResolutionImpl>> optionGroups,
  ) {
    optionGroups.forEach((final group, final optionResolutions) {
      final error = group.validateValues(optionResolutions);
      if (error != null) {
        _errors.add(error);
      }
    });
  }
}

extension _RestAsList<T> on Iterator<T> {
  /// Returns the remaining elements of this iterator as a list.
  /// Consumes the iterator.
  List<T> restAsList() {
    final list = <T>[];
    while (moveNext()) {
      list.add(current);
    }
    return list;
  }
}
