import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cookwhat/login_screen.dart';
import 'package:cookwhat/theme.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Timer(const Duration(seconds: 2), () {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const LoginScreen()));
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.sunrise),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(26),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: Color(0x40B45309), blurRadius: 24, offset: Offset(0, 10))],
                ),
                child: const Text('🍳', style: TextStyle(fontSize: 64)),
              ),
              const SizedBox(height: 22),
              const Text('CookWhat?',
                  style: TextStyle(
                      fontSize: 40, fontWeight: FontWeight.w900, color: AppColors.brown, letterSpacing: -0.5)),
              const SizedBox(height: 6),
              const Text('Easy meals from what you already have',
                  style: TextStyle(fontSize: 16, color: AppColors.brown, fontWeight: FontWeight.w500)),
            ],
          ),
        ),
      ),
    );
  }
}