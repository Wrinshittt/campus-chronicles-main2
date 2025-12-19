import 'package:campus_chronicles/auth/auth_gate.dart';
import 'package:campus_chronicles/auth/auth_service.dart';
import 'package:campus_chronicles/components/modalshit.dart';
import 'package:campus_chronicles/views/admin/moderators_page.dart';
import 'package:campus_chronicles/views/community_page.dart';
import 'package:campus_chronicles/views/moderator/pending_community_posts.dart';
import 'package:campus_chronicles/views/moderator/reported_posts_page.dart';
import 'package:campus_chronicles/views/profile_view.dart';
import 'package:campus_chronicles/views/archive_news.dart';
import 'package:flutter/material.dart';

class AdminAppDrawer extends StatelessWidget {
  final bool isAdmin;
  final bool isModerator;

  const AdminAppDrawer({
    super.key,
    this.isAdmin = false,
    this.isModerator = false,
  });

  bool get _isPrivileged => isAdmin || isModerator;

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
                  'Moderator / Admin',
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
                  MaterialPageRoute(
                    builder: (_) => CommunityPage(
                      isAdmin: isAdmin,
                      isModerator: isModerator,
                    ),
                  ),
                );
              },
            ),
            if (_isPrivileged)
              ListTile(
                leading: const Icon(Icons.pending_actions_rounded),
                title: const Text('Pending Approvals'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const PendingCommunityPostsPage(),
                    ),
                  );
                },
              ),
            if (_isPrivileged)
              ListTile(
                leading: const Icon(Icons.flag_rounded),
                title: const Text('Reports'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ReportedPostsPage(
                        isAdmin: isAdmin,
                        isModerator: isModerator,
                      ),
                    ),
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
            if (isAdmin)
              ListTile(
                leading: const Icon(Icons.admin_panel_settings_rounded),
                title: const Text('Users'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const ModeratorsPage()),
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
