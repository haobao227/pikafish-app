import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/splash/presentation/splash_screen.dart';

void main() {
  testWidgets('shows loading copy before revealing the app', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SplashScreen(
          duration: Duration(milliseconds: 100),
          child: Text('主界面'),
        ),
      ),
    );

    expect(find.text('小鱼象棋'), findsOneWidget);
    expect(find.text('正在加载'), findsOneWidget);
    expect(find.text('主界面'), findsNothing);

    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();

    expect(find.text('主界面'), findsOneWidget);
    expect(find.text('小鱼象棋'), findsNothing);
    expect(find.text('正在加载'), findsNothing);
  });
}
