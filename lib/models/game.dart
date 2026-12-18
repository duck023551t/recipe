import 'package:flutter/material.dart';

/// 등급
class Level {
  final int min;
  final String emoji;
  final String name;
  const Level(this.min, this.emoji, this.name);
  String get label => '$emoji $name';
}

const levels = [
  Level(0, '🥚', '자취 새내기'),
  Level(50, '🍳', '자취러'),
  Level(150, '🥘', '요리 고수'),
  Level(300, '👨‍🍳', '동네 셰프'),
  Level(600, '🏆', '자취 마스터'),
];

Level levelOf(int points) => levels.lastWhere((l) => points >= l.min);
Level? nextLevelOf(int points) =>
    levels.where((l) => l.min > points).firstOrNull;

/// 배지 (Flutter 의 Badge 위젯과 이름이 겹치지 않게 GameBadge)
class GameBadge {
  final String emoji;
  final String name;
  final String desc;
  final bool Function(Map<String, dynamic> p) test;
  const GameBadge(this.emoji, this.name, this.desc, this.test);
}

int _i(dynamic v) => v is num ? v.toInt() : (int.tryParse('${v ?? ''}') ?? 0);

final gameBadges = <GameBadge>[
  GameBadge('🌱', '첫 인증', '요리 인증 1회', (p) => _i(p['certCount']) >= 1),
  GameBadge('🔥', '3일 연속', '3일 연속 인증', (p) => _i(p['maxStreak']) >= 3),
  GameBadge('💪', '7일 연속', '7일 연속 인증', (p) => _i(p['maxStreak']) >= 7),
  GameBadge('🍽️', '요리 10회', '요리 인증 10회', (p) => _i(p['certCount']) >= 10),
  GameBadge('🧭', '탐험가', '서로 다른 요리 5종 인증',
      (p) => ((p['certRecipeIds'] as List?)?.length ?? 0) >= 5),
  GameBadge('🤝', '나눔 천사', '나눔·교환 글 3개', (p) => _i(p['shareCount']) >= 3),
  GameBadge('💎', '500P', '누적 500포인트', (p) => _i(p['points']) >= 500),
];

/// 포인트로 해금되는 앱 테마
class ThemeOption {
  final String name;
  final Color color;
  final int need;
  const ThemeOption(this.name, this.color, this.need);
}

const themeOptions = [
  ThemeOption('기본 당근', Color(0xFFFF8A3D), 0),
  ThemeOption('민트 샐러드', Color(0xFF2BB89A), 30),
  ThemeOption('블루베리', Color(0xFF5B6CFF), 80),
  ThemeOption('라벤더', Color(0xFF9B6BD6), 150),
  ThemeOption('체리', Color(0xFFE0446A), 250),
  ThemeOption('골드 셰프', Color(0xFFC9A227), 400),
];

/// 현재 앱 테마 색 (main.dart 의 MaterialApp 이 구독)
final themeColor = ValueNotifier<Color>(themeOptions[0].color);
