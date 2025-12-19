// lib/controller/routes.dart
import 'package:campus_chronicles/repository/news_repository.dart';
import 'package:campus_chronicles/views/addnews_view.dart';
import 'package:campus_chronicles/views/archive_news.dart';
import 'package:campus_chronicles/views/moderator/pending_community_posts.dart';
import 'package:campus_chronicles/views/news_info_view.dart';

import 'package:flutter/material.dart';

import 'package:campus_chronicles/views/landing.dart';
import 'package:campus_chronicles/views/login.dart';
import 'package:campus_chronicles/views/register.dart';
import 'package:campus_chronicles/views/homepage.dart';
import 'package:campus_chronicles/views/profile_view.dart';

const String landing = '/';
const String login = 'login';
const String register = 'register';
const String homepage = 'homepage';
const String addNews = 'postnews';
const String newsinfo = 'newsInfo';
const String profile = 'profile';
const String archive = 'archive';
const String pendingCommunity = 'pendingCommunity';

Route<dynamic> controller(RouteSettings settings) {
  switch (settings.name) {
    case landing:
      return MaterialPageRoute(builder: (context) => Landing());
    case login:
      return MaterialPageRoute(builder: (context) => LoginScreen());
    case register:
      return MaterialPageRoute(builder: (context) => Register());
    case homepage:
      return MaterialPageRoute(builder: (context) => const Homepage());

    // If you need to pass isStaff here, use arguments and cast:
    // final isStaff = settings.arguments as bool? ?? false;
    case addNews:
      return MaterialPageRoute(builder: (context) => const PostNewsPage());

    case newsinfo:
      return MaterialPageRoute(
        builder: (context) => NewsInfoView(
          newsData: settings.arguments as Map<String, dynamic>,
          newsRepository: NewsRepository(),
        ),
      );
    case profile:
      return MaterialPageRoute(builder: (context) => const ProfileView());
    case archive:
      return MaterialPageRoute(builder: (context) => const ArchiveScreen());

    case pendingCommunity:
      return MaterialPageRoute(
        builder: (context) => const PendingCommunityPostsPage(),
      );

    default:
      throw ('Page Does Not Exist');
  }
}
