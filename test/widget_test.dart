import 'package:flutter_test/flutter_test.dart';

import 'package:moon_ant_school/main.dart';

void main() {
  testWidgets('App boots to splash then lands on login', (WidgetTester tester) async {
    await tester.pumpWidget(const MoonAntApp());
    await tester.pump();

    expect(find.text('Moon Ant'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1300));
    await tester.pumpAndSettle();

    expect(find.text('Login'), findsOneWidget);
  });
}
