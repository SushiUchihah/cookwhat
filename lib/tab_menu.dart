import 'package:flutter/material.dart';
import 'package:cookwhat/session.dart';
import 'package:cookwhat/login_screen.dart';
import 'package:cookwhat/home_screen.dart';
import 'package:cookwhat/explore_screen.dart';
import 'package:cookwhat/admin/admin_screen.dart';
import 'package:cookwhat/favorites_screen.dart';

class TabMenu extends StatefulWidget {
  const TabMenu({super.key});
  @override
  State<TabMenu> createState() => _TabMenuState();
}

class _TabMenuState extends State<TabMenu> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final profile = Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.account_circle, size: 96),
          Text('${currentUser?['fname']} ${currentUser?['lname']}',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          if (isAdmin) const Text('Admin'),
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: () {
              logout();
              Navigator.pushReplacement(
                  context, MaterialPageRoute(builder: (_) => const LoginScreen()));
            },
            child: const Text('Logout'),
          ),
        ],
      ),
    );

    // The Admin tab only exists for admins (the server checks again on every request)
    final tabs = <(NavigationDestination, Widget)>[
      (const NavigationDestination(icon: Icon(Icons.home), label: 'Home'), const HomeScreen()),
      (const NavigationDestination(icon: Icon(Icons.explore), label: 'Explore'), const ExploreScreen()),
      (
        const NavigationDestination(icon: Icon(Icons.favorite), label: 'Favorites'),
        const FavoritesScreen()
      ),
      if (isAdmin)
        (
          const NavigationDestination(icon: Icon(Icons.admin_panel_settings), label: 'Admin'),
          const AdminScreen()
        ),
      (const NavigationDestination(icon: Icon(Icons.person), label: 'Profile'), profile),
    ];

    return Scaffold(
      appBar: AppBar(title: Text(isAdmin && tabs[_index].$1.label == 'Admin' ? 'Admin' : 'CookWhat?')),
      body: tabs[_index].$2,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [for (final t in tabs) t.$1],
      ),
    );
  }
}
