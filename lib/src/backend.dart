import 'channel_open_on_wake.dart';
import 'status.dart';

/// What a platform implements; `OpenOnWake` documents the methods.
abstract class OpenOnWakeBackend {
  /// The one in use; Flutter registers the right one at start.
  static OpenOnWakeBackend instance = ChannelOpenOnWake();

  /// See `OpenOnWake.enable`.
  Future<bool> enable(String title, String text, String channel);

  /// See `OpenOnWake.describe`.
  Future<void> describe(String title, String text, String channel);

  /// See `OpenOnWake.disable`.
  Future<void> disable();

  /// See `OpenOnWake.status`.
  Future<OpenOnWakeStatus> status();

  /// See `OpenOnWake.requestPermission`.
  Future<bool> requestPermission();
}
