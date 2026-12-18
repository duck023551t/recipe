import 'package:flutter/material.dart';

import '../models/regions.dart';
import '../services/community_service.dart';
import 'common.dart';

/// 내 동네 선택 다이얼로그 → 저장까지
Future<void> showRegionDialog(BuildContext context, {String current = ''}) async {
  var sido = regions.keys.first;
  var sigungu = regions[sido]!.first;
  // 현재 값 복원
  if (current.isNotEmpty) {
    final parts = current.split(' ');
    if (regions.containsKey(parts.first)) {
      sido = parts.first;
      final list = regions[sido]!;
      sigungu = parts.length > 1 && list.contains(parts[1]) ? parts[1] : list.first;
    }
  }

  final result = await showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setD) => AlertDialog(
        title: const Text('📍 내 동네 설정'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('재료 나눔·교환과 동네 랭킹에 사용돼요.'),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: sido,
              decoration: const InputDecoration(
                  labelText: '시·도', border: OutlineInputBorder()),
              items: [
                for (final s in regions.keys)
                  DropdownMenuItem(value: s, child: Text(s)),
              ],
              onChanged: (v) => setD(() {
                sido = v ?? sido;
                sigungu = regions[sido]!.first;
              }),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: ValueKey(sido),
              value: sigungu,
              decoration: const InputDecoration(
                  labelText: '시·군·구', border: OutlineInputBorder()),
              items: [
                for (final s in regions[sido]!)
                  DropdownMenuItem(value: s, child: Text(s)),
              ],
              onChanged: (v) => setD(() => sigungu = v ?? sigungu),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('취소')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, regionLabel(sido, sigungu)),
            child: const Text('저장'),
          ),
        ],
      ),
    ),
  );

  if (result == null) return;
  try {
    await CommunityService.instance.setRegion(result);
    if (context.mounted) toast(context, '내 동네를 "$result"(으)로 설정했어요');
  } catch (e) {
    if (context.mounted) toast(context, '저장 실패: $e');
  }
}

/// 동네가 없을 때 보여주는 안내 카드
class RegionRequired extends StatelessWidget {
  final String message;
  const RegionRequired({super.key, required this.message});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('📍', style: TextStyle(fontSize: 48)),
              const SizedBox(height: 8),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => showRegionDialog(context),
                icon: const Icon(Icons.place),
                label: const Text('내 동네 설정하기'),
              ),
            ],
          ),
        ),
      );
}
