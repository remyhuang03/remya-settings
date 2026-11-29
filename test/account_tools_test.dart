import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_client/settings_contract.dart';
import 'package:remya_settings/features/passkeys/presentation/passkeys_page.dart';

class _PasskeysClient extends SettingsClient {
  final credentialRequests = <(String, String?)>[];
  bool failDelete = false;

  @override
  Future<Map<String, dynamic>> call(
    String method, [
    List<String> arguments = const [],
  ]) async => {
    'available': true,
    'devices': [
      {'id': 'test-key', 'name': 'Test key', 'supported': true},
    ],
  };

  @override
  Future<Map<String, dynamic>> passkeyCredentials({
    required String device,
    required String pin,
    String? deleteCredential,
  }) async {
    credentialRequests.add((device, deleteCredential));
    if (deleteCredential != null && failDelete) {
      throw StateError('Could not verify deletion.');
    }
    return {
      'credentials': [
        if (deleteCredential == null)
          {
            'id': 'credential-1',
            'rp_id': 'example.test',
            'user_name': 'tester',
          },
      ],
    };
  }
}

Future<void> _open(WidgetTester tester, Widget page) async {
  tester.view.physicalSize = const Size(1200, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: page)),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('deleting a passkey requires confirmation for the chosen key', (
    tester,
  ) async {
    final client = _PasskeysClient();
    await _open(tester, PasskeysPage(client: client));
    await _tap(tester, find.text('View passkeys'));
    final field = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextField),
    );
    expect(tester.widget<TextField>(field).obscureText, isTrue);
    await tester.enterText(field, '1234');
    await tester.pump();
    await _tap(tester, find.text('View'));
    expect(client.credentialRequests, [('test-key', null)]);
    expect(find.text('example.test'), findsOneWidget);

    await _tap(tester, find.text('Delete'));
    expect(find.text('Site: example.test'), findsOneWidget);
    expect(find.text('Account: tester'), findsOneWidget);
    await _tap(tester, find.text('Cancel'));
    expect(client.credentialRequests, [('test-key', null)]);

    client.failDelete = true;
    await _tap(tester, find.text('Delete'));
    await tester.enterText(field, '1234');
    await tester.pump();
    await _tap(
      tester,
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Delete'),
      ),
    );
    expect(find.textContaining('Could not verify deletion.'), findsOneWidget);
    expect(find.text('example.test'), findsNothing);

    client.failDelete = false;
    await _tap(tester, find.text('View passkeys'));
    await tester.enterText(field, '1234');
    await tester.pump();
    await _tap(tester, find.text('View'));
    await _tap(tester, find.text('Delete'));
    await tester.enterText(field, '1234');
    await tester.pump();
    await _tap(
      tester,
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Delete'),
      ),
    );
    expect(client.credentialRequests, [
      ('test-key', null),
      ('test-key', 'credential-1'),
      ('test-key', null),
      ('test-key', 'credential-1'),
    ]);
    expect(
      find.text('No discoverable passkeys on this security key.'),
      findsOneWidget,
    );
  });
}
