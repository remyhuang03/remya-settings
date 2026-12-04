import 'dart:convert';
import 'dart:io';

import 'package:dbus/dbus.dart';
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_client/remya_client.dart';
import 'package:remya_ui/settings_ui.dart';

(FileSystemEntityType, int, int, DateTime, DateTime) _destinationVersion(
  FileStat stat,
) => (stat.type, stat.mode, stat.size, stat.modified, stat.changed);

class BackupPage extends StatefulWidget {
  const BackupPage({super.key, required this.client});

  final SettingsClient client;

  @override
  State<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends State<BackupPage> {
  bool _busy = false;
  String? _notice;
  String? _error;

  Future<void> _run(Future<String?> Function() action) async {
    setState(() {
      _busy = true;
      _notice = null;
      _error = null;
    });
    try {
      final notice = await action();
      if (mounted) setState(() => _notice = notice);
    } catch (error) {
      final message = switch (error) {
        DBusMethodResponseException() =>
          error.response.values.firstOrNull?.toNative()?.toString() ?? '$error',
        FormatException() => error.message,
        _ => '$error',
      };
      if (mounted) setState(() => _error = message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String?> _export() async {
    final location = await getSaveLocation(
      suggestedName: 'remya-theme-backup.json',
      confirmButtonText: 'Export',
      canCreateDirectories: true,
    );
    if (!mounted || location == null) return null;
    final destination = File(location.path);
    final type = await FileSystemEntity.type(location.path, followLinks: false);
    final original = type == FileSystemEntityType.file
        ? _destinationVersion(await destination.stat())
        : null;
    if (!mounted) return null;
    if (original?.$1 == FileSystemEntityType.file) {
      final replace = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Replace existing file?'),
          content: Text('${destination.uri.pathSegments.last} already exists.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            SettingsButton(
              label: 'Replace',
              variant: .destructive,
              onPressed: () => Navigator.pop(context, true),
            ),
          ],
        ),
      );
      if (!mounted || replace != true) return null;
    } else if (type != FileSystemEntityType.notFound) {
      throw const FormatException('Choose a regular file for the backup.');
    }
    final theme = await widget.client.call('Get', [themeBackupExportSettingId]);
    if (!mounted) return null;
    final temporary = await destination.parent.createTemp('.remya-theme-');
    try {
      final file = File('${temporary.path}/backup.json');
      final json = const JsonEncoder.withIndent('  ').convert(theme);
      await file.writeAsString('$json\n', flush: true);
      if (original == null) {
        // Dart's rename replaces a file that appeared while the backup was staged.
        final result = await Process.run('mv', [
          '--no-clobber',
          '--no-target-directory',
          '--',
          file.path,
          destination.path,
        ]);
        if (await file.exists() &&
            await FileSystemEntity.type(destination.path, followLinks: false) !=
                FileSystemEntityType.notFound) {
          throw const FormatException(
            'A file appeared at that location. Export again to review it.',
          );
        }
        if (result.exitCode != 0 || await file.exists()) {
          throw FileSystemException(
            'Could not export the theme backup. ${result.stderr}'.trim(),
            destination.path,
          );
        }
      } else {
        if (FileSystemEntity.typeSync(destination.path, followLinks: false) !=
                FileSystemEntityType.file ||
            _destinationVersion(destination.statSync()) != original) {
          throw const FormatException(
            'The destination changed. Export again to review it.',
          );
        }
        file.renameSync(destination.path);
      }
    } finally {
      await temporary.delete(recursive: true);
    }
    return 'Theme backup exported.';
  }

  Future<String?> _restore() async {
    final file = await openFile(confirmButtonText: 'Review');
    if (!mounted || file == null) return null;
    if (await FileSystemEntity.type(file.path) != FileSystemEntityType.file) {
      throw const FormatException('Choose a regular theme backup file.');
    }
    final contents = await readThemeBackup(file.openRead());
    if (!mounted) return null;
    final review = await widget.client.call('PreviewThemeBackup', [contents]);
    if (!mounted) return null;
    final current = ThemeConfig.fromMap(
      review['current'] as Map<String, dynamic>,
    );
    final backup = ThemeConfig.fromMap(
      review['backup'] as Map<String, dynamic>,
    );
    final changes = [
      ('Material style variant', current.styleVariant, backup.styleVariant),
      ('Theme mode', current.mode, backup.mode),
      ('Contrast', current.contrast.name, backup.contrast.name),
    ].where((change) => change.$2 != change.$3).toList();
    if (changes.isEmpty) return 'The backup matches your current theme.';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => _RestoreReview(changes: changes),
    );
    if (!mounted || confirmed != true) return null;
    await widget.client.call('Set', [
      themeBackupRestoreSettingId,
      jsonEncode(review),
    ]);
    return 'Theme restored.';
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    spacing: 12,
    children: [
      const Text(
        'Back up the Material style variant, theme mode and contrast shared by Remya apps.',
      ),
      if (_error case final error?)
        SettingsErrorCard(message: error, actionLabel: null),
      if (_notice case final notice?)
        Semantics(liveRegion: true, child: Text(notice)),
      if (_busy) const LinearProgressIndicator(),
      SettingsSurface(
        padding: .zero,
        child: settingsRows([
          SettingRow(
            id: themeBackupExportSettingId,
            label: const SettingLabel('Export a theme backup'),
            control: SettingsButton(
              label: 'Export',
              icon: const Icon(Icons.save_alt_rounded),
              onPressed: _busy ? null : () => _run(_export),
            ),
          ),
          SettingRow(
            id: themeBackupRestoreSettingId,
            label: const SettingLabel(
              'Restore a theme backup',
              description: 'Review changes before applying them.',
            ),
            control: SettingsButton(
              label: 'Choose file',
              icon: const Icon(Icons.file_open_rounded),
              onPressed: _busy ? null : () => _run(_restore),
            ),
          ),
        ]),
      ),
    ],
  );
}

class _RestoreReview extends StatelessWidget {
  const _RestoreReview({required this.changes});

  final List<(String, String, String)> changes;

  String _label(String value) =>
      value[0].toUpperCase() + value.substring(1).replaceAll('_', ' ');

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Review theme restore'),
    scrollable: true,
    content: SizedBox(
      width: 360,
      child: Column(
        crossAxisAlignment: .stretch,
        mainAxisSize: .min,
        spacing: 16,
        children: [
          for (final (setting, current, backup) in changes)
            Column(
              crossAxisAlignment: .stretch,
              spacing: 6,
              children: [
                Text(setting, style: Theme.of(context).textTheme.titleSmall),
                Wrap(
                  spacing: 20,
                  runSpacing: 6,
                  children: [
                    Text('Current  ${_label(current)}'),
                    Text('Backup  ${_label(backup)}'),
                  ],
                ),
              ],
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      SettingsButton(
        label: 'Restore theme',
        variant: .filled,
        onPressed: () => Navigator.pop(context, true),
      ),
    ],
  );
}
