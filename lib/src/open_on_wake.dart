import 'backend.dart';
import 'status.dart';

/// Opens the app whenever the device is switched on. The user can still leave
/// it: this is not a kiosk lock.
///
/// On iOS and the web no app may open itself: everything does nothing and
/// [OpenOnWakeStatus.supported] is false, so no platform check is needed.
abstract final class OpenOnWake {
  static OpenOnWakeBackend get _b => OpenOnWakeBackend.instance;

  /// Turns it on and keeps it on, over restarts too. [title] (the app's name
  /// when empty) and [text] are for the quiet notification Android demands of
  /// an app that listens in the background; [channelName] is the
  /// notification's name in the settings.
  ///
  /// False where it is not possible; an error only when the system refused.
  static Future<bool> enable({
    required String text,
    String title = '',
    String channelName = 'Auto start',
  }) =>
      _b.enable(title, text, channelName);

  /// Changes only the notification's words (another language), on or off.
  static Future<void> describe({
    required String text,
    String title = '',
    String channelName = 'Auto start',
  }) =>
      _b.describe(title, text, channelName);

  /// Turns it off; the notification goes away.
  static Future<void> disable() => _b.disable();

  /// How things stand now.
  static Future<OpenOnWakeStatus> status() => _b.status();

  /// Opens the system's page where the user can allow it ("display over other
  /// apps", or the list of startup apps); true when it opened, false when
  /// nothing has to be allowed or there is no such page.
  static Future<bool> requestPermission() => _b.requestPermission();
}
