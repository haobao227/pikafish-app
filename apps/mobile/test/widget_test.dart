import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/app/pikafish_app.dart';

void main() {
  testWidgets('shows MVP landing text', (WidgetTester tester) async {
    await tester.pumpWidget(const PikafishApp());

    expect(find.text('Pikafish Analysis MVP'), findsOneWidget);
  });
}
