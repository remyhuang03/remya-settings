import 'package:material_ui/material_ui.dart';
import 'package:remya_ui/settings_ui.dart';

import '../../applications/presentation/application_metadata.dart';
import '../application/storage_controller.dart';
import 'storage_widgets.dart';

/// Automatic cleanup policy rows and the last run.
class AutomaticCleanup extends StatelessWidget {
  const AutomaticCleanup({super.key, required this.controller});
  final StorageController controller;

  Widget _choice(
    BuildContext context,
    String id,
    String label,
    Object? value,
    Map<Object, String> options,
  ) => SettingRow(
    id: id,
    label: Text(label, style: Theme.of(context).textTheme.bodyLarge),
    control: SettingsChoice<Object>(
      key: ValueKey('$id-$value'),
      label: label,
      selected: value,
      choices: options,
      width: 232,
      onSelected: controller.policyWritable
          ? (v) => controller.change(id, v)
          : null,
    ),
  );

  Map<Object, String> _days(List<int> values) => {
    for (final d in values)
      d: switch (d) {
        0 => 'Never',
        1 => 'After 1 day',
        _ => 'After $d days',
      },
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = controller;
    final a = c.cleanup['automatic'] as Map?;
    if (a == null) {
      return const SettingsSurface(child: Text('Reading cleanup preferences…'));
    }
    final enabled = a['enabled'] == true;
    final last = c.cleanup['last_run'] as Map?;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final lastRun = last == null
        ? <Widget>[Text('Not run yet', style: muted)]
        : [
            StorageDate(
              at: last['at'] as int,
              prefix: 'Last run ',
              style: muted,
            ),
            Text(
              'Freed ${formatBytes(last['freed_bytes'] as num)}',
              style: muted,
            ),
            if (last['error'] case final String error)
              Text(
                error,
                style: muted?.copyWith(color: theme.colorScheme.error),
              ),
          ];
    return SettingsSurface(
      padding: .zero,
      child: settingsRows([
        SettingRow(
          id: 'cleanup.auto',
          label: Column(
            crossAxisAlignment: .start,
            spacing: 4,
            children: [
              Text('Clean up automatically', style: theme.textTheme.bodyLarge),
              Text(
                'Remove old files from the Trash, caches and Downloads. Packages are never removed automatically.',
                style: muted,
              ),
            ],
          ),
          control: Switch(
            value: enabled,
            onChanged: c.policyWritable
                ? (v) => c.change('cleanup.auto', v)
                : null,
          ),
        ),
        if (enabled) ...[
          _choice(context, 'cleanup.auto-frequency', 'Run', a['frequency'], {
            'low-space': 'When space is low',
            'daily': 'Every day',
            'weekly': 'Every week',
            'monthly': 'Every month',
          }),
          _choice(
            context,
            'cleanup.auto-trash',
            'Delete files in the Trash',
            a['trash_days'],
            _days([0, 1, 14, 30, 60]),
          ),
          _choice(
            context,
            'cleanup.auto-cache',
            'Delete unused cached files',
            a['cache_days'],
            _days([0, 30, 60, 90]),
          ),
          _choice(
            context,
            'cleanup.auto-downloads',
            'Move unused downloads to the Trash',
            a['downloads_days'],
            _days([0, 30, 60, 90]),
          ),
          SettingRow(
            id: 'cleanup.run-now',
            label: Column(
              crossAxisAlignment: .start,
              spacing: 2,
              children: [
                Text('Run cleanup now', style: theme.textTheme.bodyLarge),
                ...lastRun,
              ],
            ),
            control: SettingsButton(
              onPressed: c.policyWritable
                  ? () => c.change('cleanup.run-now', {})
                  : null,
              icon: const Icon(Icons.play_arrow_rounded),
              label: 'Run now',
            ),
          ),
        ] else if (last != null)
          SettingRow(
            id: 'cleanup.last-run',
            label: Column(
              crossAxisAlignment: .start,
              spacing: 2,
              children: [
                Text(
                  'Last automatic cleanup',
                  style: theme.textTheme.bodyLarge,
                ),
                ...lastRun,
              ],
            ),
          ),
      ]),
    );
  }
}
