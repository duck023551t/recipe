import 'package:flutter/material.dart';

import '../models/recipe.dart';
import '../services/db_service.dart';
import 'common.dart';

const mealSlots = ['아침', '점심', '저녁', '간식'];

String defaultMealSlot() {
  final h = DateTime.now().hour;
  if (h < 10) return '아침';
  if (h < 15) return '점심';
  if (h < 21) return '저녁';
  return '간식';
}

/// 레시피를 날짜·끼니를 골라 식단에 추가
Future<void> showAddMealSheet(BuildContext context, Recipe r,
    {DateTime? initialDate}) async {
  var date = initialDate ?? DateTime.now();
  var slot = defaultMealSlot();
  var saving = false;

  await showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => StatefulBuilder(
      builder: (ctx, setSheet) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('🍽️ 식단에 추가',
                style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text('${r.name} · ${fmt(r.kcal)} kcal'),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              icon: const Icon(Icons.calendar_today),
              label: Text(prettyDate(date)),
              onPressed: () async {
                final picked = await showDatePicker(
                  context: ctx,
                  initialDate: date,
                  firstDate: DateTime(2024),
                  lastDate: DateTime(2030),
                );
                if (picked != null) setSheet(() => date = picked);
              },
            ),
            const SizedBox(height: 12),
            SegmentedButton<String>(
              segments: [
                for (final s in mealSlots)
                  ButtonSegment(value: s, label: Text(s)),
              ],
              selected: {slot},
              onSelectionChanged: (v) => setSheet(() => slot = v.first),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      setSheet(() => saving = true);
                      try {
                        await DbService.instance.addMeal(r, ymd(date), slot);
                        if (sheetContext.mounted) Navigator.pop(sheetContext);
                        if (context.mounted) {
                          toast(context,
                              '${prettyDate(date)} $slot에 추가했어요 ✅');
                        }
                      } catch (e) {
                        setSheet(() => saving = false);
                        if (context.mounted) toast(context, '추가 실패: $e');
                      }
                    },
              child: Text(saving ? '저장 중…' : '추가하기'),
            ),
          ],
        ),
      ),
    ),
  );
}
