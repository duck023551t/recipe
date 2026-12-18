import 'package:flutter/material.dart';

import '../models/game.dart';
import '../models/recipe.dart';
import '../services/community_service.dart';
import '../services/db_service.dart';
import 'add_meal_sheet.dart';
import 'common.dart';

/// A. 오늘 요리 인증: 레시피 사진 + 한 줄 후기 → 마일리지 적립 + 피드 공유
Future<void> showCertDialog(BuildContext context, Recipe r) async {
  final review = TextEditingController();
  var share = true;
  var addMeal = true;
  var saving = false;

  final result = await showDialog<CertResult>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setD) => AlertDialog(
        title: const Text('📸 오늘 요리 인증'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: NetImage(url: r.image, height: 170),
                ),
                const SizedBox(height: 8),
                Text(r.name,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 12),
                TextField(
                  controller: review,
                  maxLength: 60,
                  decoration: const InputDecoration(
                    labelText: '한 줄 후기',
                    hintText: '예) 생각보다 쉬움! 간장 조금 덜 넣었어요',
                    border: OutlineInputBorder(),
                  ),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: share,
                  onChanged: (v) => setD(() => share = v ?? true),
                  title: const Text('커뮤니티 피드에 공유'),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: addMeal,
                  onChanged: (v) => setD(() => addMeal = v ?? true),
                  title: Text('오늘 식단(${defaultMealSlot()})에도 추가'),
                ),
                const SizedBox(height: 4),
                const Text(
                  '💰 하루 첫 인증 +10P · 3일 연속 +5P · 7일 연속 +10P · 처음 만든 요리 +5P',
                  style: TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('취소')),
          FilledButton(
            onPressed: saving
                ? null
                : () async {
                    final text = review.text.trim();
                    if (text.isEmpty) {
                      toast(ctx, '한 줄 후기를 적어 주세요');
                      return;
                    }
                    setD(() => saving = true);
                    try {
                      final res = await CommunityService.instance.certify(
                          recipe: r, review: text, shareToFeed: share);
                      await DbService.instance.addCooked(r);
                      if (addMeal) {
                        await DbService.instance
                            .addMeal(r, ymd(DateTime.now()), defaultMealSlot());
                      }
                      if (ctx.mounted) Navigator.pop(ctx, res);
                    } catch (e) {
                      setD(() => saving = false);
                      if (ctx.mounted) toast(ctx, '인증 실패: $e');
                    }
                  },
            child: Text(saving ? '인증 중…' : '인증하기'),
          ),
        ],
      ),
    ),
  );
  review.dispose();

  if (result == null || !context.mounted) return;
  final lv = levelOf(result.afterPoints);
  await showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(result.gained > 0 ? '🎉 +${result.gained}P 적립!' : '✅ 인증 완료'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final s in result.reasons) Text('• $s'),
          const SizedBox(height: 12),
          Text('🔥 연속 인증 ${result.streak}일째'),
          Text('보유 포인트 ${result.afterPoints}P · 등급 ${lv.label}'),
          if (result.levelUp) ...[
            const SizedBox(height: 12),
            Text('🆙 등급 상승! ${lv.label} 이(가) 되었어요',
                style: const TextStyle(fontWeight: FontWeight.bold)),
          ],
        ],
      ),
      actions: [
        FilledButton(
            onPressed: () => Navigator.pop(ctx), child: const Text('좋아요')),
      ],
    ),
  );
}
