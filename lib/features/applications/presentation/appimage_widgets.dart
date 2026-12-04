import 'package:material_ui/material_ui.dart';
import 'package:remya_client/remya_client.dart';

import '../application/appimages_controller.dart';
import 'application_icon.dart';
import 'application_metadata.dart';

class AppImageStatusLine extends StatelessWidget {
  const AppImageStatusLine({
    super.key,
    required this.icon,
    required this.text,
    this.error = false,
  });
  final IconData icon;
  final String text;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final color = error ? colors.error : colors.onSurfaceVariant;
    return Row(
      mainAxisSize: .min,
      crossAxisAlignment: .start,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodySmall!
                .copyWith(color: color),
          ),
        ),
      ],
    );
  }
}

/// Status always carries an icon and words: color alone would not explain it.
(IconData, String)? appImageStatus(AppImageEntry app) {
  if (app.available case final available?) {
    final installed = app.version;
    final version = available['version'];
    return (
      Icons.upgrade_rounded,
      version == null
          ? 'New build available'
          : installed == null
          ? 'Update to $version'
          : 'Update from $installed to $version',
    );
  }
  if (app.source == null) return (Icons.link_off_rounded, 'No update source');
  if (!app.updates) return (Icons.pause_circle_outline_rounded, 'Updates off');
  if (app.checked && app.error == null) {
    return (Icons.check_circle_outline_rounded, 'Up to date');
  }
  return null;
}

/// The icon, surrounded by progress while work runs.
class AppImageIcon extends StatelessWidget {
  const AppImageIcon({super.key, required this.app});
  final AppImageEntry app;

  @override
  Widget build(BuildContext context) {
    final job = app.job;
    final total = job?['total'] as int? ?? 0;
    final measured =
        total > 0 &&
        const {'downloading', 'comparing'}.contains(job?['status']);
    return SizedBox.square(
      dimension: 56,
      child: Stack(
        alignment: .center,
        children: [
          ApplicationIcon(icon: app.icon, size: 36),
          if (job != null)
            Positioned.fill(
              child: CircularProgressIndicator(
                key: ValueKey('appimage-progress-${app.id}'),
                value: measured
                    ? ((job['bytes'] as int) / total).clamp(0.0, 1.0)
                    : null,
                strokeWidth: 4,
                strokeCap: .round,
                backgroundColor: Theme.of(context)
                    .colorScheme
                    .surfaceContainerHighest,
                semanticsLabel: 'Updating ${app.name}',
              ),
            ),
        ],
      ),
    );
  }
}

class AppImageProgress extends StatelessWidget {
  const AppImageProgress({
    super.key,
    required this.job,
    required this.app,
    required this.controller,
  });
  final Map job;
  final AppImageEntry app;
  final AppImagesController controller;

  @override
  Widget build(BuildContext context) {
    final status = job['status'] as String;
    final bytes = job['bytes'] as int;
    final total = job['total'] as int;
    final speed = job['speed'] as int;
    final label = switch (status) {
      'queued' => 'Waiting…',
      'checking' => 'Checking for updates…',
      'comparing' =>
        'Comparing with the installed version: ${formatBytes(bytes)} of ${formatBytes(total)}',
      'downloading' =>
        'Downloading ${formatBytes(bytes)} of ${formatBytes(total)}'
            '${speed > 0 ? ' at ${formatBytes(speed)}/s' : ''}',
      'installing' => 'Installing…',
      _ => status,
    };
    return Row(
      children: [
        Expanded(
          child: Text(label, style: Theme.of(context).textTheme.bodySmall),
        ),
        const SizedBox(width: 8),
        IconButton(
          key: ValueKey('appimage-cancel-${app.id}'),
          tooltip: 'Cancel',
          onPressed: status == 'installing'
              ? null
              : () => controller.run(appImagesCancelSettingId, app.id),
          icon: const Icon(Icons.close_rounded),
        ),
      ],
    );
  }
}
