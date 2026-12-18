import 'package:flutter_test/flutter_test.dart';

import 'package:peduliwarga/main.dart';

void main() {
  testWidgets('shows splash and opens the login page',
      (WidgetTester tester) async {
    await tester.pumpWidget(PeduliWargaApp(loadToken: () async => null));
    await tester.pumpAndSettle();

    expect(find.text('PeduliWarga'), findsOneWidget);
    await tester.tap(find.text('Mulai Sekarang'));
    await tester.pumpAndSettle();

    expect(find.text('Masuk ke akun'), findsOneWidget);
  });
}
