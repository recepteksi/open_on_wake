import 'backend.dart';
import 'status.dart';

/// iOS and the web, where no app may open itself: nothing fails, and every
/// answer says that it is not possible, so the app can hide its switch.
final class NoOpenOnWake extends OpenOnWakeBackend {
  /// Called by Flutter; the web hands over a registrar, iOS nothing.
  static void registerWith([Object? registrar]) =>
      OpenOnWakeBackend.instance = NoOpenOnWake();

  @override
  Future<bool> enable(String title, String text, String channel) async => false;

  @override
  Future<void> describe(String title, String text, String channel) async {}

  @override
  Future<void> disable() async {}

  @override
  Future<OpenOnWakeStatus> status() async => const OpenOnWakeStatus(
        supported: false,
        enabled: false,
        allowed: false,
      );

  @override
  Future<bool> requestPermission() async => false;
}
