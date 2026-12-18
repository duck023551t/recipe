import 'dart:math';

import 'package:flutter/material.dart';

import '../config.dart';
import '../models/recipe.dart';
import '../services/db_service.dart';
import '../services/recipe_api.dart';
import '../widgets/add_meal_sheet.dart';
import '../widgets/common.dart';
import 'shopping_screen.dart';

/// 식단 관리: 날짜별 끼니 기록 · 목표 칼로리 대비 · 주간 그래프 · 남은 칼로리 추천
class MealScreen extends StatefulWidget {
  const MealScreen({super.key});
  @override
  State<MealScreen> createState() => _MealScreenState();
}

class _MealScreenState extends State<MealScreen> {
  late DateTime _date;
  late final Stream<Map<String, dynamic>> _profileStream;
  late Stream<List<Map<String, dynamic>>> _dayStream;
  late Stream<List<Map<String, dynamic>>> _weekStream;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _date = DateTime(now.year, now.month, now.day);
    _profileStream = DbService.instance.watchProfile();
    _bind();
  }

  void _bind() {
    _dayStream = DbService.instance.watchMealsOn(ymd(_date));
    _weekStream = DbService.instance.watchMealsBetween(
        ymd(_date.subtract(const Duration(days: 6))), ymd(_date));
  }

  void _setDate(DateTime d) => setState(() {
        _date = DateTime(d.year, d.month, d.day);
        _bind();
      });

  Future<void> _pickRecipeAndAdd() async {
    final r = await showModalBottomSheet<Recipe>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const RecipePickerSheet(),
    );
    if (r != null && mounted) {
      await showAddMealSheet(context, r, initialDate: _date);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('📅 식단 관리'),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const ShoppingScreen())),
            icon: const Icon(Icons.shopping_cart_outlined),
            label: const Text('장보기 리스트'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _pickRecipeAndAdd,
        icon: const Icon(Icons.add),
        label: const Text('메뉴 추가'),
      ),
      body: StreamBuilder<Map<String, dynamic>>(
        stream: _profileStream,
        builder: (context, profSnap) {
          final goalRaw = toD(profSnap.data?['goalKcal']);
          final goal = goalRaw > 0 ? goalRaw : AppConfig.defaultGoalKcal.toDouble();
          return StreamBuilder<List<Map<String, dynamic>>>(
            stream: _dayStream,
            builder: (context, daySnap) {
              if (daySnap.hasError) {
                return ErrorView(
                    message: '식단을 불러오지 못했어요\n${daySnap.error}',
                    onRetry: () => setState(_bind));
              }
              final meals = daySnap.data ?? [];
              return MaxWidth(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 100),
                  children: [
                    _dateNav(context),
                    _summary(context, meals, goal),
                    _recommend(context, meals, goal),
                    for (final slot in mealSlots) _slotSection(context, slot, meals),
                    const SectionTitle('📈 최근 7일 칼로리'),
                    StreamBuilder<List<Map<String, dynamic>>>(
                      stream: _weekStream,
                      builder: (context, weekSnap) =>
                          _weekly(context, weekSnap.data ?? [], goal),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _dateNav(BuildContext context) {
    final isToday = ymd(_date) == ymd(DateTime.now());
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          icon: const Icon(Icons.chevron_left),
          onPressed: () => _setDate(_date.subtract(const Duration(days: 1))),
        ),
        TextButton.icon(
          icon: const Icon(Icons.calendar_today, size: 18),
          label: Text(prettyDate(_date),
              style: Theme.of(context).textTheme.titleMedium),
          onPressed: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: _date,
              firstDate: DateTime(2024),
              lastDate: DateTime(2030),
            );
            if (picked != null) _setDate(picked);
          },
        ),
        IconButton(
          icon: const Icon(Icons.chevron_right),
          onPressed: () => _setDate(_date.add(const Duration(days: 1))),
        ),
        if (!isToday)
          TextButton(
              onPressed: () => _setDate(DateTime.now()),
              child: const Text('오늘')),
      ],
    );
  }

  double _sum(List<Map<String, dynamic>> meals, String key) =>
      meals.fold(0.0, (a, m) => a + toD(m[key]));

  Widget _summary(
      BuildContext context, List<Map<String, dynamic>> meals, double goal) {
    final theme = Theme.of(context);
    final kcal = _sum(meals, 'kcal');
    final carb = _sum(meals, 'carb');
    final protein = _sum(meals, 'protein');
    final fat = _sum(meals, 'fat');
    final sodium = _sum(meals, 'sodium');
    final over = kcal > goal;
    final macroTotal = carb * 4 + protein * 4 + fat * 9;

    Widget macro(String label, double g, int factor, Color color) {
      final pct = macroTotal == 0 ? 0 : (g * factor / macroTotal * 100).round();
      return Expanded(
        child: Column(
          children: [
            Text(label, style: theme.textTheme.bodySmall),
            Text('${fmt(g)}g',
                style: TextStyle(fontWeight: FontWeight.bold, color: color)),
            Text('$pct%', style: theme.textTheme.bodySmall),
          ],
        ),
      );
    }

    return Card(
      color: over
          ? theme.colorScheme.errorContainer
          : theme.colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('${fmt(kcal)}',
                    style: theme.textTheme.headlineMedium
                        ?.copyWith(fontWeight: FontWeight.bold)),
                Text(' / ${fmt(goal)} kcal'),
                const Spacer(),
                Text('${meals.length}개 메뉴'),
              ],
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: (kcal / goal).clamp(0.0, 1.0),
              minHeight: 10,
              borderRadius: BorderRadius.circular(5),
              color: over ? theme.colorScheme.error : null,
            ),
            const SizedBox(height: 8),
            Text(over
                ? '⚠️ 목표보다 ${fmt(kcal - goal)} kcal 초과했어요'
                : '👍 앞으로 ${fmt(goal - kcal)} kcal 더 먹을 수 있어요'),
            const Divider(height: 24),
            Row(
              children: [
                macro('탄수화물', carb, 4, Colors.orange),
                macro('단백질', protein, 4, Colors.blue),
                macro('지방', fat, 9, Colors.pink),
                Expanded(
                  child: Column(
                    children: [
                      Text('나트륨', style: theme.textTheme.bodySmall),
                      Text('${fmt(sodium)}mg',
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: sodium > 2000 ? Colors.red : null)),
                      Text(sodium > 2000 ? '기준 초과' : '기준 2000',
                          style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// 남은 칼로리에 딱 맞는 레시피 추천
  Widget _recommend(
      BuildContext context, List<Map<String, dynamic>> meals, double goal) {
    final remain = goal - _sum(meals, 'kcal');
    if (remain < 150) return const SizedBox.shrink();
    final all = RecipeApi.instance.cached;
    if (all.isEmpty) return const SizedBox.shrink();
    final eaten = meals.map((m) => '${m['recipeId']}').toSet();
    final candidates = all
        .where((r) => r.kcal > 0 && r.kcal <= remain && !eaten.contains(r.id))
        .toList()
      ..sort((a, b) => (remain - a.kcal).compareTo(remain - b.kcal));
    // 남은 칼로리에 가까운 상위 15개 중 날짜 기준으로 섞어서 5개
    final top = candidates.take(15).toList()
      ..shuffle(Random(_date.millisecondsSinceEpoch ~/ 86400000));
    final picks = top.take(5).toList();
    if (picks.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle('🤖 남은 ${fmt(remain)} kcal 맞춤 추천'),
        SizedBox(
          height: 150,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: picks.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final r = picks[i];
              return SizedBox(
                width: 140,
                child: Card(
                  clipBehavior: Clip.antiAlias,
                  margin: EdgeInsets.zero,
                  child: InkWell(
                    onTap: () => openDetail(context, r),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: NetImage(url: r.thumb)),
                        Padding(
                          padding: const EdgeInsets.all(6),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(r.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold)),
                              Text('${fmt(r.kcal)} kcal',
                                  style: const TextStyle(fontSize: 12)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _slotSection(
      BuildContext context, String slot, List<Map<String, dynamic>> meals) {
    final items = meals.where((m) => m['slot'] == slot).toList();
    final kcal = _sum(items, 'kcal');
    const emoji = {'아침': '🌅', '점심': '☀️', '저녁': '🌙', '간식': '🍪'};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle('${emoji[slot]} $slot',
            trailing: Text('${fmt(kcal)} kcal')),
        if (items.isEmpty)
          Card(
            child: ListTile(
              leading: const Icon(Icons.add_circle_outline),
              title: Text('$slot 메뉴를 추가해 보세요'),
              onTap: _pickRecipeAndAdd,
            ),
          ),
        for (final m in items)
          Card(
            child: ListTile(
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: NetImage(
                    url: '${m['image'] ?? ''}', width: 52, height: 52),
              ),
              title: Text('${m['name'] ?? ''}'),
              subtitle: Text(
                  '${fmt(toD(m['kcal']))} kcal · 탄 ${fmt(toD(m['carb']))} · 단 ${fmt(toD(m['protein']))} · 지 ${fmt(toD(m['fat']))}'),
              onTap: () => openRecipeById(context, '${m['recipeId']}'),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  try {
                    await DbService.instance.deleteMeal('${m['docId']}');
                  } catch (e) {
                    if (context.mounted) toast(context, '삭제 실패: $e');
                  }
                },
              ),
            ),
          ),
      ],
    );
  }

  Widget _weekly(
      BuildContext context, List<Map<String, dynamic>> meals, double goal) {
    final theme = Theme.of(context);
    final days = List.generate(
        7, (i) => _date.subtract(Duration(days: 6 - i)));
    final totals = {
      for (final d in days)
        ymd(d): meals
            .where((m) => m['date'] == ymd(d))
            .fold(0.0, (a, m) => a + toD(m['kcal'])),
    };
    final maxV = max(goal, totals.values.fold(0.0, (a, b) => max(a, b))) * 1.1;
    final recorded = totals.values.where((v) => v > 0).toList();
    final avg = recorded.isEmpty
        ? 0.0
        : recorded.reduce((a, b) => a + b) / recorded.length;
    final goodDays = recorded.where((v) => v <= goal).length;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('기록한 날 평균 ${fmt(avg.roundToDouble())} kcal · 목표 달성 $goodDays/${recorded.length}일',
                style: theme.textTheme.bodyMedium),
            const SizedBox(height: 12),
            SizedBox(
              height: 170,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final d in days)
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(
                            totals[ymd(d)]! > 0
                                ? totals[ymd(d)]!.round().toString()
                                : '',
                            style: const TextStyle(fontSize: 10),
                          ),
                          const SizedBox(height: 2),
                          Container(
                            height: max(2.0, totals[ymd(d)]! / maxV * 120),
                            margin: const EdgeInsets.symmetric(horizontal: 6),
                            decoration: BoxDecoration(
                              color: totals[ymd(d)]! > goal
                                  ? theme.colorScheme.error
                                  : theme.colorScheme.primary,
                              borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(6)),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            ymd(d) == ymd(_date) ? '선택' : weekdayKo(d),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: ymd(d) == ymd(_date)
                                  ? FontWeight.bold
                                  : null,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text('■ 목표 이내   ■ 목표 초과 (목표 ${fmt(goal)} kcal)',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.outline)),
          ],
        ),
      ),
    );
  }
}

/// 식단에 넣을 레시피 검색 시트
class RecipePickerSheet extends StatefulWidget {
  const RecipePickerSheet({super.key});
  @override
  State<RecipePickerSheet> createState() => _RecipePickerSheetState();
}

class _RecipePickerSheetState extends State<RecipePickerSheet> {
  late final Future<List<Recipe>> _future = RecipeApi.instance.loadAll();
  String _q = '';

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.8,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          children: [
            TextField(
              autofocus: true,
              decoration: const InputDecoration(
                hintText: '먹은 메뉴 검색 (예: 김치찌개)',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (v) => setState(() => _q = v.trim()),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: FutureBuilder<List<Recipe>>(
                future: _future,
                builder: (context, snap) {
                  if (!snap.hasData) {
                    return snap.hasError
                        ? Center(child: Text('${snap.error}'))
                        : const LoadingView();
                  }
                  final list = snap.data!
                      .where((r) => _q.isEmpty || r.name.contains(_q))
                      .take(60)
                      .toList();
                  if (list.isEmpty) {
                    return const EmptyView(message: '검색 결과가 없어요');
                  }
                  return ListView.builder(
                    itemCount: list.length,
                    itemBuilder: (context, i) {
                      final r = list[i];
                      return ListTile(
                        leading: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: NetImage(url: r.thumb, width: 48, height: 48),
                        ),
                        title: Text(r.name),
                        subtitle: Text('${fmt(r.kcal)} kcal · ${r.category}'),
                        onTap: () => Navigator.pop(context, r),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
