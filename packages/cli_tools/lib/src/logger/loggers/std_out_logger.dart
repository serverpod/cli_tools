import 'dart:io';
import 'dart:math' as math;

import '../helpers/ansi_style.dart';
import '../helpers/progress.dart';
import '../logger.dart';

/// Logger that logs using the [Stdout] library.
/// Errors and Warnings are printed on [stderr] and other messages are logged
/// on [stdout].
class StdOutLogger extends Logger {
  static const int _defaultColumnWrap = 80;

  static String _levelPrefix(final LogLevel level) {
    return switch (level) {
      LogLevel.debug => 'DEBUG: ',
      LogLevel.info => '',
      LogLevel.warning => 'WARNING: ',
      LogLevel.error => 'ERROR: ',
      LogLevel.nothing => '',
    };
  }

  static const String _ansiReset = '\x1B[0m';

  static String _styleByLevel(final String message, final LogLevel level) {
    final style = switch (level) {
      LogLevel.debug => AnsiStyle.darkGray,
      LogLevel.warning => AnsiStyle.yellow,
      LogLevel.error => AnsiStyle.red,
      LogLevel.info || LogLevel.nothing => null,
    };
    if (style == null || !ansiSupported) return message;

    // A reset in the message would end the level color for the rest of the
    // message, so the color is set again after each reset.
    return style.wrap(
      message.replaceAll(_ansiReset, '$_ansiReset${style.ansiCode}'),
    );
  }

  Progress? trackedAnimationInProgress;

  /// [logToStderrLevelThreshold] is the log level threshold at which messages
  /// are written to [stderr] instead of [stdout].
  /// If null (the default), messages are written to [stdout] for all log levels.
  final LogLevel? logToStderrLevelThreshold;

  final Map<String, String>? _replacements;

  /// Creates a new [StdOutLogger].
  ///
  /// [logToStderrLevelThreshold] is the log level threshold at which messages
  /// are written to [stderr] instead of [stdout].
  /// If null (the default), messages are written to [stdout] for all log levels.
  StdOutLogger(
    super.logLevel, {
    final Map<String, String>? replacements,
    this.logToStderrLevelThreshold,
  }) : _replacements = replacements;

  @override
  int? get wrapTextColumn => stdout.hasTerminal ? stdout.terminalColumns : null;

  @override
  void debug(
    final String message, {
    final bool newParagraph = false,
    final LogType type = TextLogType.normal,
  }) {
    log(message, LogLevel.debug, newParagraph: newParagraph, type: type);
  }

  @override
  void info(
    final String message, {
    final bool newParagraph = false,
    final LogType type = TextLogType.normal,
  }) {
    log(message, LogLevel.info, newParagraph: newParagraph, type: type);
  }

  @override
  void warning(
    final String message, {
    final bool newParagraph = false,
    final LogType type = TextLogType.normal,
  }) {
    log(message, LogLevel.warning, newParagraph: newParagraph, type: type);
  }

  @override
  void error(
    final String message, {
    final bool newParagraph = false,
    final StackTrace? stackTrace,
    final LogType type = TextLogType.normal,
  }) {
    final msg = stackTrace != null
        ? '$message\n${stackTrace.toString()}'
        : message;

    log(msg, LogLevel.error, newParagraph: newParagraph, type: type);
  }

  @override
  void log(
    final String message,
    final LogLevel level, {
    final bool newParagraph = false,
    final LogType type = TextLogType.normal,
  }) {
    _log(message, level, newParagraph, type);
  }

  @override
  Future<bool> progress(
    final String message,
    final Future<bool> Function() runner, {
    final String? successMessage,
    final bool newParagraph = false,
  }) async {
    return await progressStream(
      '$message...',
      Stream.fromFuture(runner()),
      toMessage: (final r) => r ? successMessage ?? message : message,
      isSuccess: (final result) => result,
      newParagraph: newParagraph,
    );
  }

