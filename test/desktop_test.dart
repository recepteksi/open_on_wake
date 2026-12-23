@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:open_on_wake/open_on_wake.dart';
import 'package:open_on_wake/src/linux_open_on_wake.dart';
import 'package:open_on_wake/src/windows_open_on_wake.dart';

void main() {
  test('Linux: a file in the autostart folder, gone again', () async {
    final Directory home = Directory.systemTemp.createTempSync('wake');
    addTearDown(() => home.deleteSync(recursive: true));
    final LinuxOpenOnWake l = LinuxOpenOnWake(
      environment: <String, String>{'HOME': home.path},
      program: r'/opt/my $app/board',
    );
    expect((await l.status()).enabled, isFalse);
    await l.describe('', 'x', '');
    expect((await l.status()).enabled, isFalse, reason: 'only words');
    expect(await l.enable('My board', 'Opens\nby itself', ''), isTrue);
    final File f = File('${home.path}/.config/autostart/board.desktop');
    final List<String> lines = f.readAsLinesSync();
    expect(lines, contains(r'Exec="/opt/my \\$app/board"'));
    expect(lines, contains('Comment=Opens by itself'));
    expect((await l.status()).ready, isTrue);
    f.writeAsStringSync('Hidden=true\n', mode: FileMode.append);
    expect((await l.status()).allowed, isFalse);
    await l.disable();
    await l.disable();
    expect(f.existsSync(), isFalse);
  });

  test('Linux: an AppImage starts from its own file', () async {
    final Directory config = Directory.systemTemp.createTempSync('wake');
    addTearDown(() => config.deleteSync(recursive: true));
    await LinuxOpenOnWake(
      environment: <String, String>{
        'XDG_CONFIG_HOME': config.path,
        'APPIMAGE': '/home/a/Board.AppImage',
      },
      program: '/tmp/.mount_x/board',
    ).enable('', '', '');
    expect(
      File('${config.path}/autostart/board.desktop').readAsStringSync(),
      allOf(contains('Exec="/home/a/Board.AppImage"'), contains('Name=board')),
    );
  });

  test('Windows: the Run list, and what the user switched off', () async {
    final Map<String, String> list = <String, String>{};
    String approved = '';
    final List<String> opened = <String>[];
    final OpenOnWakeBackend w = WindowsOpenOnWake(
      program: r'C:\Program Files\Board\board.exe',
      run: (String p, List<String> a) async {
        ProcessResult r(bool ok, [String out = '']) =>
            ProcessResult(1, ok ? 0 : 1, out, '');
        if (p != 'reg') {
          opened.add(a.last);
          return r(true);
        }
        final String name = a[a.indexOf('/v') + 1];
        if (a[1].contains('StartupApproved')) {
          return r(approved.isNotEmpty, '  $name  REG_BINARY  $approved');
        }
        return switch (a.first) {
          'add' => () {
              list[name] = a[a.indexOf('/d') + 1];
              return r(true);
            }(),
          'delete' => r(list.remove(name) != null),
          _ => r(list.containsKey(name)),
        };
      },
    );
    expect((await w.status()).enabled, isFalse);
    await w.enable('', '', '');
    expect(list, <String, String>{
      'board': r'"C:\Program Files\Board\board.exe"',
    });
    expect((await w.status()).ready, isTrue);
    expect(await w.requestPermission(), isFalse);
    approved = '020000000000000000000000';
    expect((await w.status()).ready, isTrue);
    approved = '030000000000000000000000';
    expect((await w.status()).allowed, isFalse);
    expect(await w.requestPermission(), isTrue);
    expect(opened.single, 'ms-settings:startupapps');
    await w.disable();
    await w.disable();
    expect(list, isEmpty);
  });

  test('Windows: a refused registry is an error, not a silent no', () async {
    final OpenOnWakeBackend w = WindowsOpenOnWake(
      program: r'C:\Board\board.exe',
      run: (String p, List<String> a) async =>
          ProcessResult(1, 5, '', 'Access is denied.'),
    );
    await w.describe('', '', '');
    await expectLater(
      w.enable('', '', ''),
      throwsA(
        isA<ProcessException>().having(
          (ProcessException e) => e.message,
          'message',
          'Access is denied.',
        ),
      ),
    );
  });

  test('Linux without a home folder cannot do it, and says so', () async {
    final LinuxOpenOnWake l = LinuxOpenOnWake(environment: <String, String>{});
    expect(await l.enable('', '', ''), isFalse);
    expect((await l.status()).supported, isFalse);
    expect(await l.requestPermission(), isFalse);
    await l.describe('', '', '');
    await l.disable();
  });

  test('Flutter registers it', () {
    final OpenOnWakeBackend before = OpenOnWakeBackend.instance;
    addTearDown(() => OpenOnWakeBackend.instance = before);
    LinuxOpenOnWake.registerWith();
    expect(OpenOnWakeBackend.instance, isA<LinuxOpenOnWake>());
    WindowsOpenOnWake.registerWith();
    expect(OpenOnWakeBackend.instance, isA<WindowsOpenOnWake>());
  });

  test('the real registry: on, off, and nothing left', testOn: 'windows',
      () async {
    final WindowsOpenOnWake w = WindowsOpenOnWake(
      program: r'C:\open on wake test\open_on_wake_test.exe',
    );
    addTearDown(w.disable);
    expect((await w.status()).enabled, isFalse);
    expect(await w.enable('', '', ''), isTrue);
    expect((await w.status()).ready, isTrue);
    await w.disable();
    expect((await w.status()).enabled, isFalse);
  });

  test('a real desktop reads the file it wrote', testOn: 'linux', () async {
    final Directory config = Directory.systemTemp.createTempSync('wake');
    addTearDown(() => config.deleteSync(recursive: true));
    await LinuxOpenOnWake(
      environment: <String, String>{'XDG_CONFIG_HOME': config.path},
      program: r'/opt/my $app/100% "board"',
    ).enable('Board', 'Opens by itself', '');
    final ProcessResult r = await Process.run('desktop-file-validate', <String>[
      config.listSync(recursive: true).whereType<File>().single.path,
    ]);
    expect(r.exitCode, 0, reason: '${r.stdout}');
  },
      skip: Platform.environment['CI'] == null
          ? 'needs desktop-file-utils'
          : null);

  test('Windows: named after the program, however its ending is written',
      () async {
    final List<String> asked = <String>[];
    final WindowsOpenOnWake w = WindowsOpenOnWake(
      program: r'C:\Board\Board.EXE',
      run: (String p, List<String> a) async {
        asked.add(a[a.indexOf('/v') + 1]);
        return ProcessResult(1, 0, '', '');
      },
    );
    expect(await w.enable('', '', ''), isTrue);
    expect(asked.toSet(), <String>{'Board'});
  });

  test('Windows: off is only said when it is done', () async {
    bool done = false;
    await WindowsOpenOnWake(
      program: r'C:\Board\board.exe',
      run: (String p, List<String> a) async {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        done = a.first == 'delete';
        return ProcessResult(1, 0, '', '');
      },
    ).disable();
    expect(done, isTrue);
  });
}
