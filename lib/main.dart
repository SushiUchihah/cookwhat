import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:cookwhat/splash_screen.dart';
import 'package:cookwhat/theme.dart';

void main() {
  runApp(MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'CookWhat?',
    theme: buildTheme(),
    scrollBehavior: const MaterialScrollBehavior().copyWith(
      dragDevices: {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
      },
    ),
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