  @override
  Future<T> progressStream<T>(
    final String initialMessage,
    final Stream<T> stream, {
    final String Function(T)? toMessage,
    final bool Function(T)? isSuccess,
    final bool newParagraph = false,
  }) async {
    if (logLevel.index > LogLevel.info.index) {
      return stream.last;
    }

    _stopAnimationInProgress();

    // First write an empty line if a new paragraph is requested.
    if (newParagraph) {
      write('', LogLevel.info, newParagraph: false, newLine: true);
    }

    final progress = Progress(
      initialMessage,
      stdout,
      options: const ProgressOptions(ellipsis: ''),
    );
    trackedAnimationInProgress = progress;
    try {
      bool hasEvent = false;
      T? finalEvent;
      await for (final event in stream) {
        hasEvent = true;
        finalEvent = event;
        final message = toMessage?.call(event) ?? event.toString();
        progress.update(message);
      }
      if (!hasEvent || finalEvent is! T) {
        throw StateError('No events in stream');
      }
      final success = isSuccess?.call(finalEvent) ?? true;
      success ? progress.complete() : progress.fail();
      return finalEvent;
    } catch (error) {
      progress.fail();
      rethrow;
    } finally {
      trackedAnimationInProgress = null;
    }
  }

  @override
  Future<void> flush() async {
    await stderr.flush();
    await stdout.flush();
  }

  bool shouldLog(final LogLevel logLevel) {
    return logLevel.index >= this.logLevel.index;
  }

  void _log(
    String message,
    final LogLevel logLevel,
    final bool newParagraph,
    final LogType type,
  ) {
    if (message == '') return;
    if (!shouldLog(logLevel)) return;

    if (type is BoxLogType) {
      // The level color is applied to the finished box, so that its escape
      // codes do not count toward the widths of the box lines.
      message = _styleByLevel(
        _formatAsBox(
          wrapColumn: wrapTextColumn ?? _defaultColumnWrap,
          message: message,
          title: type.title,
        ),
        logLevel,
      );
    } else {
      message = _styleByLevel(message, logLevel);
    }

    if (type is TextLogType) {
      // Without ANSI support the level is shown as a text prefix instead of
      // a color.
      final prefix = ansiSupported ? '' : _levelPrefix(logLevel);
      switch (type.style) {
        case TextLogStyle.command:
          message = '   ${AnsiStyle.cyan.wrap('\$')} $message';
          break;
        case TextLogStyle.bullet:
          message = ' • $message';
          break;
        case TextLogStyle.normal:
          message = '$prefix$message';
          break;
        case TextLogStyle.init:
          message = AnsiStyle.cyan.wrap(AnsiStyle.bold.wrap(message));
          break;
        case TextLogStyle.header:
          message = AnsiStyle.bold.wrap(message);
          break;
        case TextLogStyle.success:
          message =
              '✅ ${AnsiStyle.lightGreen.wrap(AnsiStyle.bold.wrap(message))}\n';
          break;
        case TextLogStyle.hint:
          message = AnsiStyle.darkGray.wrap(AnsiStyle.italic.wrap(message));
          break;
      }

      message = _wrapText(message, wrapTextColumn ?? _defaultColumnWrap);
    }

    write(
      message,
      logLevel,
      newParagraph: newParagraph,
      newLine: type is! RawLogType,
    );
  }

  @override
  void write(
    String message,
    final LogLevel logLevel, {
    final newParagraph = false,
    final newLine = true,
  }) {
    message = switch (_replacements) {
      null => message,
      final Map<String, String> replacements => replacements.entries.fold(
        message,
        (final String acc, final entry) =>
            acc.replaceAll(entry.key, entry.value),
      ),
    };

    _stopAnimationInProgress();
    final output = '${newParagraph ? '\n' : ''}$message${newLine ? '\n' : ''}';
    final threshold = logToStderrLevelThreshold;
    if (threshold != null && logLevel.index >= threshold.index) {
      stderr.write(output);
    } else {
      stdout.write(output);
    }
  }

  void _stopAnimationInProgress() {
    if (trackedAnimationInProgress != null) {
      trackedAnimationInProgress?.stopAnimation();
      // Since animation modifies the current line we add a new line so that
      // the next print doesn't end up on the same line.
      stdout.write('\n');
    }

    trackedAnimationInProgress = null;
  }
}

/// Wraps each line of [text] at spaces, so that no line is longer than
/// [columnWidth] as shown in a terminal. A word that is longer than
/// [columnWidth] gets a line of its own. Leading spaces are kept, and
/// trailing spaces are removed.
String _wrapText(final String text, final int columnWidth) {
  return text
      .split('\n')
      .map((final line) => _wrapLine(line, columnWidth))
      .join('\n');
}

String _wrapLine(final String line, final int columnWidth) {
  final words = _splitAtSpaces(_trimRightVisible(line));
  final lines = <String>[];
  var current = words.first;
  var currentLength = _visibleLength(current);
  for (final word in words.skip(1)) {
    final wordLength = _visibleLength(word);
    if (currentLength + 1 + wordLength > columnWidth &&
        _hasVisibleText(current)) {
      lines.add(current.trimRight());
      current = word;
      currentLength = wordLength;
    } else {
      current = '$current $word';
      currentLength += 1 + wordLength;
    }
  }
  lines.add(current);
  return lines.join('\n');
}

