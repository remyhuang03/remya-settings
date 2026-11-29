import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:remya_ui/settings_ui.dart';

import '../../applications/presentation/application_metadata.dart';
import '../application/storage_controller.dart';
import 'automatic_cleanup.dart';
import 'cleanup_hero.dart';
import 'cleanup_widgets.dart';
import 'storage_widgets.dart';

class CleanupPage extends StatefulWidget {
  const CleanupPage({super.key, required this.controller});
  final StorageController controller;
  @override
  State<CleanupPage> createState() => _CleanupPageState();
}

class _CleanupPageState extends State<CleanupPage> {
  bool _trash = false, _packageCache = false, _uninstalled = false;
  final _folders = <String>{}, _packages = <String>{}, _files = <String>{};
  int _keep = 2;

  StorageController get c => widget.controller;
  Map part(String id) => c.cleanup[id] as Map? ?? {};
  List<Map> rows(String section, String key) =>
      (part(section)[key] as List? ?? []).cast<Map>();
  List<Map> get folders => rows('cache', 'folders');
  List<Map> get packages =>
      rows('orphans', 'packages').toList()
        ..sort((a, b) => (b['bytes'] as num).compareTo(a['bytes'] as num));
  List<Map> get files => rows('large_files', 'files');

  num _sum(List<Map> items, Set<String> chosen, String key) => items
      .where((i) => chosen.contains(i[key]))
      .fold<num>(0, (s, i) => s + (i['bytes'] as num));
  num get packageCacheBytes => math.min(
    part('package_cache')['bytes'] as num? ?? 0,
    ((part('package_cache')['candidates'] as Map?)?['$_keep'] as num? ?? 0) +
        (_uninstalled
            ? part('package_cache')['uninstalled_bytes'] as num? ?? 0
            : 0),
  );
  num get selectedBytes =>
      (_trash ? part('trash')['bytes'] as num? ?? 0 : 0) +
      _sum(folders, _folders, 'name') +
      (_packageCache ? packageCacheBytes : 0) +
      _sum(packages, _packages, 'name') +
      _sum(files, _files, 'path');
  bool get anySelected =>
      _trash ||
      _packageCache ||
      _folders.isNotEmpty ||
      _packages.isNotEmpty ||
      _files.isNotEmpty;

  @override
  void initState() {
    super.initState();
    c.reload();
  }

  List<String> get _permanent => [
    if (_trash) 'Trash: ${part('trash')['items'] ?? 0} items',
    for (final f in folders.where((f) => _folders.contains(f['name'])))
      'Cache folder: ${f['name']} (${formatBytes(f['bytes'] as num)})',
    if (_packageCache)
      'Package cache: keep $_keep latest versions${_uninstalled ? '; also remove versions of uninstalled packages' : ''}',
    for (final p in packages.where((p) => _packages.contains(p['name'])))
      'Package: ${p['name']} ${p['version']}',
  ];

