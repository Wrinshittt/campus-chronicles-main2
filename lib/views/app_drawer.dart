import 'package:campus_chronicles/auth/auth_gate.dart';
import 'package:campus_chronicles/auth/auth_service.dart';
import 'package:campus_chronicles/components/modalshit.dart';
import 'package:campus_chronicles/views/community_page.dart';
import 'package:campus_chronicles/views/profile_view.dart';
import 'package:campus_chronicles/views/archive_news.dart';
import 'package:flutter/material.dart';

class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = AuthService();

    return Drawer(
      child: SafeArea(
        child: ListView(
          children: [
            DrawerHeader(
              decoration: BoxDecoration(color: Colors.red[800]),
              child: const Align(
                alignment: Alignment.bottomLeft,
                child: Text(
                  'Campus Chronicles',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.home_rounded),
              title: const Text('Home'),
              onTap: () {
                Navigator.pop(context);
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (_) => const AuthGate()),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.people_alt_rounded),
              title: const Text('Community'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const CommunityPage()),
                );
              },
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.person_rounded),
              title: const Text('Profile'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ProfileView()),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.archive_rounded),
              title: const Text('Archive'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ArchiveScreen()),
                );
              },
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.logout_rounded),
              title: const Text('Logout'),
              onTap: () async {
                // 1) Ask first while context is still valid
                final confirm = await CrudModals.confirm(
                  context,
                  title: 'Log out?',
                  message: 'Are you sure you want to log out of your account?',
                  confirmText: 'Logout',
                  cancelText: 'Cancel',
                  destructive: true,
                );

                if (!confirm) return;

                // 2) Close drawer AFTER confirm
                Navigator.pop(context);

                // 3) Sign out
                await auth.signOut();

                // 4) Optional but recommended: force back to AuthGate
                if (context.mounted) {
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(builder: (_) => const AuthGate()),
                    (route) => false,
                  );
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}
