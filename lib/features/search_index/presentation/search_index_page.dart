import 'dart:async';
import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_client/settings_contract.dart';
import 'package:remya_ui/settings_ui.dart';

const _searchIndex = 'search-index';
const _folders = 'search-index.folders';
const _addFolder = 'search-index.add-folder';
const _removeFolder = 'search-index.remove-folder';

class SearchIndexPage extends StatefulWidget {
  const SearchIndexPage({super.key, required this.client, this.pickFolder});

  final SettingsClient client;
  final Future<String?> Function()? pickFolder;

  @override
  State<SearchIndexPage> createState() => _SearchIndexPageState();
}

class _SearchIndexPageState extends State<SearchIndexPage> {
  late final StreamSubscription<SettingsChange> _changes;
  Map<String, dynamic>? _state;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _changes = widget.client.changes.listen((change) {
      if (change.topic == _searchIndex && !_busy) {
        setState(() => _state = change.value);
      }
    }, onError: (Object _) {});
    _refresh();
  }

  @override
  void dispose() {
    _changes.cancel();
    super.dispose();
  }

  Future<void> _refresh() => _request('Get', const [_searchIndex]);

  Future<void> _request(String method, List<String> args) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final state = await widget.client.call(method, args);
      if (mounted) setState(() => _state = state);
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _add() async {
    try {
      final path =
          await (widget.pickFolder?.call() ??
              getDirectoryPath(confirmButtonText: 'Select folder'));
      if (!mounted || path == null) return;
      final recursive = await showDialog<bool>(
        context: context,
        builder: (context) => _FolderScopeDialog(
          path: path,
          singleAllowed: _state?['can_add_single'] == true,
          recursiveAllowed: _state?['can_add_recursive'] == true,
        ),
      );
      if (!mounted || recursive == null) return;
      await _request('Set', [
        _addFolder,
        jsonEncode({'path': path, 'recursive': recursive}),
      ]);
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;
    if (state == null && _busy) return const LinearProgressIndicator();
    final error = _error ?? state?['error'] as String?;
    final available = state?['available'] == true;
    final canAdd =
        state?['can_add_single'] == true || state?['can_add_recursive'] == true;
    final folders = (state?['folders'] as List? ?? const []).cast<Map>();
    return Column(
      crossAxisAlignment: .stretch,
      spacing: 12,
      children: [
        if (error != null)
          SettingsSurface(
            padding: .zero,
            child: SettingRow(
              id: 'search-index-status',
              label: Row(
                spacing: 12,
                children: [
                  const Icon(Icons.info_outline_rounded),
                  Expanded(child: Text(error)),
                ],
              ),
              control: SettingsButton(
                label: 'Retry',
                onPressed: _busy ? null : _refresh,
              ),
            ),
          ),
        if (available)
          SettingsSurface(
            padding: .zero,
            child: Column(
              children: [
                SettingRow(
                  id: _folders,
                  label: SettingLabel(
                    'Indexed folders',
                    description: canAdd
                        ? 'Removing an entry leaves its files on disk.'
                        : 'LocalSearch indexing settings are read-only.',
                  ),
                  control: SettingsButton(
                    key: const ValueKey(_addFolder),
                    label: 'Add folder',
                    variant: .filled,
                    icon: const Icon(Icons.create_new_folder_outlined),
                    onPressed: _busy || !canAdd ? null : _add,
                  ),
                ),
                if (folders.isEmpty) ...[
                  const Divider(height: 1, indent: 20, endIndent: 20),
                  const SettingRow(
                    id: 'search-index-empty',
                    label: Text('No folders configured for indexing'),
                  ),
                ],
                for (final folder in folders) ...[
                  const Divider(height: 1, indent: 20, endIndent: 20),
                  _FolderRow(
                    entry: folder['entry'] as String,
                    path: folder['path'] as String?,
                    recursive: folder['recursive'] as bool,
                    onRemove: _busy || folder['writable'] != true
                        ? null
                        : () => _request('Set', [
                            _removeFolder,
                            jsonEncode({
                              'entry': folder['entry'],
                              'recursive': folder['recursive'],
                            }),
                          ]),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _FolderRow extends StatelessWidget {
  const _FolderRow({
    required this.entry,
    required this.path,
    required this.recursive,
    required this.onRemove,
  });

  final String entry;
  final String? path;
  final bool recursive;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) => SettingRow(
    id: '$_folders:$recursive:$entry',
    label: SettingLabel(
      path ?? entry,
      description: path == null
          ? 'Folder path unavailable'
          : recursive
          ? 'Includes subfolders'
          : 'This folder only',
    ),
    control: Tooltip(
      message: 'Remove ${path ?? entry} from the index',
      child: SettingsButton(label: 'Remove from index', onPressed: onRemove),
    ),
  );
}

class _FolderScopeDialog extends StatelessWidget {
  const _FolderScopeDialog({
    required this.path,
    required this.singleAllowed,
    required this.recursiveAllowed,
  });

  final String path;
  final bool singleAllowed;
  final bool recursiveAllowed;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Add folder to index'),
    content: Text(path),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      SettingsButton(
        label: 'This folder only',
        onPressed: singleAllowed ? () => Navigator.pop(context, false) : null,
      ),
      SettingsButton(
        label: 'Include subfolders',
        onPressed: recursiveAllowed ? () => Navigator.pop(context, true) : null,
      ),
    ],
  );
}
