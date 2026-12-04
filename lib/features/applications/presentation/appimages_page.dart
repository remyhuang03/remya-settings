import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_client/remya_client.dart';
import 'package:remya_ui/remya_ui.dart';
import 'package:remya_ui/settings_ui.dart';

import '../application/appimages_controller.dart';
import 'appimage_details.dart';
import 'appimage_widgets.dart';

const _appImageTypes = XTypeGroup(
  label: 'AppImage',
  extensions: ['AppImage', 'appimage'],
);

Future<String?> _pickAppImage() async =>
    (await openFile(acceptedTypeGroups: [_appImageTypes]))?.path;

class AppImagesPage extends StatefulWidget {
  const AppImagesPage({
    super.key,
    required this.controller,
    this.pickFile = _pickAppImage,
  });
  final AppImagesController controller;
  final Future<String?> Function() pickFile;
  @override
  State<AppImagesPage> createState() => _AppImagesPageState();
}

class _AppImagesPageState extends State<AppImagesPage> {
  @override
  void initState() {
    super.initState();
    widget.controller.reload();
  }

  Future<void> _install() async {
    final path = await widget.pickFile();
    if (path != null) {
      await widget.controller.run(appImagesInstallSettingId, path);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final controller = widget.controller;
      final updates = controller.apps.where((a) => a.available != null);
      final others = controller.apps.where((a) => a.available == null);
      List<Widget> rows(Iterable<AppImageEntry> apps) => [
        for (final app in apps)
          _AppRow(
            key: ValueKey('appimage-row-${app.id}'),
            app: app,
            controller: controller,
          ),
      ];
      return Column(
        crossAxisAlignment: .stretch,
        children: [
          if (controller.errorMessage case final error?)
            SettingsErrorCard(message: error, actionLabel: null),
          SettingsSurface(
            padding: .zero,
            child: settingsRows([
              if (controller.apps.isNotEmpty)
                Padding(
                  padding: const .all(20),
                  child: _UpdateStatus(controller: controller),
                ),
              if (controller.githubCliAvailable &&
                  (controller.githubCli || controller.limitedUntil != null))
                SettingRow(
                  id: appImagesGithubCliSettingId,
                  label: const SettingLabel(
                    'Use GitHub CLI sign-in',
                    description: 'Checks releases through the account gh is signed in to, which has a much larger request limit than your network address.',
                  ),
                  control: Switch(
                    value: controller.githubCli,
                    onChanged: (value) =>
                        controller.run(appImagesGithubCliSettingId, '$value'),
                  ),
                ),
              ..._automaticRows(controller),
            ]),
          ),
          if (updates.isNotEmpty)
            SettingsGroup(title: 'Available updates', children: rows(updates)),
          SettingsGroup(
            title: 'Installed',
            trailing: TextButton.icon(
              key: const ValueKey('appimages-install'),
              onPressed: _install,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Install AppImage'),
            ),
            children: [
              for (final name in controller.installing)
                _InstallingRow(name: name),
              ...rows(others),
              if (others.isEmpty && controller.installing.isEmpty)
                Padding(
                  padding: const .all(20),
                  child: Text(
                    !controller.loaded
                        ? 'Reading AppImages…'
                        : updates.isEmpty
                        ? 'No AppImages installed yet. Installing keeps a copy in ${controller.directory} and adds it to the app launcher.'
                        : 'Every installed AppImage has an update.',
                  ),
                ),
            ],
          ),
        ],
      );
    },
  );
}

/// Kept above the applications, whose list can be long.
List<Widget> _automaticRows(AppImagesController controller) => [
  SettingRow(
    id: appImagesAutoCheckSettingId,
    label: const SettingLabel(
      'Check automatically',
      description: 'Looks for new releases once a day.',
    ),
    control: Switch(
      value: controller.autoCheck,
      onChanged: (value) =>
          controller.run(appImagesAutoCheckSettingId, '$value'),
    ),
  ),
  if (controller.autoCheck)
    SettingRow(
      id: appImagesAutoUpdateSettingId,
      label: const SettingLabel(
        'Install updates automatically',
        description: 'Running applications switch to the new version the next time they open.',
      ),
      control: Switch(
        value: controller.autoUpdate,
        onChanged: (value) =>
            controller.run(appImagesAutoUpdateSettingId, '$value'),
      ),
    ),
];

/// The state of the whole library, with the two actions that affect all of it.
class _UpdateStatus extends StatelessWidget {
  const _UpdateStatus({required this.controller});
  final AppImagesController controller;

