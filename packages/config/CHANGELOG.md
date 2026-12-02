## 1.0.0-beta.5

 - **FIX**(config): Leave an empty list default out of the usage text ([#178](https://github.com/serverpod/cli_tools/issues/178)). ([f2644b3a](https://github.com/serverpod/cli_tools/commit/f2644b3a621e5ff077942d44bb917a29d53e94f4))
 - **FIX**(config): Report a bad number value on one line that names the value ([#177](https://github.com/serverpod/cli_tools/issues/177)). ([23586e29](https://github.com/serverpod/cli_tools/commit/23586e29d31f04b0df95c585b3d3e700708a5418))
 - **FEAT**(command): CommandLineRun tracks run and resolution status ([#175](https://github.com/serverpod/cli_tools/issues/175)). ([c071f9e7](https://github.com/serverpod/cli_tools/commit/c071f9e72d4bf1706df4153d80f43d6e65264141))
 - **DOCS**(config): Add agent skill for migrating from the args package ([#176](https://github.com/serverpod/cli_tools/issues/176)). ([a52ac1b7](https://github.com/serverpod/cli_tools/commit/a52ac1b7fb616c4f11289736875228caffad509f))
 - **DOCS**(config): New README_command.md ([#173](https://github.com/serverpod/cli_tools/issues/173)). ([ed634a6b](https://github.com/serverpod/cli_tools/commit/ed634a6b77ff062312d66c94c9bc94784cd63c9c))

## 1.0.0-beta.4

 - **REFACTOR**(config): Removed direct dependency on args UsageException ([#171](https://github.com/serverpod/cli_tools/issues/171)). ([bc83cc61](https://github.com/serverpod/cli_tools/commit/bc83cc61c6083dec9388b4e6ef2756276c4b776d))
 - **PERF**(command): Skip definitions validation on completion requests ([#167](https://github.com/serverpod/cli_tools/issues/167)). ([9711d6a4](https://github.com/serverpod/cli_tools/commit/9711d6a4219f9d2d720eb847c3232a3556e6fbb6))
 - **FIX**(config): Handle option groups consistently ([#166](https://github.com/serverpod/cli_tools/issues/166)). ([07b03e53](https://github.com/serverpod/cli_tools/commit/07b03e538a38af2053f234675ad6accad707019b))
 - **FIX**(command): Always include global --help in subcommands' usage ([#165](https://github.com/serverpod/cli_tools/issues/165)). ([39d257b2](https://github.com/serverpod/cli_tools/commit/39d257b258cd0865c6bdff2e52bfcf2ca1632597))
 - **FIX**(command): Make action options exclusive relative to other subcommands ([#164](https://github.com/serverpod/cli_tools/issues/164)). ([83e74739](https://github.com/serverpod/cli_tools/commit/83e7473915364395445458f283a46e63fbdce341))
 - **FIX**(command): Runners without subcommands get proper invocation synopsis ([#163](https://github.com/serverpod/cli_tools/issues/163)). ([01c516d1](https://github.com/serverpod/cli_tools/commit/01c516d1d008cb33b8426ca36f7b0de048e345ef))
 - **FIX**(command): Report a usage error when a configBroker reads a failed option ([#162](https://github.com/serverpod/cli_tools/issues/162)). ([edc4e111](https://github.com/serverpod/cli_tools/commit/edc4e111aea392bb93f3eda25c5dd9aaa521935f))
 - **DOCS**(config): Add development agent skills and update the READMEs ([#168](https://github.com/serverpod/cli_tools/issues/168)). ([0fa1ac84](https://github.com/serverpod/cli_tools/commit/0fa1ac8494a4d8ce0f916caaebf6c9a1f0aa9ee9))

## 1.0.0-beta.3

 - **FIX**(config): Consistent FormatException handling for MultiOption ([#158](https://github.com/serverpod/cli_tools/issues/158)). ([cf0b1471](https://github.com/serverpod/cli_tools/commit/cf0b147114e5c69bffa43e519f7841ac7f093685))
 - **FEAT**(command): Support completion with external subcommands ([#159](https://github.com/serverpod/cli_tools/issues/159)). ([cd43405b](https://github.com/serverpod/cli_tools/commit/cd43405b336eb2678bbbfb2262a7df9d8b3e832f))

## 1.0.0-beta.2

 - **FIX**(command): Throw CommandUsageException instead of UsageException
 - **FIX**(command): Completion receives the original ContextProvider
 - **FIX**(command): Handle UsageException thrown from commands/middlewares
 
## 1.0.0-beta.1

> Note: This release has breaking changes.

 - **FEAT**(config): Added onFinally hook to middleware ([#150](https://github.com/serverpod/cli_tools/issues/150)). ([5628537e](https://github.com/serverpod/cli_tools/commit/5628537e530abeecfe13aaf327d3cd5b31766787))
 - **BREAKING** **REFACTOR**(config,cli_tools): Improved initialization params and docs ([#151](https://github.com/serverpod/cli_tools/issues/151)). ([c96ae7ba](https://github.com/serverpod/cli_tools/commit/c96ae7ba910769f20896be879e9af4de32378a64))
 - **BREAKING** **REFACTOR**(command): Replaced usageLineLength with usageSettings ([#149](https://github.com/serverpod/cli_tools/issues/149)). ([086da6b5](https://github.com/serverpod/cli_tools/commit/086da6b5476b8016fb0667c928f99b18721c061f))
 - **BREAKING** **FEAT**(config,cli_tools): Consistent formatting of option and command names ([#152](https://github.com/serverpod/cli_tools/issues/152)). ([2771e338](https://github.com/serverpod/cli_tools/commit/2771e3384387a9ae335268c934814a2c0b03866a))

## 1.0.0-beta.0

 - **FEAT**(command): Accept arguments after -- via parser settings ([#145](https://github.com/serverpod/cli_tools/issues/145)). ([df6feaef](https://github.com/serverpod/cli_tools/commit/df6feaefae37b0b142a9b6580b4828513184cd2a))
 - **FEAT**(command): Subcommands now shadow parents' options ([#138](https://github.com/serverpod/cli_tools/issues/138)). ([ac22c745](https://github.com/serverpod/cli_tools/commit/ac22c7452e4657c95a9130658868bc6ed61edc6e))
 - **FEAT**(command): New CommandRunner framework ([#134](https://github.com/serverpod/cli_tools/issues/134)). ([b628aa8f](https://github.com/serverpod/cli_tools/commit/b628aa8f1d1400f97b33016b7e3bf8054c1b683a))
 - **FEAT**(config): Improvements to options parsing and error handling ([#139](https://github.com/serverpod/cli_tools/issues/139)). ([4791ea17](https://github.com/serverpod/cli_tools/commit/4791ea171ac4a4cc7c943659673a234f7243b467))
 - **FEAT**(config): Prepare config for new CommandRunner framework ([#133](https://github.com/serverpod/cli_tools/issues/133)). ([dec5d7e0](https://github.com/serverpod/cli_tools/commit/dec5d7e01de441e71b772f136b05d8f8d293acbf))
 - **DOCS**(config): Introducing command framework ([#146](https://github.com/serverpod/cli_tools/issues/146)). ([589e868e](https://github.com/serverpod/cli_tools/commit/589e868ef9ac992216bec1d8d2a23b0f18c08bb8))

## 0.10.0

> Note: This release has breaking changes.

 - **FEAT**(config): New command line arguments parser ([#130](https://github.com/serverpod/cli_tools/issues/130)). ([aa1d64e5](https://github.com/serverpod/cli_tools/commit/aa1d64e55922dc77e2adb5d87bc67ae759a26595))
 - **FEAT**(config): A findOption method, and expose unparsed args ([#129](https://github.com/serverpod/cli_tools/issues/129)). ([18b18a1d](https://github.com/serverpod/cli_tools/commit/18b18a1d67661caeaba97c6f1034e91a3a4d847f))
 - **BREAKING** **CHORE**: Bumped min Dart SDK version to 3.9.0 ([#131](https://github.com/serverpod/cli_tools/issues/131)). ([712e19ac](https://github.com/serverpod/cli_tools/commit/712e19aca0856f83f1f04f91db9018e5eda6e04b))

## 0.9.1

 - **FEAT**(config): Support multiple configuration sources for an option (#127).

## 0.9.0

 - Bumped minimum Dart SDK version to 3.6

## 0.8.4

 - **FIX**(config): Created a public OptionResolution interface (#91).

## 0.8.3

 - **FIX**(config): Improved doc comments & value formatting of options (#82).
 - **FIX**(config): Validation Logic for Configuration File Extension (#76).

## 0.8.2

 - **FEAT**: Support for Option Group Name (#71).

## 0.8.0

 - **FEAT**: multiParser getter in MultiOption (#67).
 - **FIX**: Ensure tested up to Dart 3.9 (#62).

## 0.7.2

 - **DOCS**(config): Corrected GitHub links in README.

## 0.7.1
- docs: Corrected BetterCommand references and links in README

## 0.7.0
- feat: Moved out the `config` library from the `cli_tools` package and into its own package, to be published as `config` on pub.dev.
