import 'package:material_ui/material_ui.dart';
import 'package:remya_ui/settings_ui.dart';

const repositoryUrl = 'https://github.com/remyhuang03/remya-settings';

class AboutPage extends StatelessWidget {
  const AboutPage({super.key, required this.onLicenses, this.version});
  final VoidCallback onLicenses;
  final Future<String?>? version;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    children: [
      FutureBuilder(
        future: version,
        builder: (context, snapshot) => RemyaAboutHeader(
          icon: Image.asset(
            'assets/icons/app_icon.png',
            semanticLabel: "Remy'a Settings application icon",
          ),
          name: "Remy'a Settings",
          version: snapshot.data,
        ),
      ),
      RemyaAboutLinks(repository: repositoryUrl, onLicenses: onLicenses),
    ],
  );
}
