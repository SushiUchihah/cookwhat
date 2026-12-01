import 'package:flutter/material.dart';
import 'package:cookwhat/splash_screen.dart';
import 'package:cookwhat/theme.dart';

void main() {
  runApp(MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'CookWhat?',
    theme: buildTheme(), // warm yellow / amber theme, see theme.dart
    // On wide screens (laptop browser) show the app as a phone-width column in the middle.
    // On phones nothing changes.
    builder: (context, child) => ColoredBox(
      color: const Color(0xFFFFE9B0),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Material(elevation: 6, child: child),
        ),
      ),
    ),
    home: const SplashScreen(),
  ));
}
