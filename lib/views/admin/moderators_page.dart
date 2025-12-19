import 'package:campus_chronicles/components/modalshit.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter/material.dart';

class ModeratorsPage extends StatefulWidget {
  const ModeratorsPage({super.key});

  @override
  State<ModeratorsPage> createState() => _ModeratorsPageState();
}

class _ModeratorsPageState extends State<ModeratorsPage>
    with SingleTickerProviderStateMixin {
  final _firestore = FirebaseFirestore.instance;
  final _auth = fb.FirebaseAuth.instance;

  // Theme (matches your app)
  static const Color _pageBg = Color(0xFFF6F7FB);
  static const Color _accent = Color(0xFFB71C1C);
  static const Color _border = Color(0xFFE7E7EF);
  static const Color _textPrimary = Color(0xFF111827);
  static const Color _textMuted = Color(0xFF6B7280);

  late final TabController _tabController;
  final TextEditingController _searchCtrl = TextEditingController();
  String _search = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _searchCtrl.addListener(() {
      setState(() => _search = _searchCtrl.text.trim().toLowerCase());
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<bool> _isAdmin() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return false;

    final doc = await _firestore.collection('users').doc(uid).get();
    final role = (doc.data()?['role'] ?? '').toString().trim().toLowerCase();
    return role == 'admin';
  }

  // ✅ One stream so we don't miss docs without is_banned
  Stream<QuerySnapshot<Map<String, dynamic>>> _allUsersStream() {
    return _firestore.collection('users').snapshots();
  }

  // ---------- Helpers ----------
  String _fullName(Map<String, dynamic> data) {
    final first =
        (data['first_name'] ?? data['firstname'] ?? '').toString().trim();
    final last =
        (data['last_name'] ?? data['lastname'] ?? '').toString().trim();
    final name = '$first $last'.trim();
    return name.isEmpty ? 'User' : name;
  }

  // ✅ Email must exist in Firestore to show for all users
  // (Client cannot read other users' Auth emails without Admin SDK)
  String _email(Map<String, dynamic> data) {
    final candidates = [
      data['email'],
      data['user_email'],
      data['email_address'],
    ];
    for (final c in candidates) {
      final s = (c ?? '').toString().trim();
      if (s.isNotEmpty) return s;
    }
    return '';
  }

  String _avatarUrl(Map<String, dynamic> data) {
    final candidates = [
      data['avatar_url'],
      data['photo_url'],
      data['photoUrl'],
      data['avatar'],
      data['avatarUrl'],
    ];
    for (final c in candidates) {
      final s = (c ?? '').toString().trim();
      if (s.isNotEmpty) return s;
    }
    return '';
  }

  String _role(Map<String, dynamic> data) {
    return (data['role'] ?? 'user').toString().trim().toLowerCase();
  }

  bool _matchesSearch(Map<String, dynamic> data) {
    if (_search.isEmpty) return true;
    final name = _fullName(data).toLowerCase();
    final email = _email(data).toLowerCase();
    return name.contains(_search) || email.contains(_search);
  }

  DateTime? _bannedUntil(Map<String, dynamic> data) {
    final raw = data['banned_until'];
    if (raw is Timestamp) return raw.toDate();
    return null;
  }

  bool _isBanned(Map<String, dynamic> data) {
    final isBannedFlag = (data['is_banned'] == true);
    if (!isBannedFlag) return false;

    // If temporary ban already expired, treat as not banned
    final until = _bannedUntil(data);
    if (until != null && until.isBefore(DateTime.now())) return false;

    return true;
  }

  String _banLabel(Map<String, dynamic> data) {
    final until = _bannedUntil(data);
    if (until == null) return 'Permanent';
    return 'Until ${until.toLocal().toString().substring(0, 16)}';
  }

  // ---------- Actions ----------
  Future<void> _promoteToModerator(String uid) async {
    final ok = await CrudModals.confirm(
      context,
      title: 'Promote to moderator?',
      message: 'This user will gain moderator permissions.',
      confirmText: 'Promote',
      cancelText: 'Cancel',
      destructive: false,
    );
    if (!ok) return;

    try {
      await _firestore.collection('users').doc(uid).update({
        'role': 'moderator',
        'updated_at': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;
      await CrudModals.success(
        context,
        title: 'Updated',
        message: 'User is now a moderator.',
        buttonText: 'Okay',
      );
    } catch (e) {
      if (!mounted) return;
      await CrudModals.error(
        context,
        title: 'Failed',
        message: '$e',
        buttonText: 'Okay',
      );
    }
  }

  Future<void> _demoteToUser(String uid) async {
    final ok = await CrudModals.confirm(
      context,
      title: 'Demote moderator?',
      message: 'This will change the role back to user.',
      confirmText: 'Demote',
      cancelText: 'Cancel',
      destructive: true,
    );
    if (!ok) return;

    try {
      await _firestore.collection('users').doc(uid).update({
        'role': 'user',
        'updated_at': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;
      await CrudModals.success(
        context,
        title: 'Updated',
        message: 'Moderator is now a user.',
        buttonText: 'Okay',
      );
    } catch (e) {
      if (!mounted) return;
      await CrudModals.error(
        context,
        title: 'Failed',
        message: '$e',
        buttonText: 'Okay',
      );
    }
  }

  Future<void> _banUser({
    required String uid,
    required String name,
    required String role,
  }) async {
    final result = await showModalBottomSheet<_BanChoice>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: const [
                  Icon(Icons.warning_amber_rounded, color: _accent),
                  SizedBox(width: 8),
                  Text(
                    'Ban duration',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _banTile(ctx, label: '1 day', choice: _BanChoice.days1),
              _banTile(ctx, label: '7 days', choice: _BanChoice.days7),
              _banTile(ctx, label: '30 days', choice: _BanChoice.days30),
              _banTile(ctx, label: 'Permanent', choice: _BanChoice.permanent),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(ctx, null),
                  child: const Text('Cancel'),
                ),
              ),
            ],
          ),
        );
      },
    );

    if (result == null) return;

    final ok = await CrudModals.confirm(
      context,
      title: 'Ban $name?',
      message:
          'This will move the account to Banned. (${role.toUpperCase()})\n\nYou can unban later.',
      confirmText: 'Ban',
      cancelText: 'Cancel',
      destructive: true,
    );
    if (!ok) return;

    Timestamp? bannedUntil;
    final now = DateTime.now();

    switch (result) {
      case _BanChoice.days1:
        bannedUntil = Timestamp.fromDate(now.add(const Duration(days: 1)));
        break;
      case _BanChoice.days7:
        bannedUntil = Timestamp.fromDate(now.add(const Duration(days: 7)));
        break;
      case _BanChoice.days30:
        bannedUntil = Timestamp.fromDate(now.add(const Duration(days: 30)));
        break;
      case _BanChoice.permanent:
        bannedUntil = null;
        break;
    }

    try {
      await _firestore.collection('users').doc(uid).update({
        'is_banned': true,
        'banned_at': FieldValue.serverTimestamp(),
        'banned_until': bannedUntil,
        'updated_at': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;
      await CrudModals.success(
        context,
        title: 'Banned',
        message: 'Account moved to Banned list.',
        buttonText: 'Okay',
      );
    } catch (e) {
      if (!mounted) return;
      await CrudModals.error(
        context,
        title: 'Failed',
        message: '$e',
        buttonText: 'Okay',
      );
    }
  }

  Future<void> _unbanUser(String uid) async {
    final ok = await CrudModals.confirm(
      context,
      title: 'Unban account?',
      message: 'This will restore access and move the user back to Users.',
      confirmText: 'Unban',
      cancelText: 'Cancel',
      destructive: false,
    );
    if (!ok) return;

    try {
      await _firestore.collection('users').doc(uid).update({
        'is_banned': false,
        'banned_at': FieldValue.delete(),
        'banned_until': FieldValue.delete(),
        'ban_reason': FieldValue.delete(),
        'updated_at': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;
      await CrudModals.success(
        context,
        title: 'Unbanned',
        message: 'Account restored.',
        buttonText: 'Okay',
      );
    } catch (e) {
      if (!mounted) return;
      await CrudModals.error(
        context,
        title: 'Failed',
        message: '$e',
        buttonText: 'Okay',
      );
    }
  }

  Widget _banTile(BuildContext ctx,
      {required String label, required _BanChoice choice}) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.timer_outlined, color: _accent),
      title: Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
      onTap: () => Navigator.pop(ctx, choice),
    );
  }

  // ---------- UI ----------
  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _isAdmin(),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (snap.data != true) {
          return Scaffold(
            backgroundColor: _pageBg,
            appBar: AppBar(
              title: const Text('Users'),
              backgroundColor: _accent,
              foregroundColor: Colors.white,
              centerTitle: true,
            ),
            body: const Center(child: Text('Access denied. Admin only.')),
          );
        }

        return Scaffold(
          backgroundColor: _pageBg,
          appBar: AppBar(
            title: const Text('Users'),
            backgroundColor: _accent,
            foregroundColor: Colors.white,
            centerTitle: true,
            bottom: TabBar(
              controller: _tabController,
              indicatorColor: Colors.white,
              labelColor: Colors.white, // ✅ active tab text
              unselectedLabelColor:
                  Colors.white.withOpacity(0.65), // ✅ inactive
              labelStyle: const TextStyle(fontWeight: FontWeight.w900),
              tabs: const [
                Tab(text: 'Users'),
                Tab(text: 'Banned'),
              ],
            ),
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
                child: TextField(
                  controller: _searchCtrl,
                  decoration: InputDecoration(
                    hintText: 'Search by name ...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: _border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: _border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: _accent.withOpacity(0.6)),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _usersTab(),
                    _bannedTab(),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _usersTab() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _allUsersStream(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text('❌ Error: ${snapshot.error}'));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final all = snapshot.data!.docs;

        final active = all.where((d) {
          final data = d.data();
          if (!_matchesSearch(data)) return false;
          return !_isBanned(data);
        }).toList();

        final admins = <QueryDocumentSnapshot<Map<String, dynamic>>>[];
        final moderators = <QueryDocumentSnapshot<Map<String, dynamic>>>[];
        final users = <QueryDocumentSnapshot<Map<String, dynamic>>>[];

        for (final d in active) {
          final r = _role(d.data());
          if (r == 'admin') {
            admins.add(d);
          } else if (r == 'moderator') {
            moderators.add(d);
          } else {
            users.add(d);
          }
        }

        int byName(a, b) => _fullName(a.data())
            .toLowerCase()
            .compareTo(_fullName(b.data()).toLowerCase());
        admins.sort(byName);
        moderators.sort(byName);
        users.sort(byName);

        if (admins.isEmpty && moderators.isEmpty && users.isEmpty) {
          return const Center(child: Text('No users found.'));
        }

        return ListView(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          children: [
            if (admins.isNotEmpty) ...[
              _sectionHeader('Admins'),
              const SizedBox(height: 8),
              ...admins.map((d) => _userCard(d, editable: false)),
              const SizedBox(height: 14),
            ],
            _sectionHeader('Moderators'),
            const SizedBox(height: 8),
            if (moderators.isEmpty)
              _emptyHint('No moderators found.')
            else
              ...moderators.map((d) => _userCard(d, editable: true)),
            const SizedBox(height: 14),
            _sectionHeader('Users'),
            const SizedBox(height: 8),
            if (users.isEmpty)
              _emptyHint('No users found.')
            else
              ...users.map((d) => _userCard(d, editable: true)),
          ],
        );
      },
    );
  }

  Widget _bannedTab() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _allUsersStream(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text('❌ Error: ${snapshot.error}'));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final all = snapshot.data!.docs;

        final banned = all.where((d) {
          final data = d.data();
          if (!_matchesSearch(data)) return false;
          return _isBanned(data);
        }).toList();

        banned.sort((a, b) => _fullName(a.data())
            .toLowerCase()
            .compareTo(_fullName(b.data()).toLowerCase()));

        if (banned.isEmpty) {
          return const Center(child: Text('No banned users.'));
        }

        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          itemCount: banned.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, i) {
            final d = banned[i];
            final data = d.data();
            final name = _fullName(data);
            final email = _email(data);
            final role = _role(data);
            final avatar = _avatarUrl(data);

            return _cardShell(
              child: ListTile(
                leading:
                    _avatarCircle(name: name, avatarUrl: avatar, banned: true),
                title: Text(
                  name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    color: _textPrimary,
                  ),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      email.isEmpty ? '—' : email,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: _textMuted,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Role: ${role.toUpperCase()} • ${_banLabel(data)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: _textMuted,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
                trailing: IconButton(
                  tooltip: 'Unban',
                  icon:
                      const Icon(Icons.lock_open_rounded, color: Colors.green),
                  onPressed: () => _unbanUser(d.id),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _sectionHeader(String text) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: _accent.withOpacity(0.9),
            borderRadius: BorderRadius.circular(999),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          text,
          style: const TextStyle(
            fontWeight: FontWeight.w900,
            color: _textPrimary,
            fontSize: 14.5,
          ),
        ),
      ],
    );
  }

  Widget _emptyHint(String text) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),
      child: Text(
        text,
        style: const TextStyle(color: _textMuted, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _userCard(QueryDocumentSnapshot<Map<String, dynamic>> doc,
      {required bool editable}) {
    final data = doc.data();
    final uid = doc.id;

    final name = _fullName(data);
    final email = _email(data);
    final role = _role(data);
    final avatar = _avatarUrl(data);

    final isMod = role == 'moderator';

    return _cardShell(
      child: ListTile(
        leading: _avatarCircle(name: name, avatarUrl: avatar),
        title: Text(
          name,
          style: const TextStyle(
            fontWeight: FontWeight.w900,
            color: _textPrimary,
          ),
        ),
        subtitle: Text(
          email.isEmpty ? '—' : email,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            color: _textMuted,
          ),
        ),
        trailing: editable
            ? Wrap(
                spacing: 6,
                children: [
                  // Promote / Demote (GREEN)
                  IconButton(
                    tooltip: isMod ? 'Demote to user' : 'Promote to moderator',
                    icon: Icon(
                      isMod
                          ? Icons.arrow_downward_rounded
                          : Icons.admin_panel_settings_rounded,
                      color: Colors.green,
                    ),
                    onPressed: () {
                      if (isMod) {
                        _demoteToUser(uid);
                      } else {
                        _promoteToModerator(uid);
                      }
                    },
                  ),

                  // Ban (AMBER)
                  IconButton(
                    tooltip: 'Ban',
                    icon: const Icon(Icons.warning_amber_rounded,
                        color: Colors.amber),
                    onPressed: () => _banUser(uid: uid, name: name, role: role),
                  ),
                ],
              )
            : const SizedBox.shrink(),
      ),
    );
  }

  Widget _avatarCircle({
    required String name,
    required String avatarUrl,
    bool banned = false,
  }) {
    final letter = name.isNotEmpty ? name[0].toUpperCase() : 'U';

    return Stack(
      children: [
        CircleAvatar(
          radius: 20,
          backgroundColor: const Color(0xFFFFE4E6),
          backgroundImage: avatarUrl.isEmpty ? null : NetworkImage(avatarUrl),
          child: avatarUrl.isEmpty
              ? Text(
                  letter,
                  style: const TextStyle(
                    color: _accent,
                    fontWeight: FontWeight.w900,
                  ),
                )
              : null,
        ),
        if (banned)
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: Colors.amber,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: const Icon(Icons.block_rounded,
                  size: 14, color: Colors.white),
            ),
          ),
      ],
    );
  }

  Widget _cardShell({required Widget child}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
        boxShadow: const [
          BoxShadow(
            blurRadius: 16,
            offset: Offset(0, 8),
            color: Color(0x12000000),
          ),
        ],
      ),
      child: child,
    );
  }
}

enum _BanChoice { days1, days7, days30, permanent }
