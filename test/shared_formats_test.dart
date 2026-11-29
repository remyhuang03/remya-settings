import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_client/remya_client.dart';
import 'package:remya_settings/features/storage/presentation/storage_widgets.dart';

import 'support/fixed_formats.dart';

void main() {
  testWidgets('dates and times follow the shared formats', (tester) async {
    final at = DateTime(2023, 11, 14, 18, 5);
    await tester.pumpWidget(
      MaterialApp(
        builder: await fixedFormats(
          const FormatsConfig(
            timeFormat: '24h',
            dateFormat: 'custom',
            datePattern: 'd MMM y',
          ),
        ),
        home: StorageDate(
          at: at.millisecondsSinceEpoch ~/ 1000,
          prefix: 'Scanned ',
        ),
      ),
    );
    expect(find.text('Scanned 14 Nov 2023 18:05'), findsOneWidget);
  });
}
