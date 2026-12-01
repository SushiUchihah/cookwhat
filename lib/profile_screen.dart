import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:cookwhat/api.dart';
import 'package:cookwhat/session.dart';
import 'package:cookwhat/theme.dart';
import 'package:cookwhat/login_screen.dart';

/// Profile: who you are, edit your name, a kitchen tip of the day, logout.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fname = TextEditingController(text: '${currentUser?['fname'] ?? ''}');
  final _lname = TextEditingController(text: '${currentUser?['lname'] ?? ''}');
  bool _editing = false;
  bool _saving = false;
  Map? _tip; // from assets/data/tips.json

  @override
  void initState() {
    super.initState();
    _loadTip();
  }

  @override
  void dispose() {
    _fname.dispose();
    _lname.dispose();
    super.dispose();
  }

  /// Reads the local tips file that ships with the app (no internet needed).
  Future<void> _loadTip() async {
    final text = await rootBundle.loadString('assets/data/tips.json');
    final tips = json.decode(text) as List;
    // same tip all day, a new one tomorrow
    final day = DateTime.now().difference(DateTime(2026)).inDays;
    if (mounted) setState(() => _tip = tips[day % tips.length] as Map);
  }

  void _nextTip() async {
    final tips = json.decode(await rootBundle.loadString('assets/data/tips.json')) as List;
    if (mounted) setState(() => _tip = tips[Random().nextInt(tips.length)] as Map);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await api('PUT', '/users', body: {
        'fname': _fname.text.trim(),
        'lname': _lname.text.trim(),
        'avatar': currentUser?['avatar'] ?? '',
      });
      currentUser!['fname'] = _fname.text.trim();
      currentUser!['lname'] = _lname.text.trim();
      if (!mounted) return;
      setState(() => _editing = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile saved')));
    } on ApiError catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(e.status == 401 ? 'Please log out and log in again' : e.message)));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _logout() {
    logout();
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const LoginScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final name = '${currentUser?['fname'] ?? ''} ${currentUser?['lname'] ?? ''}'.trim();
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(children: [
        // ---- header ----
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
          decoration: BoxDecoration(
            gradient: AppColors.sunrise,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(children: [
            CircleAvatar(
              radius: 42,
              backgroundColor: Colors.white,
              child: Text(name.isEmpty ? '?' : name[0].toUpperCase(),
                  style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w900, color: AppColors.brown)),
            ),
            const SizedBox(height: 10),
            Text(name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            Text('${currentUser?['username'] ?? ''}'),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
              child: Text(isAdmin ? '🛡️ Admin' : '🍳 Student cook',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          ]),
        ),
        const SizedBox(height: 16),

        // ---- edit name ----
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: _editing ? _editForm() : _infoRows(),
          ),
        ),

        // ---- tip of the day (local file) ----
        if (_tip != null)
          Card(
            color: AppColors.butter,
            child: ListTile(
              contentPadding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
              leading: Text('${_tip!['emoji']}', style: const TextStyle(fontSize: 32)),
              title: const Text('Kitchen tip of the day',
                  style: TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text('${_tip!['tip']}', style: const TextStyle(height: 1.35)),
              trailing: IconButton(
                tooltip: 'Another tip',
                icon: const Icon(Icons.refresh),
                onPressed: _nextTip,
              ),
            ),
          ),
        const SizedBox(height: 16),

        // ---- logout ----
        SizedBox(
          width: double.infinity,
          height: 48,
          child: ElevatedButton.icon(
            onPressed: _logout,
            icon: const Icon(Icons.logout),
            label: const Text('Logout'),
          ),
        ),
      ]),
    );
  }

  Widget _infoRows() => Column(children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.badge_outlined),
          title: const Text('Name'),
          subtitle: Text('${currentUser?['fname'] ?? ''} ${currentUser?['lname'] ?? ''}'),
          trailing: TextButton.icon(
            onPressed: () => setState(() => _editing = true),
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: const Text('Edit'),
          ),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.person_outline),
          title: const Text('Username'),
          subtitle: Text('${currentUser?['username'] ?? ''}'),
        ),
      ]);

  Widget _editForm() => Form(
        key: _formKey,
        child: Column(children: [
          TextFormField(
            controller: _fname,
            decoration: const InputDecoration(labelText: 'First name'),
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Please enter your first name' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _lname,
            decoration: const InputDecoration(labelText: 'Last name'),
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Please enter your last name' : null,
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _saving ? null : () => setState(() => _editing = false),
                child: const Text('Cancel'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton(
                onPressed: _saving ? null : _save,
                child: Text(_saving ? 'Saving…' : 'Save'),
              ),
            ),
          ]),
        ]),
      );
}