/// Matches ANSI escape sequences: CSI sequences, such as colors, and OSC
/// sequences, such as hyperlinks.
final _ansiEscapeSequence = RegExp(
  r'\x1B(?:\[[0-?]*[ -/]*[@-~]|\][^\x07\x1B]*(?:\x07|\x1B\\))',
);

/// Matches a space or an ANSI escape sequence. Since an escape sequence is
/// matched as a whole, a space inside one is not matched on its own.
final _spaceOrAnsiEscapeSequence = RegExp(
  '${_ansiEscapeSequence.pattern}| ',
);

/// Splits [line] at the spaces that are not inside ANSI escape sequences.
List<String> _splitAtSpaces(final String line) {
  final words = <String>[];
  var start = 0;
  for (final match in _spaceOrAnsiEscapeSequence.allMatches(line)) {
    if (match[0] == ' ') {
      words.add(line.substring(start, match.start));
      start = match.end;
    }
  }
  words.add(line.substring(start));
  return words;
}

/// Matches the end of a line that has only spaces and ANSI escape sequences.
final _trailingSpacesAndAnsiEscapeSequences = RegExp(
  '(?:${_ansiEscapeSequence.pattern}| )*\$',
);

/// Removes the trailing whitespace of [line], also when it is followed by
/// ANSI escape sequences, such as the reset at the end of a colored line.
/// The escape sequences are kept.
String _trimRightVisible(final String line) {
  final trimmed = line.trimRight();
  final trailing = _trailingSpacesAndAnsiEscapeSequences.firstMatch(trimmed)!;
  return trimmed.substring(0, trailing.start) +
      trailing[0]!.replaceAllMapped(
        _spaceOrAnsiEscapeSequence,
        (final match) => match[0] == ' ' ? '' : match[0]!,
      );
}

/// Returns true if [text] has a character other than whitespace outside
/// ANSI escape sequences.
bool _hasVisibleText(final String text) =>
    text.replaceAll(_ansiEscapeSequence, '').trim().isNotEmpty;

/// Returns the length of [text] as shown in a terminal, which is the length
/// without ANSI escape sequences.
int _visibleLength(final String text) =>
    text.replaceAll(_ansiEscapeSequence, '').length;

/// Wraps the message in a box.
///
///  Example output:
///
///   ┌─ [title] ─┐
///   │ [message] │
///   └───────────┘
///
/// When [title] is provided, the box will have a title above it.
String _formatAsBox({
  required final String message,
  final String? title,
  required final int wrapColumn,
}) {
  const int kPaddingLeftRight = 1;
  const int kEdges = 2;

  final maxTextWidthPerLine = wrapColumn - kEdges - kPaddingLeftRight * 2;
  final lines = _wrapText(message, maxTextWidthPerLine).split('\n');
  final lineWidth = lines.map(_visibleLength).toList();
  final maxColumnSize = lineWidth.reduce(
    (final int currLen, final int maxLen) => math.max(currLen, maxLen),
  );
  final textWidth = math.min(maxColumnSize, maxTextWidthPerLine);
  final textWithPaddingWidth = textWidth + kPaddingLeftRight * 2;

  final buffer = StringBuffer();

  // Write `┌─ [title] ─┐`.
  buffer.write('┌');
  buffer.write('─');
  if (title == null) {
    buffer.write('─' * (textWithPaddingWidth - 1));
  } else {
    buffer.write(' $title ');
    buffer.write('─' * (textWithPaddingWidth - _visibleLength(title) - 3));
  }
  buffer.write('┐');
  buffer.write('\n');

  // Write `│ [message] │`.
  for (int lineIdx = 0; lineIdx < lines.length; lineIdx++) {
    buffer.write('│');
    buffer.write(' ' * kPaddingLeftRight);
    buffer.write(lines[lineIdx]);
    final remainingSpacesToEnd = textWidth - lineWidth[lineIdx];
    buffer.write(' ' * (remainingSpacesToEnd + kPaddingLeftRight));
    buffer.write('│');
    buffer.write('\n');
  }

  // Write `└───────────┘`.
  buffer.write('└');
  buffer.write('─' * textWithPaddingWidth);
  buffer.write('┘');

  return buffer.toString();
}
