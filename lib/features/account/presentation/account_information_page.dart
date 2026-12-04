import 'package:material_ui/material_ui.dart';
import 'package:remya_client/settings_contract.dart';
import 'package:remya_ui/settings_ui.dart';

class AccountInformationPage extends StatelessWidget {
  const AccountInformationPage({super.key, required this.controller});

  final RemyaAccountController controller;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    children: [
      RemyaAvatarEditor(controller: controller),
      const SettingsSectionTitle('Local account'),
      SettingsSurface(
        padding: .zero,
        child: ListenableBuilder(
          listenable: controller,
          builder: (context, _) => SettingRow(
            id: accountUsernameSettingId,
            label: const Text('Username'),
            control: SelectableText(
              controller.value['username'] as String? ?? 'Unavailable',
            ),
          ),
        ),
      ),
    ],
  );
}
