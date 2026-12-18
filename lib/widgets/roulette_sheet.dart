import 'dart:math';

import 'package:flutter/material.dart';

import '../models/recipe.dart';
import 'common.dart';

/// H. "오늘 뭐 먹지?" 룰렛 — 현재 검색·필터 조건 안에서 랜덤 추첨
Future<void> showRoulette(BuildContext context, List<Recipe> pool) async {
  if (pool.isEmpty) {
    toast(context, '조건에 맞는 레시피가 없어요. 필터를 바꿔 보세요');
    return;
  }
  final picked = await showModalBottomSheet<Recipe>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _RouletteBody(pool: pool),
  );
  if (picked != null && context.mounted) openDetail(context, picked);
}

class _RouletteBody extends StatefulWidget {
  final List<Recipe> pool;
  const _RouletteBody({required this.pool});
  @override
  State<_RouletteBody> createState() => _RouletteBodyState();
}

class _RouletteBodyState extends State<_RouletteBody> {
  final _rand = Random();
  late Recipe _current;
  bool _spinning = false;

  @override
  void initState() {
    super.initState();
    _current = widget.pool[_rand.nextInt(widget.pool.length)];
    WidgetsBinding.instance.addPostFrameCallback((_) => _spin());
  }

  Future<void> _spin() async {
    if (_spinning) return;
    setState(() => _spinning = true);
    // 점점 느려지는 룰렛
    for (var i = 0; i < 22; i++) {
      await Future.delayed(Duration(milliseconds: 40 + i * i * 2));
      if (!mounted) return;
      setState(() => _current = widget.pool[_rand.nextInt(widget.pool.length)]);
    }
    if (mounted) setState(() => _spinning = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final r = _current;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('🎰 오늘 뭐 먹지?',
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.bold)),
          Text('지금 조건의 레시피 ${widget.pool.length}개 중에서 골라요',
              textAlign: TextAlign.center,
              style: TextStyle(color: theme.colorScheme.outline)),
          const SizedBox(height: 16),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 120),
            child: Card(
              key: ValueKey(r.id),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  NetImage(url: r.thumb, height: 180),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        Text(r.name,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.bold)),
                        Text(
                            '${r.category} · ${r.difficulty} · ${fmt(r.kcal)} kcal'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _spinning ? null : _spin,
                  icon: const Icon(Icons.casino),
                  label: const Text('다시 돌리기'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  onPressed:
                      _spinning ? null : () => Navigator.pop(context, _current),
                  icon: const Icon(Icons.restaurant_menu),
                  label: Text(_spinning ? '고르는 중…' : '이걸로 결정!'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