  @override
  Widget build(BuildContext context) {
    final formats = RemyaFormats.of(context);
    final active = controller.apps.where((a) => a.job != null).length;
    final count = controller.updatable.length;
    final failed = controller.apps.where((a) => a.error != null).length;
    final until = controller.limitedUntil;
    String apps(int n) => n == 1 ? '1 application' : '$n applications';
    final (icon, title) = active > 0
        ? (Icons.sync_rounded, 'Working on ${apps(active)}…')
        : count > 0
        ? (
            Icons.system_update_alt_rounded,
            count == 1 ? '1 update available' : '$count updates available',
          )
        : until != null
        ? (Icons.hourglass_empty_rounded, 'Waiting for GitHub')
        : failed > 0
        ? (Icons.error_outline_rounded, 'Update failed for ${apps(failed)}')
        : controller.lastCheck > 0
        ? (Icons.check_circle_outline_rounded, 'No updates found')
        : (Icons.system_update_alt_rounded, 'Ready to check for updates');
    final last = DateTime.fromMillisecondsSinceEpoch(
      controller.lastCheck * 1000,
    );
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        SettingsRowLayout(
          left: Row(
            mainAxisSize: .min,
            children: [
              Icon(icon, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 16),
              Flexible(
                child: SettingLabel(
                  title,
                  description: controller.lastCheck == 0
                      ? 'Not checked yet'
                      : 'Last checked: ${formats.shortDate(last)} ${formats.time(last)}',
                ),
              ),
            ],
          ),
          right: Wrap(
            alignment: .end,
            spacing: 12,
            runSpacing: 12,
            children: [
              SettingsButton(
                key: const ValueKey('appimages-check'),
                onPressed: controller.busy
                    ? null
                    : () => controller.run(appImagesCheckSettingId, 'all'),
                icon: const Icon(Icons.refresh_rounded),
                label: 'Check for updates',
              ),
              if (count > 0)
                SettingsButton(
                  key: const ValueKey('appimages-update-all'),
                  variant: .filled,
                  onPressed: () =>
                      controller.run(appImagesUpdateSettingId, 'all'),
                  icon: const Icon(Icons.system_update_alt_rounded),
                  label: 'Update all',
                ),
            ],
          ),
        ),
        if (until != null) ...[
          const SizedBox(height: 12),
          AppImageStatusLine(
            icon: Icons.info_outline_rounded,
            text:
                'GitHub limits requests from ${controller.githubCli ? 'your account' : 'your network address'}. Some applications were not checked. You can check again after ${formats.time(until)}.',
          ),
        ],
      ],
    );
  }
}

class _InstallingRow extends StatelessWidget {
  const _InstallingRow({required this.name});
  final String name;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const .all(20),
    child: Column(
      crossAxisAlignment: .stretch,
      children: [
        Text('Installing $name…', style: Theme.of(context).textTheme.bodyLarge),
        const SizedBox(height: 8),
        const LinearProgressIndicator(),
      ],
    ),
  );
}

class _AppRow extends StatelessWidget {
  const _AppRow({super.key, required this.app, required this.controller});
  final AppImageEntry app;
  final AppImagesController controller;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final status = appImageStatus(app);
    return InkWell(
      key: ValueKey('appimage-${app.id}'),
      onTap: () => showAppImageDetails(context, app.id, controller),
      child: Padding(
        padding: const .symmetric(horizontal: 20, vertical: 12),
        child: Row(
          children: [
            AppImageIcon(app: app),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: .start,
                spacing: 4,
                children: [
                  Text(app.name, style: text.bodyLarge),
                  if (app.job case final job?)
                    AppImageProgress(job: job, app: app, controller: controller)
                  else ...[
                    Wrap(
                      spacing: 16,
                      runSpacing: 4,
                      children: [
                        if (app.version case final version?
                            when app.available == null)
                          Text('Version $version', style: text.bodySmall),
                        if (status != null)
                          AppImageStatusLine(icon: status.$1, text: status.$2),
                        if (!app.integrated)
                          const AppImageStatusLine(
                            icon: Icons.apps_outage_rounded,
                            text: 'Not in app launcher',
                          ),
                      ],
                    ),
                    if (app.error case final error?)
                      AppImageStatusLine(
                        icon: Icons.error_outline_rounded,
                        text: error,
                        error: true,
                      ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            if (app.available != null && app.job == null) ...[
              SettingsButton(
                key: ValueKey('appimage-update-${app.id}'),
                onPressed: () =>
                    controller.run(appImagesUpdateSettingId, app.id),
                label: 'Update',
              ),
              const SizedBox(width: 12),
            ],
            const Icon(Icons.chevron_right_rounded, size: 20),
          ],
        ),
      ),
    );
  }
}
