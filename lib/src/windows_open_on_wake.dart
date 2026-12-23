import 'dart:io';

import 'backend.dart';
import 'status.dart';

/// Starts a program; replaced in tests.
typedef Run = Future<ProcessResult> Function(String program, List<String> args);

/// Windows: the user's own "Run" list in the registry, which needs no
/// administrator. A computer that slept still shows the app as it was.
final class WindowsOpenOnWake extends OpenOnWakeBackend {
  /// The arguments are for tests.
  WindowsOpenOnWake({Run? run, String? program})
      : _run = run ?? Process.run,
        _program = program ?? Platform.resolvedExecutable;

  /// Called by Flutter.
  static void registerWith() =>
      OpenOnWakeBackend.instance = WindowsOpenOnWake();

  static const String _windows =
      r'HKCU\Software\Microsoft\Windows\CurrentVersion';
  static const String _list = '$_windows\\Run';
  // Where Windows notes what was switched off in its settings.
  static const String _approved = '$_windows\\Explorer\\StartupApproved\\Run';

  final Run _run;
  final String _program;

  String get _name => _program
      .split(r'\')
      .last
      .replaceFirst(RegExp(r'\.exe$', caseSensitive: false), '');

  Future<ProcessResult> _reg(List<String> args) => _run('reg', args);

  @override
  Future<bool> enable(String title, String text, String channel) async {
    final List<String> args = <String>[
      'add', _list, '/v', _name, '/t', 'REG_SZ', '/d', '"$_program"', '/f', //
    ];
    final ProcessResult r = await _reg(args);
    if (r.exitCode != 0) {
      throw ProcessException('reg', args, '${r.stderr}'.trim(), r.exitCode);
    }
    return true;
  }

  @override
  Future<void> describe(String title, String text, String channel) async {}

  @override
  Future<void> disable() async {
    // Fails when it is not there, which is what is wanted.
    await _reg(<String>['delete', _list, '/v', _name, '/f']);
  }

  @override
  Future<OpenOnWakeStatus> status() async {
    final bool on =
        (await _reg(<String>['query', _list, '/v', _name])).exitCode == 0;
    final ProcessResult a = await _reg(<String>[
      'query', _approved, '/v', _name, //
    ]);
    // REG_BINARY, twelve bytes: an odd first one means switched off.
    final String? first = a.exitCode == 0
        ? RegExp(
            r'REG_BINARY\s+([0-9A-Fa-f]{2})',
          ).firstMatch('${a.stdout}')?.group(1)
        : null;
    final bool off = first != null && int.parse(first, radix: 16).isOdd;
    return OpenOnWakeStatus(supported: true, enabled: on, allowed: !off);
  }

  @override
  Future<bool> requestPermission() async {
    if ((await status()).allowed) return false;
    final ProcessResult r = await _run('rundll32', <String>[
      'url.dll,FileProtocolHandler',
      'ms-settings:startupapps',
    ]);
    return r.exitCode == 0;
  }
}
