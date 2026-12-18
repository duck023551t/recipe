import 'package:flutter/material.dart';

import '../models/game.dart';
import '../services/community_service.dart';
import 'common.dart';
import 'region_picker.dart';

/// 마이페이지: 등급·포인트·연속 인증·배지·테마 해금·내 동네
class GameCard extends StatefulWidget {
  const GameCard({super.key});
  @override
  State<GameCard> createState() => _GameCardState();
}

class _GameCardState extends State<GameCard> {
  late final Stream<Map<String, dynamic>> _stream =
      CommunityService.instance.watchMyProfile();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return StreamBuilder<Map<String, dynamic>>(
      stream: _stream,
      builder: (context, snap) {
        final p = snap.data ?? {};
        final points = toI(p['points']);
        final lv = levelOf(points);
        final next = nextLevelOf(points);
        final progress = next == null
            ? 1.0
            : (points - lv.min) / (next.min - lv.min);
        final region = '${p['region'] ?? ''}';
        final themeIndex = toI(p['themeIndex']);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              color: theme.colorScheme.secondaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(lv.emoji, style: const TextStyle(fontSize: 36)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(lv.name,
                                  style: theme.textTheme.titleLarge
                                      ?.copyWith(fontWeight: FontWeight.bold)),
                              Text(
                                  '🔥 연속 ${toI(p['streak'])}일 · 최고 ${toI(p['maxStreak'])}일 · 인증 ${toI(p['certCount'])}회'),
                            ],
                          ),
                        ),
                        Text('${points}P',
                            style: theme.textTheme.headlineSmall
                                ?.copyWith(fontWeight: FontWeight.bold)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    LinearProgressIndicator(
                      value: progress.clamp(0.0, 1.0),
                      minHeight: 8,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    const SizedBox(height: 4),
                    Text(next == null
                        ? '최고 등급 달성! 👑'
                        : '다음 등급 ${next.label}까지 ${next.min - points}P'),
                  ],
                ),
              ),
            ),
            Card(
              child: ListTile(
                leading: const Icon(Icons.place_outlined),
                title: const Text('내 동네'),
                subtitle: Text(region.isEmpty ? '아직 설정하지 않았어요' : region),
                trailing: const Icon(Icons.edit),
                onTap: () => showRegionDialog(context, current: region),
              ),
            ),
            SectionTitle(
                '🏅 배지 (${gameBadges.where((b) => b.test(p)).length}/${gameBadges.length})'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final b in gameBadges)
                  Tooltip(
                    message: b.desc,
                    child: Opacity(
                      opacity: b.test(p) ? 1 : 0.35,
                      child: Chip(
                        avatar: Text(b.test(p) ? b.emoji : '🔒'),
                        label: Text(b.name),
                      ),
                    ),
                  ),
              ],
            ),
            const SectionTitle('🎨 포인트로 해금하는 테마'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < themeOptions.length; i++)
                  ChoiceChip(
                    avatar: CircleAvatar(
                        backgroundColor: themeOptions[i].color, radius: 8),
                    label: Text(points >= themeOptions[i].need
                        ? themeOptions[i].name
                        : '🔒 ${themeOptions[i].name} (${themeOptions[i].need}P)'),
                    selected: themeIndex == i,
                    onSelected: points >= themeOptions[i].need
                        ? (_) => CommunityService.instance.setTheme(i)
                        : null,
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}
