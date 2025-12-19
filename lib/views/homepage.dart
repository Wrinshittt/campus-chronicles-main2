import 'package:campus_chronicles/views/addnews_view.dart';
import 'package:campus_chronicles/views/app_drawer.dart';
import 'package:campus_chronicles/views/admin/admin_app_drawer.dart';
import 'package:campus_chronicles/model/news_list.dart';
import 'package:campus_chronicles/views/notification_view.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class Homepage extends StatefulWidget {
  final bool isAdmin;
  final bool isModerator;

  const Homepage({
    super.key,
    this.isAdmin = false,
    this.isModerator = false,
  });

  @override
  State<Homepage> createState() => _HomepageState();
}

class _HomepageState extends State<Homepage> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final GlobalKey<NewsListState> _newsListKey = GlobalKey<NewsListState>();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  int? _communityCategoryId; // ✅ exclude Community posts

  static const Color _pageBg = Color(0xFFF6F7FB);

  bool get _isPrivileged => widget.isAdmin || widget.isModerator;

  @override
  void initState() {
    super.initState();
    _loadCommunityCategoryId();
  }

  int? _parseCategoryId(dynamic rawId) {
    if (rawId == null) return null;
    if (rawId is int) return rawId;
    return int.tryParse(rawId.toString());
  }

  Future<void> _loadCommunityCategoryId() async {
    try {
      final snap = await _firestore
          .collection('categories')
          .where('name', isEqualTo: 'Community')
          .limit(1)
          .get();

      if (snap.docs.isEmpty) {
        if (mounted) setState(() => _communityCategoryId = null);
        return;
      }

      final data = snap.docs.first.data();
      final id = _parseCategoryId(data['id']);
      if (mounted) setState(() => _communityCategoryId = id);
    } catch (_) {
      if (mounted) setState(() => _communityCategoryId = null);
    }
  }

  Future<void> _openDetailsAndRefresh() async {
    if (!mounted) return;
    _newsListKey.currentState?.fetchNews();
    await _loadCommunityCategoryId();
  }

  @override
  Widget build(BuildContext context) {
    final excluded = _communityCategoryId != null
        ? <int>[_communityCategoryId!]
        : const <int>[];

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: _pageBg,
      appBar: AppBar(
        title: const Text('Campus Chronicles'),
        centerTitle: true,
        backgroundColor: Colors.red[800],
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.menu),
          onPressed: () => _scaffoldKey.currentState?.openDrawer(),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications),
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => NotificationsPage(
                    isAdmin: widget.isAdmin,
                    isModerator: widget.isModerator,
                  ),
                ),
              );
              await _openDetailsAndRefresh();
            },
          ),
        ],
      ),
      drawer: _isPrivileged
          ? AdminAppDrawer(
              isAdmin: widget.isAdmin,
              isModerator: widget.isModerator,
            )
          : const AppDrawer(),
      body: Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: NewsList(
          key: _newsListKey,
          // ✅ no categoryId passed = clean feed
          isPrivileged: _isPrivileged,
          excludeCategoryIds: excluded, // ✅ hide Community
          onReturnFromDetails: _openDetailsAndRefresh,
        ),
      ),
      floatingActionButton: _isPrivileged
          ? FloatingActionButton(
              onPressed: () async {
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PostNewsPage(isPrivileged: _isPrivileged),
                  ),
                );
                if (result == true) {
                  await _openDetailsAndRefresh();
                }
              },
              backgroundColor: Colors.red[800],
              foregroundColor: Colors.white,
              child: const Icon(Icons.add),
            )
          : null,
    );
  }
}
