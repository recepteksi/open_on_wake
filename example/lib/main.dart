import 'package:material_ui/material_ui.dart';
import 'package:open_on_wake/open_on_wake.dart';

void main() => runApp(const MaterialApp(home: Settings()));

/// The switch and the permission.
class Settings extends StatefulWidget {
  /// The only screen.
  const Settings({super.key});

  @override
  State<Settings> createState() => _SettingsState();
}

class _SettingsState extends State<Settings> with WidgetsBindingObserver {
  OpenOnWakeStatus? _status;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _look();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Back from the system's page: the permission may be there now.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _look();
  }

  Future<void> _look() async {
    final OpenOnWakeStatus s = await OpenOnWake.status();
    debugPrint('open_on_wake: $s');
    if (mounted) setState(() => _status = s);
  }

  Future<void> _set(bool on) async {
    if (on) {
      await OpenOnWake.enable(title: 'Example', text: 'Opens by itself');
      await OpenOnWake.requestPermission();
    } else {
      await OpenOnWake.disable();
    }
    await _look();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (_status?.supported ?? false) ...<Widget>[
            const Text('Open when the device is switched on'),
            Switch(value: _status!.enabled, onChanged: _set),
          ] else if (_status != null)
            const Text('This platform cannot open an app by itself'),
          Text(_status == null ? '' : '$_status'),
        ],
      ),
    ),
  );
}
