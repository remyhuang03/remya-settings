import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:remya_ui/settings_ui.dart';

import '../../applications/presentation/application_metadata.dart';
import '../application/storage_controller.dart';
import 'storage_drive_card.dart';
import 'storage_widgets.dart';

class StoragePage extends StatefulWidget {
  const StoragePage({
    super.key,
    required this.controller,
    required this.onPage,
  });
  final StorageController controller;
  final ValueChanged<String> onPage;
  @override
  State<StoragePage> createState() => _StoragePageState();
}

class _StoragePageState extends State<StoragePage> {
  @override
  void initState() {
    super.initState();
    widget.controller.reload();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final c = widget.controller;
      final s = c.storage;
      final drives = (s['drives'] as List?)?.cast<Map>();
      return Column(
        crossAxisAlignment: .stretch,
        children: [
          if (c.errorMessage case final error?)
            SettingsErrorCard(
              message: error,
              onRetry: c.busy ? null : c.reload,
            ),
          _UsageCard(controller: c, onPage: widget.onPage),
          const SizedBox(height: 12),
          _CleanupLink(
            bytes: s['reclaimable_bytes'] as num?,
            onTap: () => widget.onPage('cleanup'),
          ),
          const SettingsSectionTitle('Disks and volumes'),
          if (s['disks_error'] case final String error)
            SettingsErrorCard(
              message: error,
              onRetry: c.busy ? null : () => c.change('storage.scan', {}),
            ),
          if (drives == null)
            const LinearProgressIndicator()
          else if (drives.isEmpty && s['disks_error'] == null)
            const SettingsSurface(child: Text('No drives reported by UDisks2'))
          else
            for (final drive in drives) ...[
              StorageDriveCard(
                key: ValueKey(drive['id']),
                drive: drive,
                controller: c,
              ),
              const SizedBox(height: 12),
            ],
        ],
      );
    },
  );
}

class _UsageCard extends StatelessWidget {
  const _UsageCard({required this.controller, required this.onPage});
  final StorageController controller;
  final ValueChanged<String> onPage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = TextStyle(color: theme.colorScheme.onSurfaceVariant);
    final usage = controller.storage['usage'] as Map? ?? {};
    final volume = usage['volume'] as Map?;
    final scanning = usage['scanning'] == true;
    final palette = storageColors(theme.colorScheme);
    // Colors follow the stable category order so they do not jump after a rescan.
    final categories = (usage['categories'] as List? ?? []).cast<Map>();
    final colorOf = {
      for (var i = 0; i < categories.length; i++)
        categories[i]['id']: palette[i % palette.length],
    };
    final shown =
        categories.where((c) => (c['bytes'] as num) >= 1024 * 1024).toList()
          ..sort((a, b) => (b['bytes'] as num).compareTo(a['bytes'] as num));
    final total = volume?['total'] as num? ?? 0;
    final used = volume?['used'] as num? ?? 0;
    final free = volume?['free'] as num? ?? 0;
    final mount = volume?['mount_point'] as String?;

    VoidCallback? open(Map category) => category['id'] == 'system'
        ? () => onPage('installed')
        : category['path'] is String && !controller.busy
        ? () => controller.change('storage.open', {'path': category['path']})
        : null;

