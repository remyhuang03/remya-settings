import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:remya_client/settings_contract.dart';
import 'package:remya_ui/settings_ui.dart';

import '../../applications/presentation/application_icon.dart';

class KioskPage extends StatefulWidget {
  const KioskPage({super.key, required this.client});

  final SettingsClient client;

  @override
  State<KioskPage> createState() => _KioskPageState();
}

class _KioskPageState extends State<KioskPage> {
  Map<String, dynamic>? _state;
  Timer? _poll;
  StreamSubscription<SettingsChange>? _changes;
  String? _error;
  bool _busy = false;
  bool _polling = false;
  int _revision = 0;

  bool get _running => _preview?['state'] == 'running';
  Map? get _preview => _state?['preview'] as Map?;
  Map? get _saved => _state?['saved'] as Map?;

  @override
  void initState() {
    super.initState();
    _refresh();
    _changes = widget.client.changes.listen((event) {
      if (event.topic == 'kiosk' || event.topic.startsWith('kiosk.')) {
        _refresh();
      }
    }, onError: (Object _) {});
    _poll = Timer.periodic(const Duration(seconds: 2), (_) {
      if (_running && _error == null) _pollPreview();
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    _changes?.cancel();
    super.dispose();
  }

  Future<void> _request(String method, List<String> arguments) async {
    if (_busy) return;
    _revision++;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await widget.client.call(method, arguments);
      if (mounted) setState(() => _state = result);
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pollPreview() async {
    if (_polling || _busy) return;
    _polling = true;
    final revision = _revision;
    try {
      final result = await widget.client.call('Get', const ['kiosk']);
      if (mounted && revision == _revision) setState(() => _state = result);
    } catch (error) {
      if (mounted && revision == _revision) setState(() => _error = '$error');
    } finally {
      _polling = false;
    }
  }

  Future<void> _refresh() => _request('Get', const ['kiosk']);

  Future<void> _set(String id, String value) =>
      _request('Set', [id, jsonEncode(value)]);

  Future<void> _editName() async {
    final value = await showDialog<String>(
      context: context,
      builder: (_) => _SessionNameDialog(initial: _saved?['name'] as String?),
    );
    if (value != null && mounted) await _set('kiosk.864aff36', value);
  }

  Future<void> _chooseApp(List<Map<String, dynamic>> apps) async {
    final value = await showDialog<String>(
      context: context,
      builder: (_) => _KioskAppPicker(apps: apps),
    );
    if (value != null && mounted) await _set('kiosk.9ec480c1', value);
  }

  @override
  Widget build(BuildContext context) {
    final apps = (_state?['apps'] as List? ?? const [])
        .cast<Map<String, dynamic>>();
    final name = _saved?['name'] as String?;
    final appId = _saved?['app'] as String?;
    final app = apps.where((candidate) => candidate['id'] == appId).firstOrNull;
    final error = _state?['error'] as String?;
    final reason = _state?['reason'] as String?;
    final previewError = _preview?['error'] as String?;
    final sessionInstalled = _state?['session_installed'] == true;
    final canConfigure = !_busy && !_running && _state != null && error == null;
    final canStart =
        canConfigure && _state?['available'] == true && app != null;
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        if ((_error ?? error) case final message?)
          SettingsErrorCard(message: message, onRetry: _busy ? null : _refresh),
        if (_busy) const RemyaLoadingBar(),
        SettingsGroup(
          title: 'Kiosk session',
          children: [
            SettingRow(
              id: 'kiosk.864aff36',
              label: const Text('Session name'),
              control: SettingsButton(
                onPressed: canConfigure ? _editName : null,
                label: name ?? 'Set name',
              ),
            ),
            SettingRow(
              id: 'kiosk.9ec480c1',
              label: const Text('Application'),
              control: SettingsButton(
                onPressed: canConfigure && apps.isNotEmpty
                    ? () => _chooseApp(apps)
                    : null,
                label:
                    app?['name'] as String? ??
                    (appId == null
                        ? (apps.isEmpty && _state != null
                              ? 'No compatible apps'
                              : 'Choose app')
                        : 'App unavailable'),
              ),
            ),
          ],
        ),
        SettingsGroup(
          title: 'Preview',
          trailing: TextButton.icon(
            onPressed: _busy ? null : _refresh,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Refresh'),
          ),
          children: [
            SettingRow(
              id: 'kiosk.preview',
              label: Column(
                crossAxisAlignment: .start,
                spacing: 4,
                children: [
                  Text(switch ((_running, previewError, reason)) {
                    (true, _, _) => 'Preview running',
                    (false, final String _, _) => 'Preview failed',
                    (false, _, final String _) => 'Preview unavailable',
                    _ => 'Try the Kiosk session',
                  }),
                  if ((previewError ?? reason) case final message?)
                    _KioskStatus(message: message)
                  else
                    const Text(
                      'Opens the selected app with temporary preferences.',
                    ),
                ],
              ),
              control: _running
                  ? SettingsButton(
                      onPressed: _busy
                          ? null
                          : () => _set('kiosk.preview', 'stop'),
                      label: 'Stop',
                    )
                  : SettingsButton(
                      onPressed: canStart
                          ? () => _set('kiosk.preview', 'start')
                          : null,
                      label: 'Start preview',
                      variant: .filled,
                    ),
            ),
          ],
        ),
        if (_state != null)
          SettingsGroup(
            title: 'Sign-in session',
            children: [
              SettingRow(
                id: 'kiosk.sign-in',
                label: Column(
                  crossAxisAlignment: .start,
                  spacing: 4,
                  children: [
                    if (sessionInstalled)
                      const Text('Remya Kiosk is installed')
                    else
                      const _KioskStatus(
                        message: 'Remya Kiosk is unavailable at sign-in',
                      ),
                    Text(
                      sessionInstalled
                          ? 'Choose Remya Kiosk at sign-in with the dedicated account. Configure the app from that account first.'
                          : 'An administrator must install the Remya Kiosk login session.',
                    ),
                  ],
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _KioskStatus extends StatelessWidget {
  const _KioskStatus({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 8,
    children: [
      const Icon(Icons.info_outline_rounded, size: 18),
      Expanded(child: Text(message)),
    ],
  );
}

class _KioskAppPicker extends StatefulWidget {
  const _KioskAppPicker({required this.apps});

  final List<Map<String, dynamic>> apps;

  @override
  State<_KioskAppPicker> createState() => _KioskAppPickerState();
}

class _KioskAppPickerState extends State<_KioskAppPicker> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim().toLowerCase();
    final apps = widget.apps.where((app) {
      return '${app['name']} ${app['id']}'.toLowerCase().contains(query);
    }).toList();
    return AlertDialog(
      title: const Text('Choose an application'),
      content: SizedBox(
        width: 480,
        height: 420,
        child: Column(
          spacing: 12,
          children: [
            RemyaSearchField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              hintText: 'Search system applications',
            ),
            Expanded(
              child: apps.isEmpty
                  ? const Center(child: Text('No matching applications'))
                  : ListView.builder(
                      itemCount: apps.length,
                      itemBuilder: (context, index) {
                        final app = apps[index];
                        return ListTile(
                          leading: ApplicationIcon(
                            icon: app['icon'] as String?,
                          ),
                          title: Text(app['name'] as String),
                          subtitle: Text(app['id'] as String),
                          onTap: () =>
                              Navigator.pop(context, app['id'] as String),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}

class _SessionNameDialog extends StatefulWidget {
  const _SessionNameDialog({required this.initial});

  final String? initial;

  @override
  State<_SessionNameDialog> createState() => _SessionNameDialogState();
}

class _SessionNameDialogState extends State<_SessionNameDialog> {
  late final _controller = TextEditingController(text: widget.initial ?? '');
  static final _controlCharacter = RegExp(r'[\x00-\x1f\x7f-\x9f]');

  String get _name => _controller.text.trim();
  bool get _valid =>
      _name.isNotEmpty &&
      _name.runes.length <= 80 &&
      !_controlCharacter.hasMatch(_name);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    if (_valid) Navigator.pop(context, _name);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Session name'),
    content: SizedBox(
      width: 360,
      child: TextField(
        controller: _controller,
        autofocus: true,
        decoration: InputDecoration(
          labelText: 'Name',
          errorText: _name.isEmpty || _valid
              ? null
              : 'Use up to 80 characters without control characters.',
        ),
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) => _save(),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _valid ? _save : null, child: const Text('Save')),
    ],
  );
}
