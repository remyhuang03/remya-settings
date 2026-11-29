import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_ui/settings_ui.dart';

import '../../applications/presentation/application_metadata.dart';
import 'storage_widgets.dart';

/// Donut of the reclaimable space per cleanup category.
class CleanupHero extends StatelessWidget {
  const CleanupHero({super.key, required this.state, required this.scanning});
  final Map state;
  final bool scanning;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = storageColors(theme.colorScheme);
    final total = state['reclaimable_bytes'] as num? ?? 0;
    final entries = <(String, num, Color)>[
      ('Cached files', state['cache']?['bytes'] as num? ?? 0, palette[1]),
      ('Unused packages', state['orphans']?['bytes'] as num? ?? 0, palette[2]),
      (
        'Package cache',
        state['package_cache']?['candidates']?['2'] as num? ?? 0,
        palette[0],
      ),
      ('Trash', state['trash']?['bytes'] as num? ?? 0, palette[3]),
    ].where((e) => e.$2 > 0).toList();
    final donut = SizedBox.square(
      dimension: 168,
      child: Stack(
        alignment: .center,
        children: [
          PieChart(
            PieChartData(
              startDegreeOffset: -90,
              centerSpaceRadius: 58,
              sectionsSpace: 2,
              sections: [
                if (entries.isEmpty)
                  PieChartSectionData(
                    value: 1,
                    color: theme.colorScheme.surfaceContainerHighest,
                    showTitle: false,
                    radius: 22,
                  ),
                for (final (_, bytes, color) in entries)
                  PieChartSectionData(
                    value: bytes.toDouble(),
                    color: color,
                    showTitle: false,
                    radius: 22,
                  ),
              ],
            ),
          ),
          Column(
            mainAxisSize: .min,
            children: [
              Text(formatBytes(total), style: theme.textTheme.titleLarge),
              Text(
                'can be freed',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ],
      ),
    );
    final text = Column(
      crossAxisAlignment: .stretch,
      children: [
        Text('Free up space', style: theme.textTheme.titleLarge),
        const SizedBox(height: 4),
        Text(
          scanning ? 'Measuring your files…' : 'Choose what to remove below. Package cleanup asks for administrator authorization.',
          style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        for (final (label, bytes, color) in entries)
          StorageLegend(label: label, bytes: bytes, color: color, total: total),
      ],
    );
    return SettingsSurface(
      padding: const .all(24),
      child: LayoutBuilder(
        builder: (_, constraints) => constraints.maxWidth < 560
            ? Column(spacing: 16, children: [donut, text])
            : Row(
                spacing: 32,
                children: [
                  donut,
                  Expanded(child: text),
                ],
              ),
      ),
    );
  }
}
