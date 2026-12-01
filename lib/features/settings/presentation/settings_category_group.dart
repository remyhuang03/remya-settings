import 'package:material_ui/material_ui.dart';
import 'package:remya_ui/settings_ui.dart';

import '../domain/settings_catalog.dart';
import 'settings_widgets.dart';

enum SettingsCategoryGroup {
  connections(['network', 'devices'], .connections),
  personalization(['sound', 'appearance'], .personalization),
  system(['system', 'power', 'apps', 'remya-apps', 'ai', 'update'], .system),
  privacy(['accounts', 'privacy'], .privacy),
  preferences(['time', 'accessibility'], .preferences);

  const SettingsCategoryGroup(this.ids, this.category);
  final List<String> ids;
  final RemyaSettingsCategory category;

  String get title => category.title;

  List<SettingsCategory> categories(SettingsCatalog catalog) => [
    for (final id in ids)
      if (catalog.categories.any((category) => category.id == id))
        catalog.category(id),
  ];
}

class SettingsCategoryIcon extends StatelessWidget {
  const SettingsCategoryIcon({
    super.key,
    required this.category,
    this.size = 44,
  });
  final SettingsCategory category;
  final double size;

  @override
  Widget build(BuildContext context) {
    final group = SettingsCategoryGroup.values.firstWhere(
      (g) => g.ids.contains(category.id),
    );
    return RemyaSidebarIcon(
      categoryIcon(category.icon),
      size: size,
      category: group.category,
    );
  }
}

class CategoryPagePicker extends StatelessWidget {
  const CategoryPagePicker({
    super.key,
    required this.category,
    required this.pages,
    required this.selected,
    required this.onSelected,
  });

  final SettingsCategory category;
  final List<SettingsPageSpec> pages;
  final SettingsPageSpec selected;
  final ValueChanged<SettingsPageSpec> onSelected;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth < 600 && pages.length > 3) {
        return SettingsDropdown.options(
          key: ValueKey('page-picker-${category.id}'),
          label: '${category.title} pages',
          leadingIcon: Icon(pageIcon(selected, category)),
          selected: selected.id,
          fillWidth: true,
          options: [
            for (final page in pages)
              SettingsChoiceOption(
                value: page.id,
                label: page.title,
                leadingIcon: Icon(pageIcon(page, category)),
              ),
          ],
          onSelected: (id) =>
              onSelected(pages.firstWhere((page) => page.id == id)),
        );
      }
      return RemyaPageTabs(
        key: ValueKey('page-buttons-${category.id}'),
        tabs: [
          for (final page in pages)
            (id: page.id, title: page.title, icon: pageIcon(page, category)),
        ],
        selected: selected.id,
        onSelected: (id) =>
            onSelected(pages.firstWhere((page) => page.id == id)),
      );
    },
  );
}
