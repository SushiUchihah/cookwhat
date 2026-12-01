import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:cookwhat/config.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fname = TextEditingController();
  final _lname = TextEditingController();
  final _username = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;

  String? _required(String? v, String what) =>
      (v == null || v.trim().isEmpty) ? 'Please enter $what' : null;

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final res = await http
          .post(Uri.parse('$baseUrl/register'),
              headers: {'Content-Type': 'application/json'},
              body: json.encode({
                'fname': _fname.text.trim(),
                'lname': _lname.text.trim(),
                'username': _username.text.trim(),
                'password': _password.text,
              }))
          .timeout(const Duration(seconds: 15));
      final data = json.decode(res.body);
      if (!mounted) return;
      if (res.statusCode == 200 && data['status'] == 'ok') {
        messenger.showSnackBar(
            const SnackBar(content: Text('Account created. Please log in.')));
        Navigator.pop(context);
      } else {
        messenger.showSnackBar(
            SnackBar(content: Text(data['error'] ?? 'Register failed')));
      }
    } catch (e) {
      messenger.showSnackBar(
          const SnackBar(content: Text('Cannot reach the server')));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create account')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(children: [
            TextFormField(
              controller: _fname,
              decoration: const InputDecoration(
                  labelText: 'First name', border: OutlineInputBorder()),
              validator: (v) => _required(v, 'your first name'),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _lname,
              decoration: const InputDecoration(
                  labelText: 'Last name', border: OutlineInputBorder()),
              validator: (v) => _required(v, 'your last name'),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _username,
              decoration: const InputDecoration(
                  labelText: 'Username / Email', border: OutlineInputBorder()),
              validator: (v) => _required(v, 'a username'),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _password,
              obscureText: true,
              decoration: const InputDecoration(
                  labelText: 'Password (at least 6 characters)',
                  border: OutlineInputBorder()),
              validator: (v) => (v == null || v.length < 6)
                  ? 'Password must be at least 6 characters'
                  : null,
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: _loading ? null : _register,
                child: _loading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Register'),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}