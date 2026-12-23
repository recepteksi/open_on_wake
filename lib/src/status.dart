/// How things stand, from [OpenOnWake.status].
final class OpenOnWakeStatus {
  /// Normally made by [OpenOnWake.status].
  const OpenOnWakeStatus({
    required this.supported,
    required this.enabled,
    required this.allowed,
  });

  /// Android, macOS 13 and later, Windows and Linux.
  final bool supported;

  /// Whether [OpenOnWake.enable] was called.
  final bool enabled;

  /// Whether the system lets it. False on Android 10 and later until "display
  /// over other apps" is allowed, and on a computer whose user switched the
  /// app off in the list of startup apps.
  final bool allowed;

  /// Whether the app will open.
  bool get ready => supported && enabled && allowed;

  @override
  String toString() => 'OpenOnWakeStatus(supported: $supported, '
      'enabled: $enabled, allowed: $allowed)';
}
