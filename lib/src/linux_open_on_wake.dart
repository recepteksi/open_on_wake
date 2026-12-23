import 'dart:io';

import 'backend.dart';
import 'status.dart';

/// Linux: a file in the desktop's autostart folder (GNOME, KDE, Xfce,
/// Cinnamon…). A computer that slept still shows the app as it was.
final class LinuxOpenOnWake extends OpenOnWakeBackend {
  /// The arguments are for tests.
  LinuxOpenOnWake({Map<String, String>? environment, String? program})
      : _env = environment ?? Platform.environment,
        _program = program ?? Platform.resolvedExecutable;

  /// Called by Flutter.
  static void registerWith() => OpenOnWakeBackend.instance = LinuxOpenOnWake();

  final Map<String, String> _env;
  final String _program;

  String get _name => _program.split('/').last;

  // An AppImage runs from a folder that is gone afterwards.
  String get _command {
    final String image = _env['APPIMAGE'] ?? '';
    return image.isEmpty ? _program : image;
  }

  File? get _file {
    final String set = _env['XDG_CONFIG_HOME'] ?? '';
    final String home = _env['HOME'] ?? '';
    if (set.isEmpty && home.isEmpty) return null;
    final String config = set.isEmpty ? '$home/.config' : set;
    return File('$config/autostart/$_name.desktop');
  }

  @override
  Future<bool> enable(String title, String text, String channel) async {
    final File? f = _file;
    if (f == null) return false;
    // The quoting of the desktop entry specification: once for the quoted
    // argument, once more for the backslashes of a string value.
    final String exec = _command
        .replaceAllMapped(RegExp(r'["`$\\]'), (Match m) => '\\${m[0]}')
        .replaceAll(r'\', r'\\')
        .replaceAll('%', '%%');
    await f.parent.create(recursive: true);
    await f.writeAsString(
      '[Desktop Entry]\nType=Application\n'
      'Name=${_line(title.isEmpty ? _name : title)}\n'
      'Comment=${_line(text)}\nExec="$exec"\nTerminal=false\n',
    );
    return true;
  }

  static String _line(String s) =>
      s.replaceAll(r'\', r'\\').replaceAll(RegExp(r'[\r\n]+'), ' ');

  @override
  Future<void> describe(String title, String text, String channel) async {
    if (_file?.existsSync() ?? false) await enable(title, text, channel);
  }

  @override
  Future<void> disable() async {
    final File? f = _file;
    if (f != null && f.existsSync()) await f.delete();
  }

  @override
  Future<OpenOnWakeStatus> status() async {
    final File? f = _file;
    final bool on = f != null && f.existsSync();
    // Switched off by hand: the desktops write one of these lines.
    final bool off = on &&
        RegExp(
          r'^(Hidden=true|X-GNOME-Autostart-enabled=false)\s*$',
          multiLine: true,
        ).hasMatch(await f.readAsString());
    return OpenOnWakeStatus(supported: f != null, enabled: on, allowed: !off);
  }

  @override
  Future<bool> requestPermission() async => false;
}
