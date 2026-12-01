import 'package:flutter/material.dart';
import 'package:cookwhat/splash_screen.dart';
import 'package:cookwhat/theme.dart';

void main() {
  runApp(MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'CookWhat?',
    theme: buildTheme(), // warm yellow / amber theme, see theme.dart
    home: const SplashScreen(),
  ));
}
