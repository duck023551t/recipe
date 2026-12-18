import 'dart:async';

import 'package:flutter/material.dart';

import '../models/game.dart';
import '../services/community_service.dart';
import '../widgets/common.dart';
import 'community_screen.dart';
import 'fridge_screen.dart';
import 'meal_screen.dart';
import 'my_screen.dart';
import 'recipe_list_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  StreamSubscription<Map<String, dynamic>>? _sub;

  static const _pages = [
    RecipeListScreen(),
    FridgeScreen(),
    MealScreen(),
    CommunityScreen(),
    MyScreen(),
  ];

  @override
  void initState() {
    super.initState();
    CommunityService.instance.ensureProfile().catchError((_) {});
    // 해금한 테마 색 적용
    _sub = CommunityService.instance.watchMyProfile().listen((p) {
      final idx = toI(p['themeIndex']).clamp(0, themeOptions.length - 1);
      final pts = toI(p['points']);
      final opt = themeOptions[idx];
      themeColor.value =
          pts >= opt.need ? opt.color : themeOptions[0].color;
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _index, children: _pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.menu_book_outlined),
              selectedIcon: Icon(Icons.menu_book),
              label: '레시피'),
          NavigationDestination(
              icon: Icon(Icons.kitchen_outlined),
              selectedIcon: Icon(Icons.kitchen),
              label: '냉장고'),
          NavigationDestination(
              icon: Icon(Icons.calendar_month_outlined),
              selectedIcon: Icon(Icons.calendar_month),
              label: '식단'),
          NavigationDestination(
              icon: Icon(Icons.groups_outlined),
              selectedIcon: Icon(Icons.groups),
              label: '커뮤니티'),
          NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: '마이'),
        ],
      ),
    );
  }
}
