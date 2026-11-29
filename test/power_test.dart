import 'support/catalog.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_settings/features/power/presentation/power_page.dart';
import 'package:remya_settings/features/settings/domain/settings_catalog.dart';
import 'package:remya_client/settings_contract.dart';

final _catalog = SettingsCatalog.fromJson(readCatalog());

class _Client extends SettingsClient {
  final timeouts = <String, Object>{'screen': 600, 'sleep': 1200};

  @override
  Stream<SettingsChange> get changes => const Stream.empty();

  Map<String, dynamic> get _power => {
    'available': true,
    'conflict': false,
    'error': null,
    'saved': {'profile': 'balanced', 'timeouts': timeouts},
    'system': {
      'profile': 'balanced',
      'profiles': ['balanced'],
      'timeouts': timeouts,
    },
  };

  @override
  Future<Map<String, dynamic>> call(
    String method, [
    List<String> arguments = const [],
  ]) async {
    return switch (arguments.first) {
      'desktop' || 'power.wake-key' || 'power.wake-pointer' => {
        'options': {'power.wake-key': true, 'power.wake-pointer': false},
        'conflict': false,
      },
      keepAwakeSettingId => {'value': false},
      _ => _power,
    };
  }
}

Future<void> _pump(WidgetTester tester, _Client client) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1200, 2400);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: PowerPage(
            catalog: _catalog,
            page: _catalog.page('power'),
            client: client,
            onPage: (_) {},
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

void main() {
  testWidgets('the idle timeline shows screen off and sleep', (tester) async {
    await _pump(tester, _Client());
    expect(find.byKey(const ValueKey('idle-timeline')), findsOneWidget);
    expect(
      find.text(
        'After 10 min, the screen turns off. After 20 min, the computer sleeps.',
      ),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox());
  });
}
