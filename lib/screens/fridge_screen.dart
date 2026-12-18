import 'package:flutter/material.dart';

import '../models/recipe.dart';
import '../services/db_service.dart';
import '../services/recipe_api.dart';
import '../widgets/common.dart';
import '../widgets/recipe_card.dart';

class _Match {
  final Recipe recipe;
  final List<String> hit;
  _Match(this.recipe, this.hit);
}

/// 냉장고 파먹기: 내가 가진 재료로 만들 수 있는 레시피 추천
class FridgeScreen extends StatefulWidget {
  const FridgeScreen({super.key});
  @override
  State<FridgeScreen> createState() => _FridgeScreenState();
}

class _FridgeScreenState extends State<FridgeScreen> {
  final _input = TextEditingController();
  late Future<List<Recipe>> _future;
  late final Stream<Set<String>> _favStream;
  List<String> _pantry = [];

  static const _suggestions = [
    '계란', '두부', '김치', '양파', '감자', '대파', '당근', '애호박', '버섯',
    '돼지고기', '닭가슴살', '참치', '햄', '밥', '우유', '치즈', '토마토', '오이',
  ];

  @override
  void initState() {
    super.initState();
    _future = RecipeApi.instance.loadAll();
    _favStream = DbService.instance.watchFavoriteIds();
    _loadPantry();
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _loadPantry() async {
    try {
      final p = await DbService.instance.getProfile();
      final list =
          (p['pantry'] as List?)?.map((e) => e.toString()).toList() ?? [];
      if (mounted) setState(() => _pantry = list);
    } catch (_) {}
  }

  void _add(String v) {
    final t = v.trim();
    _input.clear();
    if (t.isEmpty || _pantry.contains(t)) return;
    setState(() => _pantry = [..._pantry, t]);
    _save();
  }

  void _remove(String v) {
    setState(() => _pantry = _pantry.where((e) => e != v).toList());
    _save();
  }

  Future<void> _save() async {
    try {
      await DbService.instance.setPantry(_pantry);
    } catch (e) {
      if (mounted) toast(context, '저장 실패: $e');
    }
  }

  List<_Match> _match(List<Recipe> all) {
    if (_pantry.isEmpty) return [];
    final res = <_Match>[];
    for (final r in all) {
      final hit = _pantry
          .where((p) => r.ingredients.contains(p) || r.name.contains(p))
          .toList();
      if (hit.isNotEmpty) res.add(_Match(r, hit));
    }
    // 일치 재료 많은 순 → 단계 적은 순(자취생 우선)
    res.sort((a, b) {
      final c = b.hit.length.compareTo(a.hit.length);
      int steps(Recipe r) => r.stepCount == 0 ? 99 : r.stepCount;
      return c != 0 ? c : steps(a.recipe).compareTo(steps(b.recipe));
    });
    return res.take(60).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('🧊 냉장고 파먹기')),
      body: FutureBuilder<List<Recipe>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const LoadingView();
          }
          if (snap.hasError) {
            return ErrorView(
              message: '${snap.error}',
              onRetry: () => setState(
                  () => _future = RecipeApi.instance.loadAll(force: true)),
            );
          }
          final matches = _match(snap.data!);
          return StreamBuilder<Set<String>>(
            stream: _favStream,
            builder: (context, favSnap) {
              final favs = favSnap.data ?? <String>{};
              return CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('냉장고에 있는 재료를 넣으면 만들 수 있는 요리를 찾아드려요. (내 계정에 자동 저장)',
                              style: TextStyle(color: theme.colorScheme.outline)),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _input,
                                  decoration: const InputDecoration(
                                    hintText: '재료 입력 후 Enter (예: 두부)',
                                    prefixIcon: Icon(Icons.add_shopping_cart),
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                  onSubmitted: _add,
                                ),
                              ),
                              const SizedBox(width: 8),
                              FilledButton(
                                onPressed: () => _add(_input.text),
                                child: const Text('추가'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text('내 냉장고 (${_pantry.length})',
                              style: theme.textTheme.titleSmall),
                          const SizedBox(height: 6),
                          if (_pantry.isEmpty)
                            const Text('아직 비어 있어요 🫙')
                          else
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final p in _pantry)
                                  InputChip(
                                    label: Text(p),
                                    onDeleted: () => _remove(p),
                                  ),
                              ],
                            ),
                          const SizedBox(height: 12),
                          Text('자주 쓰는 재료', style: theme.textTheme.titleSmall),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final s in _suggestions)
                                if (!_pantry.contains(s))
                                  ActionChip(
                                    label: Text('+ $s'),
                                    onPressed: () => _add(s),
                                  ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          if (_pantry.isNotEmpty)
                            Text('👉 만들 수 있는 요리 ${matches.length}개 (재료 많이 겹치는 순)',
                                style: theme.textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ),
                  if (_pantry.isEmpty)
                    const SliverToBoxAdapter(
                      child: EmptyView(
                          emoji: '🥚', message: '재료를 하나 이상 추가해 보세요!'),
                    )
                  else if (matches.isEmpty)
                    const SliverToBoxAdapter(
                      child: EmptyView(message: '일치하는 레시피가 없어요. 재료를 더 넣어 보세요.'),
                    ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                    sliver: SliverGrid(
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 240,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                        childAspectRatio: 0.66,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (context, i) {
                          final m = matches[i];
                          final isFav = favs.contains(m.recipe.id);
                          return RecipeCard(
                            recipe: m.recipe,
                            isFavorite: isFav,
                            onTap: () => openDetail(context, m.recipe),
                            onFavorite: () =>
                                toggleFavorite(context, m.recipe, isFav),
                            extra: Text(
                              '✅ ${m.hit.length}/${_pantry.length} 일치: ${m.hit.join(', ')}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 12,
                                  color: theme.colorScheme.primary,
                                  fontWeight: FontWeight.w600),
                            ),
                          );
                        },
                        childCount: matches.length,
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}
