import 'package:flutter/material.dart';

import '../models/recipe.dart';
import '../services/db_service.dart';
import '../services/recipe_api.dart';
import '../widgets/common.dart';

class _ShopItem {
  final String key;
  final String example;
  final Set<String> recipes = {};
  _ShopItem(this.key, this.example);
}

/// D. 장보기 리스트 자동 생성
/// 오늘부터 7일간 식단의 레시피 재료 − 내 냉장고 재료 = 사야 할 재료
class ShoppingScreen extends StatefulWidget {
  const ShoppingScreen({super.key});
  @override
  State<ShoppingScreen> createState() => _ShoppingScreenState();
}

class _ShoppingScreenState extends State<ShoppingScreen> {
  late final DateTime _start;
  late final DateTime _end;
  late final Stream<List<Map<String, dynamic>>> _mealStream;
  late final Stream<Map<String, dynamic>> _profileStream;
  late final Future<List<Recipe>> _recipes = RecipeApi.instance.loadAll();

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _start = DateTime(now.year, now.month, now.day);
    _end = _start.add(const Duration(days: 6));
    _mealStream =
        DbService.instance.watchMealsBetween(ymd(_start), ymd(_end));
    _profileStream = DbService.instance.watchProfile();
  }

  bool _inPantry(String key, List<String> pantry) =>
      pantry.any((p) => key.contains(p) || p.contains(key));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('🛒 장보기 리스트')),
      body: FutureBuilder<List<Recipe>>(
        future: _recipes,
        builder: (context, recSnap) {
          if (!recSnap.hasData) {
            return recSnap.hasError
                ? Center(child: Text('${recSnap.error}'))
                : const LoadingView();
          }
          final byId = {for (final r in recSnap.data!) r.id: r};
          return StreamBuilder<Map<String, dynamic>>(
            stream: _profileStream,
            builder: (context, profSnap) {
              final prof = profSnap.data ?? {};
              final pantry = ((prof['pantry'] as List?) ?? [])
                  .map((e) => e.toString())
                  .toList();
              final checked = ((prof['shoppingChecked'] as List?) ?? [])
                  .map((e) => e.toString())
                  .toSet();
              return StreamBuilder<List<Map<String, dynamic>>>(
                stream: _mealStream,
                builder: (context, mealSnap) {
                  final meals = mealSnap.data ?? [];
                  final items = <String, _ShopItem>{};
                  final menuNames = <String>{};
                  for (final m in meals) {
                    final r = byId['${m['recipeId']}'];
                    if (r == null) continue;
                    menuNames.add(r.name);
                    for (final e in r.ingredientItems) {
                      items
                          .putIfAbsent(e.key, () => _ShopItem(e.key, e.value))
                          .recipes
                          .add(r.name);
                    }
                  }
                  final toBuy = items.values
                      .where((i) => !_inPantry(i.key, pantry))
                      .toList()
                    ..sort((a, b) => b.recipes.length.compareTo(a.recipes.length));
                  final have = items.values
                      .where((i) => _inPantry(i.key, pantry))
                      .toList();
                  final checkedNow =
                      toBuy.where((i) => checked.contains(i.key)).toList();

                  Future<void> toggle(String key, bool v) async {
                    final next = {...checked};
                    v ? next.add(key) : next.remove(key);
                    try {
                      await DbService.instance
                          .setShoppingChecked(next.toList());
                    } catch (e) {
                      if (context.mounted) toast(context, '저장 실패: $e');
                    }
                  }

                  return MaxWidth(
                    width: 700,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 40),
                      children: [
                        Card(
                          color: theme.colorScheme.primaryContainer,
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Text(
                              '📅 ${prettyDate(_start)} ~ ${prettyDate(_end)} 식단 기준\n'
                              '🍽️ 메뉴 ${menuNames.length}개 · 필요한 재료 ${items.length}개 · '
                              '냉장고에 있음 ${have.length}개',
                            ),
                          ),
                        ),
                        if (meals.isEmpty)
                          const EmptyView(
                              emoji: '🛒',
                              message:
                                  '앞으로 7일 식단에 메뉴를 추가하면\n필요한 재료로 장보기 목록을 자동으로 만들어 드려요'),
                        if (toBuy.isNotEmpty)
                          SectionTitle(
                            '🧾 사야 할 재료 (${toBuy.length - checkedNow.length}/${toBuy.length})',
                            trailing: checkedNow.isEmpty
                                ? null
                                : FilledButton.tonalIcon(
                                    onPressed: () async {
                                      try {
                                        await DbService.instance.addToPantry(
                                            checkedNow
                                                .map((e) => e.key)
                                                .toList());
                                        if (context.mounted) {
                                          toast(context,
                                              '산 재료 ${checkedNow.length}개를 냉장고에 넣었어요 🧊');
                                        }
                                      } catch (e) {
                                        if (context.mounted) {
                                          toast(context, '실패: $e');
                                        }
                                      }
                                    },
                                    icon: const Icon(Icons.kitchen),
                                    label: const Text('산 재료 냉장고에 넣기'),
                                  ),
                          ),
                        for (final i in toBuy)
                          Card(
                            child: CheckboxListTile(
                              value: checked.contains(i.key),
                              onChanged: (v) => toggle(i.key, v ?? false),
                              title: Text(
                                i.key,
                                style: TextStyle(
                                  decoration: checked.contains(i.key)
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                              subtitle: Text(
                                '${i.recipes.join(', ')} · 예: ${i.example}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        if (have.isNotEmpty) ...[
                          SectionTitle('🧊 냉장고에 이미 있는 재료 (${have.length})'),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final i in have)
                                Chip(
                                  avatar: const Icon(Icons.check, size: 16),
                                  label: Text(i.key),
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}
