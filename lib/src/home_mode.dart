import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The app as the device's home screen: the last way in, for firmware that
/// blocks `OpenOnWake`. The Home button then opens the app, so give the user a
/// way out with [leave].
///
/// Needs an alias in the app's manifest (README). Android only; elsewhere, or
/// without the alias, everything answers false.
abstract final class HomeMode {
  static const MethodChannel _channel = MethodChannel('open_on_wake');

  static bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<bool> _ask(String key) async =>
      _supported &&
      ((await _channel.invokeMapMethod<String, bool>('homeMode'))?[key] ??
          false);

  /// Whether the manifest has the alias.
  static Future<bool> available() => _ask('available');

  /// Whether the app is offered as a home screen now.
  static Future<bool> enabled() => _ask('on');

  /// Offers the app as a home screen, or stops, and lets the user pick one:
  /// the system's page, else a list titled [chooserTitle]. True when either
  /// opened.
  static Future<bool> set({
    required bool enabled,
    String chooserTitle = '',
  }) async =>
      _supported &&
      (await _channel.invokeMethod<bool>('setHomeMode', <String, Object>{
            'on': enabled,
            'chooser': chooserTitle,
          }) ??
          false);

  /// Goes to the device's own home screen, asking which one (under
  /// [chooserTitle]) while this app is a home screen itself.
  static Future<bool> leave({String chooserTitle = ''}) async =>
      _supported &&
      (await _channel.invokeMethod<bool>('leave', <String, Object>{
            'chooser': chooserTitle,
          }) ??
          false);
}
