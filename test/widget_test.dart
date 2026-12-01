import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cookwhat/splash_screen.dart';

void main() {
  testWidgets('Splash screen shows app name', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SplashScreen()));
    expect(find.text('CookWhat?'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3)); // let the 2s timer finish
  });
}