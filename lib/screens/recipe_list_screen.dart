import 'package:flutter/material.dart';

import '../models/recipe.dart';
import '../services/db_service.dart';
import '../services/recipe_api.dart';
import '../widgets/common.dart';
import '../widgets/recipe_card.dart';
import '../widgets/roulette_sheet.dart';

class RecipeListScreen extends StatefulWidget {
  const RecipeListScreen({super.key});
  @override
  State<RecipeListScreen> createState() => _RecipeListScreenState();
}

class _RecipeListScreenState extends State<RecipeListScreen> {
  late Future<List<Recipe>> _future;
  late final Stream<Set<String>> _favStream;
  final _search = TextEditingController();

  String _query = '';
  String _category = '전체';
  String _sort = '기본순';
  bool _lowCal = false;
  bool _easy = false;
  int _visible = 40;
  List<Recipe> _lastFiltered = [];

  static const _sorts = ['기본순', '칼로리 낮은순', '칼로리 높은순', '간단한순', '단백질 많은순'];

  @override
  void initState() {
    super.initState();
    _future = RecipeApi.instance.loadAll();
    _favStream = DbService.instance.watchFavoriteIds();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _reload() =>
      setState(() => _future = RecipeApi.instance.loadAll(force: true));

  List<Recipe> _apply(List<Recipe> all) {
    final q = _query;
    final list = all.where((r) {
      if (_category != '전체' && r.category != _category) return false;
      if (_lowCal && !r.isLowCal) return false;
      if (_easy && !r.isEasy) return false;
      if (q.isNotEmpty &&
          !(r.name.contains(q) ||
              r.ingredients.contains(q) ||
              r.hashTag.contains(q))) {
        return false;
      }
      return true;
    }).toList();
    switch (_sort) {
      case '칼로리 낮은순':
        list.sort((a, b) => a.kcal.compareTo(b.kcal));
      case '칼로리 높은순':
        list.sort((a, b) => b.kcal.compareTo(a.kcal));
      case '간단한순':
        int steps(Recipe r) => r.stepCount == 0 ? 99 : r.stepCount;
        list.sort((a, b) => steps(a).compareTo(steps(b)));
      case '단백질 많은순':
        list.sort((a, b) => b.protein.compareTo(a.protein));
    }
    return list;
  }

  Recipe _todayPick(List<Recipe> all) {
    final now = DateTime.now();
    final seed = now.year * 372 + now.month * 31 + now.day;
    return all[seed % all.length];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('🏠 동네부엌'),
        actions: [
          TextButton.icon(
            onPressed: () => showRoulette(context, _lastFiltered),
            icon: const Icon(Icons.casino_outlined),
            label: const Text('오늘 뭐 먹지?'),
          ),
          IconButton(
              tooltip: '새로고침',
              onPressed: _reload,
              icon: const Icon(Icons.refresh)),
        ],
      ),
      body: FutureBuilder<List<Recipe>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const LoadingView(message: '공공데이터에서 레시피를 불러오는 중…');
          }
          if (snap.hasError) {
            return ErrorView(message: '${snap.error}', onRetry: _reload);
          }
          final all = snap.data!;
          if (all.isEmpty) {
            return ErrorView(message: '레시피 데이터가 비어 있어요', onRetry: _reload);
          }
          final categories = <String>[
            '전체',
            ...{for (final r in all) if (r.category.isNotEmpty) r.category},
          ];
          final filtered = _apply(all);
          _lastFiltered = filtered; // 룰렛은 현재 검색·필터 결과 안에서 추첨
          final shown = filtered.take(_visible).toList();

          return StreamBuilder<Set<String>>(
            stream: _favStream,
            builder: (context, favSnap) {
              final favs = favSnap.data ?? <String>{};
              return CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: _header(context, all, categories, filtered.length),
                  ),
                  if (filtered.isEmpty)
                    const SliverToBoxAdapter(
                      child: EmptyView(message: '조건에 맞는 레시피가 없어요.\n검색어나 필터를 바꿔 보세요.'),
                    ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    sliver: SliverGrid(
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 240,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                        childAspectRatio: 0.74,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (context, i) {
                          final r = shown[i];
                          final isFav = favs.contains(r.id);
                          return RecipeCard(
                            recipe: r,
                            isFavorite: isFav,
                            onTap: () => openDetail(context, r),
                            onFavorite: () =>
                                toggleFavorite(context, r, isFav),
                          );
                        },
                        childCount: shown.length,
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: filtered.length > _visible
                          ? Center(
                              child: FilledButton.tonal(
                                onPressed: () =>
                                    setState(() => _visible += 40),
                                child: Text(
                                    '더 보기 (${filtered.length - _visible}개 남음)'),
                              ),
                            )
                          : const SizedBox(height: 24),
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

  Widget _header(BuildContext context, List<Recipe> all,
      List<String> categories, int resultCount) {
    final theme = Theme.of(context);
    final pick = _todayPick(all);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 오늘의 자취 메뉴
          Card(
            color: theme.colorScheme.primaryContainer,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => openDetail(context, pick),
              child: Row(
                children: [
                  NetImage(url: pick.thumb, width: 110, height: 96),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('🎲 오늘의 자취 메뉴',
                            style: theme.textTheme.labelLarge),
                        const SizedBox(height: 4),
                        Text(pick.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.bold)),
                        Text(
                            '${pick.difficulty} · ${fmt(pick.kcal)} kcal · ${pick.category}'),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                  const SizedBox(width: 8),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _search,
            decoration: InputDecoration(
              hintText: '메뉴명, 재료, 해시태그 검색 (예: 두부, 닭가슴살)',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _search.clear();
                        setState(() {
                          _query = '';
                          _visible = 40;
                        });
                      },
                    ),
              border: const OutlineInputBorder(),
              isDense: true,
            ),
            onChanged: (v) => setState(() {
              _query = v.trim();
              _visible = 40;
            }),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final c in categories)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(c),
                      selected: _category == c,
                      onSelected: (_) => setState(() {
                        _category = c;
                        _visible = 40;
                      }),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FilterChip(
                label: const Text('🥗 저칼로리 (400kcal↓)'),
                selected: _lowCal,
                onSelected: (v) => setState(() => _lowCal = v),
              ),
              FilterChip(
                label: const Text('⚡ 초간단 (3단계↓)'),
                selected: _easy,
                onSelected: (v) => setState(() => _easy = v),
              ),
              DropdownButton<String>(
                value: _sort,
                underline: const SizedBox(),
                items: [
                  for (final s in _sorts)
                    DropdownMenuItem(value: s, child: Text(s)),
                ],
                onChanged: (v) => setState(() => _sort = v ?? '기본순'),
              ),
            ],
          ),          
          const SizedBox(height: 6),
          Text(
            '검색 결과 $resultCount개 · 전체 ${all.length}개 · 출처: 식품의약품안전처 (${RecipeApi.instance.sourceLabel})',
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.outline),
          ),
        ],
      ),
    );
  }
}
