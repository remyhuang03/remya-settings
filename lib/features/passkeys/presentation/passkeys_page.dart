import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:remya_client/settings_contract.dart';
import 'package:remya_ui/settings_ui.dart';

class PasskeysPage extends StatefulWidget {
  const PasskeysPage({super.key, required this.client});

  final SettingsClient client;

  @override
  State<PasskeysPage> createState() => _PasskeysPageState();
}

class _PasskeysPageState extends State<PasskeysPage> {
  final _search = TextEditingController();
  Map<String, dynamic>? _state;
  List<Map<String, dynamic>> _credentials = [];
  Map<String, dynamic>? _device;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() operation) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await operation();
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _refresh() => _run(() async {
    final state = await widget.client.call('Get', ['passkeys']);
    if (!mounted) return;
    setState(() {
      _state = state;
      _device = null;
      _credentials = [];
      _search.clear();
    });
  });

  Future<void> _openProvider(String id) => _run(() async {
    await widget.client.call('Set', ['passkeys.open-provider', jsonEncode(id)]);
  });

  Future<void> _read(
    Map<String, dynamic> device, {
    Map<String, dynamic>? credential,
  }) async {
    final pin = await showDialog<String>(
      context: context,
      builder: (_) => _SecurityKeyPinDialog(
        device: device['name'] as String,
        site: credential?['rp_id'] as String?,
        account: credential == null ? null : _account(credential),
      ),
    );
    if (pin == null || !mounted) return;
    await _run(() async {
      final List<Map<String, dynamic>> credentials;
      try {
        final result = await widget.client.passkeyCredentials(
          device: device['id'] as String,
          pin: pin,
          deleteCredential: credential?['id'] as String?,
        );
        credentials = (result['credentials'] as List)
            .cast<Map<String, dynamic>>()
            .toList();
      } catch (_) {
        if (credential != null && mounted) {
          setState(() {
            _device = null;
            _credentials = [];
            _search.clear();
          });
        }
        rethrow;
      }
      if (!mounted) return;
      setState(() {
        if (_device?['id'] != device['id']) _search.clear();
        _device = device;
        _credentials = credentials;
      });
    });
  }

  String? _account(Map<String, dynamic> credential) {
    final values = {
      credential['user_name'] as String?,
      credential['display_name'] as String?,
    }.whereType<String>().where((value) => value.isNotEmpty);
    return values.isEmpty ? null : values.join(' — ');
  }

  @override
  Widget build(BuildContext context) {
    final devices = (_state?['devices'] as List? ?? const [])
        .cast<Map<String, dynamic>>();
    final providers = (_state?['providers'] as List? ?? const [])
        .cast<Map<String, dynamic>>();
    final available = _state?['available'] == true;
    final reason = _state?['reason'] as String?;
    final query = _search.text.trim().toLowerCase();
    final visible = _credentials.where(
      (entry) => '${entry['rp_id']} ${_account(entry) ?? ''}'
          .toLowerCase()
          .contains(query),
    );
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        if (_error case final error?)
          SettingsErrorCard(message: error, onRetry: _busy ? null : _refresh),
        if (_busy) const RemyaLoadingBar(),
        SettingsGroup(
          title: 'Security keys',
          trailing: TextButton.icon(
            onPressed: _busy ? null : _refresh,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Refresh'),
          ),
          children: [
            if (_state != null && devices.isEmpty)
              SettingRow(
                id: 'passkeys.no-devices',
                label: Row(
                  spacing: 8,
                  children: [
                    const Icon(Icons.info_outline_rounded, size: 18),
                    Expanded(
                      child: Text(
                        reason ??
                            (available
                                ? 'Connect a USB FIDO2 security key.'
                                : 'Security key management is unavailable.'),
                      ),
                    ),
                  ],
                ),
              ),
            for (final device in devices)
              SettingRow(
                id: 'passkeys.device.${device['id']}',
                label: Column(
                  crossAxisAlignment: .start,
                  spacing: 4,
                  children: [
                    Text(device['name'] as String),
                    if (device['reason'] case final String reason)
                      Row(
                        spacing: 8,
                        children: [
                          const Icon(Icons.info_outline_rounded, size: 18),
                          Expanded(child: Text(reason)),
                        ],
                      ),
                  ],
                ),
                control: SettingsButton(
                  onPressed: !_busy && available && device['supported'] == true
                      ? () => _read(device)
                      : null,
                  label: 'View passkeys',
                ),
              ),
          ],
        ),
        if (_device case final device?) ...[
          SettingsSectionTitle('Passkeys on ${device['name']}'),
          RemyaSearchField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            hintText: 'Search by site or account',
          ),
          const SizedBox(height: 12),
          SettingsSurface(
            padding: .zero,
            child: settingsRows([
              if (visible.isEmpty)
                SettingRow(
                  id: 'passkeys.no-results',
                  label: Text(
                    _credentials.isEmpty
                        ? 'No discoverable passkeys on this security key.'
                        : 'No matching passkeys.',
                  ),
                ),
              for (final credential in visible)
                SettingRow(
                  id: 'passkeys.credential.${credential['id']}',
                  label: Column(
                    crossAxisAlignment: .start,
                    spacing: 4,
                    children: [
                      Text(credential['rp_id'] as String),
                      if (_account(credential) case final account?)
                        Text(account),
                    ],
                  ),
                  control: SettingsButton(
                    label: 'Delete',
                    variant: .destructive,
                    onPressed: _busy
                        ? null
                        : () => _read(device, credential: credential),
                  ),
                ),
            ]),
          ),
        ],
        if (providers.isNotEmpty)
          AdvancedSection(
            storageKey: const PageStorageKey('passkeys.providers'),
            child: settingsRows([
              for (final provider in providers)
                SettingsLinkRow(
                  title: provider['name'] as String,
                  external: true,
                  onTap: _busy
                      ? null
                      : () => _openProvider(provider['id'] as String),
                ),
            ]),
          ),
      ],
    );
  }
}

class _SecurityKeyPinDialog extends StatefulWidget {
  const _SecurityKeyPinDialog({
    required this.device,
    required this.site,
    required this.account,
  });

  final String device;
  final String? site;
  final String? account;

  @override
  State<_SecurityKeyPinDialog> createState() => _SecurityKeyPinDialogState();
}

class _SecurityKeyPinDialogState extends State<_SecurityKeyPinDialog> {
  final _pin = TextEditingController();
  bool get _canSubmit => _pin.text.runes.length >= 4;

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_canSubmit) return;
    final pin = _pin.text;
    _pin.clear();
    Navigator.pop(context, pin);
  }

  @override
  Widget build(BuildContext context) {
    final site = widget.site;
    return AlertDialog(
      title: Text(site == null ? 'View passkeys' : 'Delete this passkey?'),
      scrollable: true,
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: .min,
          crossAxisAlignment: .stretch,
          spacing: 12,
          children: [
            Text('Security key: ${widget.device}'),
            if (site != null) ...[
              Text('Site: $site'),
              if (widget.account case final account?) Text('Account: $account'),
              const Text(
                'This permanently removes the passkey from this security key.',
              ),
            ],
            TextField(
              controller: _pin,
              autofocus: true,
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              decoration: const InputDecoration(labelText: 'Security key PIN'),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _submit(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _canSubmit ? _submit : null,
          style: site == null ? null : destructiveFilledButtonStyle(context),
          child: Text(site == null ? 'View' : 'Delete'),
        ),
      ],
    );
  }
}
