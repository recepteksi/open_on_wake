import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'backend.dart';
import 'status.dart';

/// Android (Kotlin) and macOS (Swift); where neither is, nothing.
final class ChannelOpenOnWake extends OpenOnWakeBackend {
  static const MethodChannel _channel = MethodChannel('open_on_wake');

  static bool get _supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.macOS);

  Future<bool> _words(
    String method,
    String title,
    String text,
    String channel,
  ) async =>
      _supported &&
      await _channel.invokeMethod<Object?>(method, <String, String>{
            'title': title,
            'text': text,
            'channel': channel,
          }) !=
          false;

  @override
  Future<bool> enable(String title, String text, String channel) =>
      _words('enable', title, text, channel);

  @override
  Future<void> describe(String title, String text, String channel) =>
      _words('describe', title, text, channel);

  @override
  Future<void> disable() async {
    if (_supported) await _channel.invokeMethod<void>('disable');
  }

  @override
  Future<OpenOnWakeStatus> status() async {
    final Map<String, bool>? m = _supported
        ? await _channel.invokeMapMethod<String, bool>('status')
        : null;
    return OpenOnWakeStatus(
      supported: _supported && (m?['supported'] ?? true),
      enabled: m?['enabled'] ?? false,
      allowed: m?['allowed'] ?? false,
    );
  }

  @override
  Future<bool> requestPermission() async =>
      _supported &&
      (await _channel.invokeMethod<bool>('requestPermission') ?? false);
}
