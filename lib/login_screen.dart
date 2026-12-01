import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:cookwhat/config.dart';
import 'package:cookwhat/session.dart';
import 'package:cookwhat/register_screen.dart';
import 'package:cookwhat/tab_menu.dart';
import 'package:cookwhat/theme.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;
  bool _hide = true;

  void _msg(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final res = await http
          .post(Uri.parse('$baseUrl/login'),
              headers: {'Content-Type': 'application/json'},
              body: json.encode({
                'username': _username.text.trim(),
                'password': _password.text,
              }))
          .timeout(const Duration(seconds: 15));
      final data = json.decode(res.body);
      if (!mounted) return;
      if (res.statusCode == 200 && data['status'] == 'ok') {
        currentUser = Map<String, dynamic>.from(data['user']);
        authToken = data['token'];
        Navigator.pushReplacement(
            context, MaterialPageRoute(builder: (_) => const TabMenu()));
      } else {
        _msg(data['message'] ?? 'Login failed');
      }
    } catch (e) {
      if (mounted) _msg('Cannot reach the server');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _formKey,
              child: Column(children: [
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: const BoxDecoration(
                    gradient: AppColors.sunrise,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(color: Color(0x40F59E0B), blurRadius: 20, offset: Offset(0, 8)),
                    ],
                  ),
                  child: const Text('🍳', style: TextStyle(fontSize: 52)),
                ),
                const SizedBox(height: 14),
                const Text('CookWhat?',
                    style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900, letterSpacing: -0.5)),
                const SizedBox(height: 4),
                const Text('Easy meals from what you already have'),
                const SizedBox(height: 28),
                TextFormField(
                  controller: _username,
                  decoration: const InputDecoration(
                      labelText: 'Username / Email',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.person)),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Please enter your username'
                      : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _password,
                  obscureText: _hide,
                  decoration: InputDecoration(
                    labelText: 'Password',
                    border: const OutlineInputBorder(),
                    prefixIcon: const Icon(Icons.lock),
                    suffixIcon: IconButton(
                      icon: Icon(
                          _hide ? Icons.visibility : Icons.visibility_off),
                      onPressed: () => setState(() => _hide = !_hide),
                    ),
                  ),
                  validator: (v) => (v == null || v.isEmpty)
                      ? 'Please enter your password'
                      : null,
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: _loading ? null : _login,
                    child: _loading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('Login'),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const RegisterScreen())),
                  child: const Text("Don't have an account? Register"),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}