    return SettingsSurface(
      padding: const .all(24),
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          Row(
            spacing: 16,
            children: [
              const IconBadge(Icons.storage_rounded),
              Expanded(
                child: Column(
                  crossAxisAlignment: .start,
                  children: [
                    Text(
                      mount == null
                          ? 'Storage'
                          : mount == '/'
                          ? 'System drive'
                          : mount,
                      style: theme.textTheme.titleLarge,
                    ),
                    if (volume != null)
                      Text(
                        '${volume['device']} mounted at $mount',
                        style: muted,
                      ),
                  ],
                ),
              ),
              if (!scanning)
                TextButton.icon(
                  onPressed: controller.busy
                      ? null
                      : () => controller.change('storage.scan', {}),
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Scan again'),
                ),
            ],
          ),
          const SizedBox(height: 24),
          if (volume == null)
            const Text('Reading volume usage…')
          else ...[
            Row(
              crossAxisAlignment: .end,
              children: [
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: formatBytes(used),
                          style: theme.textTheme.headlineMedium,
                        ),
                        TextSpan(
                          text: '  used',
                          style: theme.textTheme.titleMedium?.merge(muted),
                        ),
                      ],
                    ),
                  ),
                ),
                Column(
                  crossAxisAlignment: .end,
                  children: [
                    Text(
                      '${formatBytes(free)} free',
                      style: theme.textTheme.titleMedium,
                    ),
                    Text(
                      'of ${formatBytes(total)}',
                      style: theme.textTheme.bodySmall?.merge(muted),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            UsageBar(
              height: 20,
              total: math.max(total, used),
              segments: [
                for (final c in shown) (c['bytes'] as num, colorOf[c['id']]!),
              ],
            ),
            const SizedBox(height: 12),
            LegendGrid(
              children: [
                for (final c in shown)
                  StorageLegend(
                    label: c['label'] as String,
                    bytes: c['bytes'] as num,
                    total: total,
                    color: colorOf[c['id']]!,
                    onTap: open(c),
                    tooltip: c['id'] == 'system'
                        ? 'Open Installed apps'
                        : c['path'] is String
                        ? 'Open ${c['path']}'
                        : null,
                  ),
                StorageLegend(
                  label: 'Free space',
                  bytes: free,
                  total: total,
                  color: theme.colorScheme.surfaceContainerHighest,
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          if (scanning) ...[
            const LinearProgressIndicator(),
            const SizedBox(height: 8),
            Text(
              'Scanning ${(usage['progress'] as Map?)?['files'] ?? 0} files',
              style: muted,
            ),
          ] else if (usage['scanned_at'] case final int at)
            StorageDate(
              at: at,
              prefix: 'Scanned ',
              style: theme.textTheme.bodySmall?.merge(muted),
            ),
          if ((usage['skipped'] as num? ?? 0) > 0)
            Text(
              '${usage['skipped']} unreadable entries were skipped',
              style: theme.textTheme.bodySmall?.merge(muted),
            ),
          if (total > 0 && free < total / 10) ...[
            const SizedBox(height: 16),
            _AlmostFull(onCleanup: () => onPage('cleanup')),
          ],
        ],
      ),
    );
  }
}

class _AlmostFull extends StatelessWidget {
  const _AlmostFull({required this.onCleanup});
  final VoidCallback onCleanup;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.errorContainer,
      borderRadius: .circular(16),
      child: Padding(
        padding: const .fromLTRB(16, 8, 8, 8),
        child: SettingsRowLayout(
          left: Row(
            mainAxisSize: .min,
            spacing: 12,
            children: [
              Icon(Icons.warning_amber_rounded, color: colors.onErrorContainer),
              Flexible(
                child: Text(
                  'Storage is almost full',
                  style: TextStyle(color: colors.onErrorContainer),
                ),
              ),
            ],
          ),
          right: TextButton(
            style: TextButton.styleFrom(
              foregroundColor: colors.onErrorContainer,
            ),
            onPressed: onCleanup,
            child: const Text('Free up space'),
          ),
        ),
      ),
    );
  }
}

class _CleanupLink extends StatelessWidget {
  const _CleanupLink({required this.bytes, required this.onTap});
  final num? bytes;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SettingsSurface(
      padding: .zero,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const .symmetric(horizontal: 20, vertical: 16),
          child: Row(
            spacing: 16,
            children: [
              Icon(
                Icons.cleaning_services_outlined,
                color: theme.colorScheme.primary,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: .start,
                  spacing: 4,
                  children: [
                    Text('Cleanup', style: theme.textTheme.bodyLarge),
                    Text(
                      bytes == null || bytes == 0
                          ? 'Free up space and clean up automatically'
                          : 'Up to ${formatBytes(bytes!)} can be freed',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}
