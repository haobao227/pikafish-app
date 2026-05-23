import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/app/pikafish_app.dart';

void main() {
  testWidgets('shows analysis screen prototype', (WidgetTester tester) async {
    await tester.pumpWidget(const PikafishApp());

    expect(find.text('Pikafish'), findsOneWidget);
    expect(find.text('\u{8F66}'), findsWidgets);
    expect(find.text('深度'), findsOneWidget);
    expect(find.text('炮二平五'), findsOneWidget);
  });
}
