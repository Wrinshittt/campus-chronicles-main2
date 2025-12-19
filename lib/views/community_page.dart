import 'package:campus_chronicles/model/news_list.dart';
import 'package:campus_chronicles/views/addnews_view.dart';
import 'package:campus_chronicles/views/app_drawer.dart';
import 'package:campus_chronicles/views/admin/admin_app_drawer.dart';
import 'package:flutter/material.dart';

class CommunityPage extends StatefulWidget {
  final bool isAdmin;
  final bool isModerator;

  const CommunityPage({
    super.key,
    this.isAdmin = false,
    this.isModerator = false,
  });

  @override
  State<CommunityPage> createState() => _CommunityPageState();
}

class _CommunityPageState extends State<CommunityPage> {
  static const String communityName = 'Community';

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  bool get _isPrivileged => widget.isAdmin || widget.isModerator;

  Future<void> _openPost() async {
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => PostNewsPage(isPrivileged: _isPrivileged),
      ),
    );

    if (!mounted) return;
    setState(() {}); // refresh feed
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: const Color(0xFFF6F7FB),

      // ✅ FIX: admin/mod keeps Admin drawer
      drawer: _isPrivileged
          ? AdminAppDrawer(
              isAdmin: widget.isAdmin, isModerator: widget.isModerator)
          : const AppDrawer(),

      appBar: AppBar(
        title: const Text('Community'),
        centerTitle: true,
        backgroundColor: Colors.red,
        foregroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.menu),
          onPressed: () => _scaffoldKey.currentState?.openDrawer(),
        ),
      ),

      // ✅ Community-only feed (by category_name)
      body: NewsList(
        categoryName: communityName,
        isPrivileged: _isPrivileged,
        includePendingForPrivileged: true,
      ),

      // ✅ Everyone can post
      floatingActionButton: FloatingActionButton(
        onPressed: _openPost,
        backgroundColor: Colors.red,
        foregroundColor: Colors.white,
        child: const Icon(Icons.add),
      ),
    );
  }
}
