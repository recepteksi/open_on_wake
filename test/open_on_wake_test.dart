import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_on_wake/open_on_wake.dart';
import 'package:open_on_wake/src/no_open_on_wake.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const MethodChannel channel = MethodChannel('open_on_wake');
  final List<MethodCall> calls = <MethodCall>[];

  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall c) async {
      calls.add(c);
      return switch (c.method) {
        'status' => <String, bool>{'enabled': true, 'allowed': false},
        'requestPermission' || 'setHomeMode' || 'leave' => true,
        'homeMode' => <String, bool>{'available': true, 'on': false},
        _ => null,
      };
    });
  });

  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test(
    'Android: texts reach the notification, a missing permission shows',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      await OpenOnWake.enable(title: 'Board', text: 'Opens by itself');
      expect(calls.single.arguments, <String, String>{
        'title': 'Board',
        'text': 'Opens by itself',
        'channel': 'Auto start',
      });
      final OpenOnWakeStatus s = await OpenOnWake.status();
      expect(
        (s.supported, s.enabled, s.allowed, s.ready),
        (true, true, false, false),
      );
      expect(await OpenOnWake.requestPermission(), isTrue);
      await OpenOnWake.describe(text: 'Kendi açılır');
      expect(calls.last.method, 'describe');
      await OpenOnWake.disable();
      expect(calls.last.method, 'disable');
      expect(await HomeMode.available(), isTrue);
      expect(await HomeMode.enabled(), isFalse);
      expect(await HomeMode.set(enabled: true, chooserTitle: 'Home'), isTrue);
      expect(calls.last.arguments, <String, Object>{
        'on': true,
        'chooser': 'Home',
      });
      expect(await HomeMode.leave(), isTrue);
    },
  );

  test('a Mac is asked too, and an old one says it cannot', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    await OpenOnWake.enable(text: 'b');
    expect(calls.single.method, 'enable');
    expect((await OpenOnWake.status()).supported, isTrue);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('open_on_wake'),
      (MethodCall _) async => <String, bool>{'supported': false},
    );
    expect((await OpenOnWake.status()).supported, isFalse);
  });

  test('without a registered platform it says so and calls nothing', () async {
    for (final TargetPlatform p in TargetPlatform.values) {
      if (p == TargetPlatform.android || p == TargetPlatform.macOS) continue;
      debugDefaultTargetPlatformOverride = p;
      await OpenOnWake.enable(title: 'a', text: 'b');
      await OpenOnWake.describe(text: 'b');
      await OpenOnWake.disable();
      expect(await HomeMode.available(), isFalse);
      expect(await HomeMode.set(enabled: true), isFalse);
      expect(await HomeMode.leave(), isFalse);
      expect(await OpenOnWake.requestPermission(), isFalse);
      expect((await OpenOnWake.status()).supported, isFalse);
    }
    expect(calls, isEmpty);
  });

  test('iOS and web: no error, and the app can hide it', () async {
    final OpenOnWakeBackend before = OpenOnWakeBackend.instance;
    addTearDown(() => OpenOnWakeBackend.instance = before);
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    NoOpenOnWake.registerWith();
    final OpenOnWakeStatus s = await OpenOnWake.status();
    expect((s.supported, s.enabled, s.allowed), (false, false, false));
    expect(await OpenOnWake.enable(text: 'a'), isFalse);
    expect(await OpenOnWake.requestPermission(), isFalse);
    await OpenOnWake.describe(text: 'a');
    await OpenOnWake.disable();
    expect(await HomeMode.available(), isFalse);
    expect(calls, isEmpty);
  });

  test('the status reads well in a log', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(
      '${await OpenOnWake.status()}',
      'OpenOnWakeStatus(supported: true, enabled: true, allowed: false)',
    );
  });

  test('without an answer it is off, and nothing opened', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => null);
    final OpenOnWakeStatus s = await OpenOnWake.status();
    expect((s.supported, s.enabled, s.allowed), (true, false, false));
    expect(await OpenOnWake.requestPermission(), isFalse);
    expect(await HomeMode.available(), isFalse);
    expect(await HomeMode.set(enabled: true), isFalse);
    expect(await HomeMode.leave(), isFalse);
  });

  test('on is only said when the system did not say no', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    for (final (Object? said, bool on) in <(Object?, bool)>[
      (null, true),
      (true, true),
      (false, false),
    ]) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async => said);
      expect(await OpenOnWake.enable(text: 'b'), on, reason: '$said');
    }
  });

  test('a system that fails says so to the app', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            channel, (_) async => throw PlatformException(code: 'no'));
    await expectLater(
        OpenOnWake.enable(text: 'b'), throwsA(isA<PlatformException>()));
    await expectLater(OpenOnWake.disable(), throwsA(isA<PlatformException>()));
  });
}
