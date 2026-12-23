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
    await l.enable('My board', 'Opens\nby itself', '');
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
}
