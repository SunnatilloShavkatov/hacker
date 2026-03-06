import 'package:flutter_test/flutter_test.dart';
import 'package:hacker/main.dart';

void main() {
  testWidgets('home page renders key actions', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());

    expect(find.text('Permission Test'), findsOneWidget);
    expect(find.text('OPEN RIVE PAGE'), findsOneWidget);
    expect(find.text('OPEN SPEAKING PAGE'), findsOneWidget);
    expect(find.text('SMS PERMISSIONS'), findsOneWidget);
  });
}
