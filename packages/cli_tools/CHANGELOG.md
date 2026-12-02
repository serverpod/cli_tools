## 0.15.0-beta.5

 - **FEAT**(command): CommandLineRun tracks run and resolution status ([#175](https://github.com/serverpod/cli_tools/issues/175)). ([c071f9e7](https://github.com/serverpod/cli_tools/commit/c071f9e72d4bf1706df4153d80f43d6e65264141))
 - **DOCS**(config): Add agent skill for migrating from the args package ([#176](https://github.com/serverpod/cli_tools/issues/176)). ([a52ac1b7](https://github.com/serverpod/cli_tools/commit/a52ac1b7fb616c4f11289736875228caffad509f))

## 0.15.0-beta.4

 - **FIX**(command): Make action options exclusive relative to other subcommands ([#164](https://github.com/serverpod/cli_tools/issues/164)). ([83e74739](https://github.com/serverpod/cli_tools/commit/83e7473915364395445458f283a46e63fbdce341))
 - **DOCS**(cli_tools): Document how to use BetterCommandRunner ([#161](https://github.com/serverpod/cli_tools/issues/161)). ([9ddd1bf3](https://github.com/serverpod/cli_tools/commit/9ddd1bf3707acda76d7c223e9e0561a2630bcee2))

## 0.15.0-beta.3

 - Update a dependency to the latest release.

## 0.15.0-beta.2

> Note: This release has breaking changes.

 - **BREAKING** **REFACTOR**(cli_tools): Removed obsolete runWithConfig abstract method, and other fixes ([#154](https://github.com/serverpod/cli_tools/issues/154)). ([9cf11811](https://github.com/serverpod/cli_tools/commit/9cf11811d7a019e286a4e701d351b56077d13d69))
 - **FIX**(cli_tools): Stop sending 'invalid' analytics event
 - **FIX**(cli_tools): Removed obsolete completion system docs

## 0.15.0-beta.1

> Note: This release has breaking changes.

 - **BREAKING** **REFACTOR**(config,cli_tools): Improved initialization params and docs ([#151](https://github.com/serverpod/cli_tools/issues/151)). ([c96ae7ba](https://github.com/serverpod/cli_tools/commit/c96ae7ba910769f20896be879e9af4de32378a64))
 - **BREAKING** **REFACTOR**(command): Replaced usageLineLength with usageSettings ([#149](https://github.com/serverpod/cli_tools/issues/149)). ([086da6b5](https://github.com/serverpod/cli_tools/commit/086da6b5476b8016fb0667c928f99b18721c061f))
 - **BREAKING** **FEAT**(config,cli_tools): Consistent formatting of option and command names ([#152](https://github.com/serverpod/cli_tools/issues/152)). ([2771e338](https://github.com/serverpod/cli_tools/commit/2771e3384387a9ae335268c934814a2c0b03866a))

## 0.15.0-beta.0

> Note: This release has breaking changes.

 - **FEAT**(command): Accept arguments after -- via parser settings ([#141](https://github.com/serverpod/cli_tools/issues/141)). ([d31d015a](https://github.com/serverpod/cli_tools/commit/d31d015a8b4ade6b2f949506776066f72b998fb9))
 - **BREAKING** **FEAT**(cli_tools): Upgrade BetterCommandRunner to the new Command framework ([#142](https://github.com/serverpod/cli_tools/issues/142)). ([4ea8aa00](https://github.com/serverpod/cli_tools/commit/4ea8aa00d1a04f292aa6331e4d0179e94108b6c7))

## 0.14.0

> Note: This release has breaking changes.

 - **FEAT**(config): New command line arguments parser ([#130](https://github.com/serverpod/cli_tools/issues/130)). ([aa1d64e5](https://github.com/serverpod/cli_tools/commit/aa1d64e55922dc77e2adb5d87bc67ae759a26595))
 - **BREAKING** **CHORE**: Bumped min Dart SDK version to 3.9.0 ([#131](https://github.com/serverpod/cli_tools/issues/131)). ([712e19ac](https://github.com/serverpod/cli_tools/commit/712e19aca0856f83f1f04f91db9018e5eda6e04b))

## 0.13.2

- **FIX**(cli_tools): Prevent analytics send failures from crashing the host process. ([#125](https://github.com/serverpod/cli_tools/pull/125)). ([2dcce5b5](https://github.com/serverpod/cli_tools/commit/2dcce5b588caa3df8db8943a48de2036ddbc836e))

## 0.13.1

 - **FEAT**(cli_tools): Make progress display more configurable ([#113](https://github.com/serverpod/cli_tools/issues/113)). ([8df886e5](https://github.com/serverpod/cli_tools/commit/8df886e59db5f59bc0ab8780803e1a977adf4017))

## 0.13.0

 - **BREAKING** **FEAT**(cli_tools): Adds a `flush` method to the `Analytics` base class to ensure all analytics events are sent before the program exits ([#107](https://github.com/serverpod/cli_tools/issues/107)). ([87b037e2](https://github.com/serverpod/cli_tools/commit/87b037e2b8172252e399cb103d103054ede64267))
 - FIX(cli_tools): Make VoidLogger.progressStream throw same exception as StdOutLogger does on empty stream. ([861fe7f0](https://github.com/serverpod/cli_tools/commit/861fe7f025e973fb510d24f9750c8246eb25926e))
 - FIX(cli_tools): Fixed regression in progress spinner on unsuccessful runner. ([861fe7f0](https://github.com/serverpod/cli_tools/commit/861fe7f025e973fb510d24f9750c8246eb25926e))

## 0.12.0

 - Bumped minimum Dart SDK version to 3.6

 - **FEAT**(cli_tools): Added Logger.progressStream method  ([#108](https://github.com/serverpod/cli_tools/issues/108)). ([fac111a3](https://github.com/serverpod/cli_tools/commit/fac111a3f4583e2856fc399496a029d501b9821c))

## 0.11.0

 - **FEAT**: Make library name configurable in PostHog analytics. (#101).
 - **BREAKING** **FEAT**: Adds support for PostHog analytics. (#100).

## 0.10.0

 - **FEAT**(cli_tools): Add execute helper function to run shell commands (#90).

## 0.9.1

 - **FEAT**(cli_tools): Make the analytics behavior customizable (#87).

## 0.9.0

> Note: This release has breaking changes.

 - **REFACTOR**(cli_tools): Deprecated CommandDocumentationGenerator (#81).
 - **FEAT**(cli_tools): Enable override of analytics API URL (#85).
 - **BREAKING** **REFACTOR**(cli_tools): Renamed 'target' option to 'tool' (#83).

## 0.8.2

 - **FIX**: Enclose option help in quotes (#77).

## 0.8.0

 - **FEAT**: Command line completion support (#65).
 - **FIX**: Ensure tested up to Dart 3.9 (#62).

## 0.7.1

 - **CHORE**(cli_tools): Bumped `config` dependency.

## 0.7.0
- refactor!: Moved out the `config` library from the `cli_tools` package and into its own package, to be published as `config` on pub.dev.
- fix!: Removed unused static options list in BetterCommandRunner

## 0.6.1
- refactor: Configuration.resolve is a regular constructor instead of a factory constructor

## 0.6.0
- feat!: By default, `Configuration` `resolve` throws an informative `UsageException` on user input error.
- feat: Config library provides usage help text for set of options.

## 0.5.1
- feat: Support specifying a default unit other than seconds in DurationParser.
- docs: Moved config readme into main readme.

## 0.5.0

- feat: Introduced the `config` library for unified args and env parsing
- docs: Added README and code examples for the `config` library
- fix: BREAKING. `BetterCommand` constructor changed to use `MessageOutput` class for clearer specification of logging functions.
- feat: BREAKING. Simplified default usage of `BetterCommand/Runner`
- feat: Subcommands inherit output behavior from their command runner unless overridden
- refactor: The default terminal usage output behavior is now the same as the args package `Command` / `CommandRunner`
- feat: New `Logger.log` method with dynamically specified log level
- fix: Include user input prompt feature in library export
- fix: Downgrade `collection` dependency to 1.18 to be compatible with Dart 3.3
- fix: Replaced `yaml_codec` dependency with `yaml` in order to support Dart 3.3
- chore: Require Dart 3.3

## 0.4.0

- feat: BREAKING. BetterCommandRunner's constructor changed to use MessageOutput class for clearer specification of logging functions.

## 0.3.0

- feat: BREAKING. Logging behavior now allows configuring the log level for stderr. By default, all logs are now directed to stdout.
- feat: BREAKING. Preserves UsageException upon argument parse errors instead of replacing it with ExitException.
- feat: Changed dark red to bright red for console output.

## 0.2.0

- feat: BREAKING. ExitException to handle full range of valid exit codes.

## 0.1.4

- fix: Expose prompt features.

## 0.1.3

- feat: Add prompts module with confirm, select, multiselect and input components.

## 0.1.2

- fix: Don't return ReadException for failed json parsing.

## 0.1.1

- fix: Report analytics event before running command.
- feat: Add documentation generator helper.

## 0.1.0

- feat: Introduce BetterCommand class to simplify command creation.
- fix: BREAKING. Removes onError callbacks from PubApiClient and LocalStorageManager in favor of throwing exceptions.

## 0.0.2

- Downgrades some dependencies to avoid compatibility issues with Serverpod CLI.

## 0.0.1

- Initial version.
