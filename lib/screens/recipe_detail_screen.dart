import 'package:flutter/material.dart';

import '../models/recipe.dart';
import '../services/db_service.dart';
import '../widgets/add_meal_sheet.dart';
import '../widgets/cert_dialog.dart';
import '../widgets/common.dart';

class RecipeDetailScreen extends StatefulWidget {
  final Recipe recipe;
  const RecipeDetailScreen({super.key, required this.recipe});
  @override
  State<RecipeDetailScreen> createState() => _RecipeDetailScreenState();
}

class _RecipeDetailScreenState extends State<RecipeDetailScreen> {
  late final Stream<Set<String>> _favStream;

  @override
  void initState() {
    super.initState();
    _favStream = DbService.instance.watchFavoriteIds();
  }

  Widget _chip(String text) => Chip(
        label: Text(text),
        visualDensity: VisualDensity.compact,
      );

  @override
  Widget build(BuildContext context) {
    final r = widget.recipe;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(r.name),
        actions: [
          StreamBuilder<Set<String>>(
            stream: _favStream,
            builder: (context, snap) {
              final isFav = snap.data?.contains(r.id) ?? false;
              return IconButton(
                tooltip: '즐겨찾기',
                icon: Icon(isFav ? Icons.favorite : Icons.favorite_border,
                    color: Colors.redAccent),
                onPressed: () => toggleFavorite(context, r, isFav),
              );
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showAddMealSheet(context, r),
        icon: const Icon(Icons.add),
        label: const Text('식단에 추가'),
      ),
      body: MaxWidth(
        width: 760,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: AspectRatio(
                aspectRatio: 16 / 10,
                child: NetImage(url: r.image),
              ),
            ),
            const SizedBox(height: 16),
            Text(r.name,
                style: theme.textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (r.category.isNotEmpty) _chip(r.category),
                if (r.way.isNotEmpty) _chip(r.way),
                _chip('${r.difficulty} · ${r.stepCount}단계'),
                if (r.weight.isNotEmpty && r.weight != '0')
                  _chip('1인분 ${r.weight}g'),
                for (final t in r.tags) _chip('#$t'),
              ],
            ),
            const SizedBox(height: 12),
            FilledButton.tonalIcon(
              style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14)),
              onPressed: () => showCertDialog(context, r),
              icon: const Icon(Icons.verified),
              label: const Text('📸 오늘 요리 인증하고 포인트 받기'),
            ),
            const SizedBox(height: 16),
            NutritionCard(recipe: r),
            const SectionTitle('🥕 재료'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(r.ingredients.isEmpty ? '재료 정보 없음' : r.ingredients,
                    style: const TextStyle(height: 1.6)),
              ),
            ),
            const SectionTitle('👩‍🍳 만드는 법'),
            if (r.steps.isEmpty) const Text('조리 순서 정보가 없어요'),
            for (var i = 0; i < r.steps.length; i++)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(radius: 14, child: Text('${i + 1}')),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(r.steps[i].text,
                                style: const TextStyle(height: 1.5)),
                            if (r.steps[i].image.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: NetImage(
                                    url: r.steps[i].image, height: 180),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (r.tip.isNotEmpty) ...[
              const SizedBox(height: 12),
              Card(
                color: theme.colorScheme.tertiaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text('💡 저감 조리 TIP\n${r.tip}',
                      style: const TextStyle(height: 1.5)),
                ),
              ),
            ],
            NoteSection(recipe: r),
          ],
        ),
      ),
    );
  }
}

/// 1일 영양성분 기준치 대비 막대
class NutritionCard extends StatelessWidget {
  final Recipe recipe;
  const NutritionCard({super.key, required this.recipe});

  Widget _bar(BuildContext context, String label, double v, String unit,
      double ref) {
    final ratio = ref == 0 ? 0.0 : v / ref;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(label),
              const Spacer(),
              Text('${fmt(v)}$unit (${(ratio * 100).round()}%)'),
            ],
          ),
          const SizedBox(height: 4),
          LinearProgressIndicator(
            value: ratio.clamp(0.0, 1.0),
            minHeight: 8,
            borderRadius: BorderRadius.circular(4),
            color: ratio > 0.5 ? Colors.deepOrange : null,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = recipe;
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('📊 영양 정보 (1인분)', style: theme.textTheme.titleMedium),
                const Spacer(),
                Text('${fmt(r.kcal)} kcal',
                    style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.primary)),
              ],
            ),
            const SizedBox(height: 8),
            _bar(context, '탄수화물', r.carb, 'g', 324),
            _bar(context, '단백질', r.protein, 'g', 55),
            _bar(context, '지방', r.fat, 'g', 54),
            _bar(context, '나트륨', r.sodium, 'mg', 2000),
            const SizedBox(height: 4),
            Text('※ 1일 영양성분 기준치 대비 비율',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.outline)),
          ],
        ),
      ),
    );
  }
}

/// 나의 기록: 별점 · 한줄 메모 · 만들어 본 횟수 (Firestore)
class NoteSection extends StatefulWidget {
  final Recipe recipe;
  const NoteSection({super.key, required this.recipe});
  @override
  State<NoteSection> createState() => _NoteSectionState();
}

class _NoteSectionState extends State<NoteSection> {
  final _memo = TextEditingController();
  late final Stream<Map<String, dynamic>> _noteStream;
  int _rating = 0;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _noteStream = DbService.instance.watchNote(widget.recipe.id);
    _load();
  }

  Future<void> _load() async {
    try {
      final n = await DbService.instance.getNote(widget.recipe.id);
      if (!mounted) return;
      setState(() {
        _memo.text = (n['memo'] ?? '').toString();
        _rating = toD(n['rating']).toInt();
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _memo.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await DbService.instance
          .saveNote(widget.recipe, memo: _memo.text.trim(), rating: _rating);
      if (mounted) toast(context, '기록을 저장했어요 📝');
    } catch (e) {
      if (mounted) toast(context, '저장 실패: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _cooked() async {
    try {
      await DbService.instance.addCooked(widget.recipe);
      if (mounted) toast(context, '요리 완료! 잘했어요 👏');
    } catch (e) {
      if (mounted) toast(context, '저장 실패: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          '📝 나의 기록',
          trailing: StreamBuilder<Map<String, dynamic>>(
            stream: _noteStream,
            builder: (context, snap) {
              final count = toD(snap.data?['cookedCount']).toInt();
              return Text('만들어 본 횟수 $count회');
            },
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Text('내 별점'),
                    const SizedBox(width: 8),
                    for (var i = 1; i <= 5; i++)
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: Icon(i <= _rating ? Icons.star : Icons.star_border,
                            color: Colors.amber),
                        onPressed: () => setState(() => _rating = i),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _memo,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    hintText: '예) 간장 반만 넣어도 충분! 다음엔 계란 추가',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: _cooked,
                      icon: const Icon(Icons.check_circle_outline),
                      label: const Text('만들어봤어요 +1'),
                    ),
                    const Spacer(),
                    FilledButton(
                      onPressed: _saving ? null : _save,
                      child: Text(_saving ? '저장 중…' : '기록 저장'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