  Future<void> _clean() async {
    final permanent = _permanent;
    final trashed = files
        .where((f) => _files.contains(f['path']))
        .map((f) => f['path'] as String)
        .toList();
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => CleanupConfirmDialog(
        permanent: permanent,
        trashed: trashed,
        bytes: selectedBytes,
      ),
    );
    if (accepted != true || !mounted || c.busy) return;
    final before = (c.storage['usage'] as Map?)?['volume']?['free'] as num?;
    final actions = <(String, Object)>[
      if (_trash) ('cleanup.trash', {'action': 'empty'}),
      if (_folders.isNotEmpty)
        ('cleanup.cache', {'folders': _folders.toList()}),
      if (_packageCache)
        ('cleanup.package-cache', {'keep': _keep, 'uninstalled': _uninstalled}),
      if (_packages.isNotEmpty)
        (
          'cleanup.orphans',
          {
            'packages': [
              for (final p in packages.where(
                (p) => _packages.contains(p['name']),
              ))
                {'name': p['name'], 'version': p['version']},
            ],
          },
        ),
      if (_files.isNotEmpty) ('cleanup.large-files', {'paths': trashed}),
    ];
    for (final (id, payload) in actions) {
      if (!await c.change(id, payload)) return;
    }
    if (!mounted) return;
    final after = (c.storage['usage'] as Map?)?['volume']?['free'] as num?;
    setState(() {
      _trash = _packageCache = false;
      _folders.clear();
      _packages.clear();
      _files.clear();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          before == null || after == null
              ? 'Cleanup completed'
              : 'Freed ${formatBytes(math.max(0, after - before))}',
        ),
      ),
    );
  }

  /// A checkbox that selects every item of a list: checked, mixed or empty.
  Widget _listCheckbox(Set<String> chosen, List<Map> items, String key) =>
      Checkbox(
        tristate: true,
        value: chosen.isEmpty
            ? false
            : chosen.length == items.length
            ? true
            : null,
        onChanged: c.busy || items.isEmpty
            ? null
            : (_) => setState(() {
                if (chosen.length == items.length) {
                  chosen.clear();
                } else {
                  chosen.addAll(items.map((i) => i[key] as String));
                }
              }),
      );

  void _pick(Set<String> chosen, String key, bool? value) =>
      setState(() => value == true ? chosen.add(key) : chosen.remove(key));

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: c,
    builder: (context, _) {
      final theme = Theme.of(context);
      final trash = part('trash');
      final trashItems = trash['items'] as int? ?? 0;
      final broken = trash['broken'] as int? ?? 0;
      final cacheTotal = part('cache')['bytes'] as num? ?? 0;
      final largestFolder = folders.fold<num>(
        0,
        (m, f) => math.max(m, f['bytes'] as num),
      );
      final pc = part('package_cache');
      final recommendations = <Widget>[
        CleanupRecommendation(
          key: const ValueKey('cleanup-trash'),
          icon: Icons.delete_outline_rounded,
          title: 'Trash',
          explanation: trashItems == 0
              ? 'The Trash is empty'
              : '$trashItems items will be permanently deleted',
          bytes: trashItems == 0 ? null : trash['bytes'] as num?,
          error: trash['error'] as String?,
          note: broken > 0
              ? '$broken damaged Trash entries on other drives were skipped'
              : null,
          checkbox: trashItems == 0
              ? null
              : Checkbox(
                  value: _trash,
                  onChanged: c.busy
                      ? null
                      : (v) => setState(() => _trash = v == true),
                ),
        ),
        CleanupRecommendation(
          key: const ValueKey('cleanup-cache'),
          icon: Icons.folder_outlined,
          title: 'Cached files',
          explanation: 'Close the apps first; they rebuild their caches',
          bytes: cacheTotal,
          error: part('cache')['error'] as String?,
          checkbox: folders.isEmpty
              ? null
              : _listCheckbox(_folders, folders, 'name'),
          details: CleanupItemList(
            items: folders,
            itemBuilder: (f) => CleanupItemRow(
              checked: _folders.contains(f['name']),
              onChanged: c.busy
                  ? null
                  : (v) => _pick(_folders, f['name'] as String, v),
              title: f['name'] as String,
              bytes: f['bytes'] as num,
              share: largestFolder > 0
                  ? (f['bytes'] as num) / largestFolder
                  : 0,
            ),
          ),
        ),
        CleanupRecommendation(
          key: const ValueKey('cleanup-package-cache'),
          icon: Icons.inventory_2_outlined,
          title: 'Package cache',
          explanation: 'Older downloaded package versions',
          bytes: packageCacheBytes,
          error: pc['missing_tool'] as String? ?? pc['error'] as String?,
          locked: true,
          checkbox: Checkbox(
            value: _packageCache,
            onChanged: c.busy
                ? null
                : (v) => setState(() => _packageCache = v == true),
          ),
          details: Column(
            crossAxisAlignment: .start,
            spacing: 12,
            children: [
              Row(
                spacing: 16,
                children: [
                  const Expanded(child: Text('Latest versions to keep')),
                  SettingsSegmentedButton<int>.choices(
                    choices: const {1: '1', 2: '2', 3: '3'},
                    selected: _keep,
                    onSelected: c.busy
                        ? null
                        : (v) => setState(() => _keep = v),
                  ),
                ],
              ),
              Row(
                spacing: 16,
                children: [
                  Expanded(
                    child: Text(
                      'Also remove all versions of uninstalled packages '
                      '(${formatBytes(pc['uninstalled_bytes'] as num? ?? 0)})',
                    ),
                  ),
                  Switch(
                    value: _uninstalled,
                    onChanged: c.busy
                        ? null
                        : (v) => setState(() => _uninstalled = v),
                  ),
                ],
              ),
            ],
          ),
        ),
        CleanupRecommendation(
          key: const ValueKey('cleanup-orphans'),
          icon: Icons.apps_rounded,
          title: 'Unused packages',
          explanation:
              '${packages.length} packages no longer required by anything',
          bytes: part('orphans')['bytes'] as num?,
          error: part('orphans')['error'] as String?,
          locked: true,
          checkbox: packages.isEmpty
              ? null
              : _listCheckbox(_packages, packages, 'name'),
          details: CleanupItemList(
            items: packages,
            itemBuilder: (p) => CleanupItemRow(
              checked: _packages.contains(p['name']),
              onChanged: c.busy
                  ? null
                  : (v) => _pick(_packages, p['name'] as String, v),
              title: p['name'] as String,
              subtitle: p['version'] as String,
              bytes: p['bytes'] as num,
            ),
          ),
        ),
        CleanupRecommendation(
          key: const ValueKey('cleanup-large-files'),
          icon: Icons.description_outlined,
          title: 'Large files',
          explanation: 'Selected files move to the Trash',
          bytes: files.fold<num>(0, (s, f) => s + (f['bytes'] as num)),
          error: part('large_files')['error'] as String?,
          checkbox: files.isEmpty ? null : _listCheckbox(_files, files, 'path'),
          details: CleanupItemList(
            items: files,
            itemBuilder: (f) {
              final path = f['path'] as String;
              final folder = path.substring(0, path.lastIndexOf('/'));
              return CleanupItemRow(
                checked: _files.contains(path),
                onChanged: c.busy ? null : (v) => _pick(_files, path, v),
                title: path.split('/').last,
                subtitle: folder,
                date: StorageDate(
                  at: f['modified'] as int,
                  prefix: 'Modified ',
                  style: theme.textTheme.bodySmall,
                ),
                bytes: f['bytes'] as num,
                trailing: IconButton(
                  tooltip: 'Show in folder',
                  icon: const Icon(Icons.folder_open_outlined),
                  onPressed: c.busy
                      ? null
                      : () => c.change('storage.open', {'path': folder}),
                ),
              );
            },
          ),
        ),
      ];
      return Column(
        crossAxisAlignment: .stretch,
        children: [
          if (c.errorMessage case final error?)
            SettingsErrorCard(
              message: error,
              onRetry: c.busy ? null : c.reload,
            ),
          CleanupHero(
            state: c.cleanup,
            scanning: c.cleanup['scanning'] == true,
          ),
          const SettingsSectionTitle('Cleanup recommendations'),
          SettingsSurface(
            padding: .zero,
            child: Column(
              crossAxisAlignment: .stretch,
              children: [
                settingsRows(recommendations),
                const Divider(height: 1),
                Padding(
                  padding: const .symmetric(horizontal: 20, vertical: 12),
                  child: Row(
                    spacing: 16,
                    children: [
                      Expanded(
                        child: Text(
                          anySelected
                              ? '${formatBytes(selectedBytes)} selected'
                              : 'Select items to clean up',
                          style: theme.textTheme.bodyLarge,
                        ),
                      ),
                      if (c.busy)
                        const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      SettingsButton(
                        key: const ValueKey('cleanup-run'),
                        variant: .filled,
                        onPressed: c.busy || !anySelected ? null : _clean,
                        icon: const Icon(Icons.cleaning_services_outlined),
                        label: 'Clean up',
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SettingsSectionTitle('Automatic cleanup'),
          AutomaticCleanup(controller: c),
        ],
      );
    },
  );
}
