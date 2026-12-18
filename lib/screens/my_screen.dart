import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../dev/sample_seeder.dart';
import '../config.dart';
import '../services/auth_service.dart';
import '../services/db_service.dart';
import '../widgets/common.dart';
import '../widgets/game_card.dart';

/// 마이페이지: 프로필 · 목표 칼로리 · 즐겨찾기 · 나의 요리 기록 · 로그아웃
class MyScreen extends StatefulWidget {
  const MyScreen({super.key});
  @override
  State<MyScreen> createState() => _MyScreenState();
}

class _MyScreenState extends State<MyScreen> {
  late final Stream<Map<String, dynamic>> _profileStream;
  late final Stream<List<Map<String, dynamic>>> _favStream;
  late final Stream<List<Map<String, dynamic>>> _noteStream;

  @override
  void initState() {
    super.initState();
    _profileStream = DbService.instance.watchProfile();
    _favStream = DbService.instance.watchFavorites();
    _noteStream = DbService.instance.watchNotes();
  }

  Future<void> _editGoal(int current) async {
    final ctrl = TextEditingController(text: '$current');
    final v = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('하루 목표 칼로리'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(suffixText: 'kcal'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('취소')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, int.tryParse(ctrl.text.trim())),
            child: const Text('저장'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (v == null) return;
    if (v < 800 || v > 5000) {
      if (mounted) toast(context, '800 ~ 5000 kcal 사이로 입력해 주세요');
      return;
    }
    try {
      await DbService.instance.setGoalKcal(v);
      if (mounted) toast(context, '목표를 $v kcal로 바꿨어요');
    } catch (e) {
      if (mounted) toast(context, '저장 실패: $e');
    }
  }

  Future<void> _runDev(Future<String> Function() job) async {
    toast(context, '처리 중…');
    try {
      final msg = await job();
      if (mounted) toast(context, msg);
    } catch (e) {
      if (mounted) toast(context, '실패: $e');
    }
  }

  Future<void> _logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('로그아웃할까요?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('취소')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('로그아웃')),
        ],
      ),
    );
    if (ok == true) await AuthService.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final user = AuthService.user;
    return Scaffold(
      appBar: AppBar(
        title: const Text('👤 마이페이지'),
        actions: [
          IconButton(
              tooltip: '로그아웃',
              onPressed: _logout,
              icon: const Icon(Icons.logout)),
        ],
      ),
      body: StreamBuilder<Map<String, dynamic>>(
        stream: _profileStream,
        builder: (context, snap) {
          final p = snap.data ?? {};
          final name =
              '${p['name'] ?? user?.displayName ?? '자취생'}'.trim();
          final goalRaw = toD(p['goalKcal']).toInt();
          final goal = goalRaw > 0 ? goalRaw : AppConfig.defaultGoalKcal;
          final pantry = (p['pantry'] as List?)?.length ?? 0;
          return MaxWidth(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 40),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 28,
                          child: Text(name.isEmpty ? '?' : name.substring(0, 1),
                              style: const TextStyle(fontSize: 22)),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('$name 님',
                                  style: theme.textTheme.titleLarge
                                      ?.copyWith(fontWeight: FontWeight.bold)),
                              Text(user?.email ?? '',
                                  style: TextStyle(
                                      color: theme.colorScheme.outline)),
                              Text('냉장고 재료 $pantry개 등록',
                                  style: theme.textTheme.bodySmall),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const GameCard(),
                const SizedBox(height: 8),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.flag_outlined),
                    title: const Text('하루 목표 칼로리'),
                    subtitle: Text('$goal kcal'),
                    trailing: const Icon(Icons.edit),
                    onTap: () => _editGoal(goal),
                  ),
                ),
                StreamBuilder<List<Map<String, dynamic>>>(
                  stream: _favStream,
                  builder: (context, s) {
                    final favs = s.data ?? [];
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SectionTitle('❤️ 즐겨찾기 (${favs.length})'),
                        if (favs.isEmpty)
                          const EmptyView(
                              emoji: '🤍',
                              message: '레시피의 하트를 눌러 즐겨찾기에 담아 보세요'),
                        for (final f in favs)
                          Card(
                            child: ListTile(
                              leading: ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: NetImage(
                                    url: '${f['image'] ?? ''}',
                                    width: 52,
                                    height: 52),
                              ),
                              title: Text('${f['name'] ?? ''}'),
                              subtitle: Text(
                                  '${f['category'] ?? ''} · ${fmt(toD(f['kcal']))} kcal'),
                              onTap: () =>
                                  openRecipeById(context, '${f['docId']}'),
                              trailing: IconButton(
                                tooltip: '즐겨찾기 삭제',
                                icon: const Icon(Icons.favorite,
                                    color: Colors.redAccent),
                                onPressed: () async {
                                  try {
                                    await DbService.instance
                                        .removeFavorite('${f['docId']}');
                                    if (context.mounted) {
                                      toast(context, '즐겨찾기에서 뺐어요');
                                    }
                                  } catch (e) {
                                    if (context.mounted) {
                                      toast(context, '삭제 실패: $e');
                                    }
                                  }
                                },
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
                StreamBuilder<List<Map<String, dynamic>>>(
                  stream: _noteStream,
                  builder: (context, s) {
                    final notes = s.data ?? [];
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SectionTitle('📝 나의 요리 기록 (${notes.length})'),
                        if (notes.isEmpty)
                          const EmptyView(
                              emoji: '🍳',
                              message: '레시피 상세에서 별점·메모를 남기거나\n"만들어봤어요"를 눌러 보세요'),
                        for (final n in notes)
                          Card(
                            child: ListTile(
                              leading: ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: NetImage(
                                    url: '${n['image'] ?? ''}',
                                    width: 52,
                                    height: 52),
                              ),
                              title: Text('${n['name'] ?? ''}'),
                              subtitle: Text([
                                if (toD(n['rating']) > 0)
                                  '⭐' * toD(n['rating']).toInt(),
                                if (toD(n['cookedCount']) > 0)
                                  '${toD(n['cookedCount']).toInt()}번 만듦',
                                if ('${n['memo'] ?? ''}'.isNotEmpty)
                                  '"${n['memo']}"',
                              ].join(' · ')),
                              onTap: () =>
                                  openRecipeById(context, '${n['docId']}'),
                              trailing: IconButton(
                                tooltip: '기록 삭제',
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () => DbService.instance
                                    .deleteNote('${n['docId']}'),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
                if (kDebugMode) ...[
                  const SectionTitle('🧪 개발용 (배포 버전에는 안 보임)'),
                  Wrap(
                    spacing: 8,
                    children: [
                      FilledButton.tonal(
                        onPressed: () => _runDev(SampleSeeder.seed),
                        child: const Text('샘플 커뮤니티 데이터 넣기'),
                      ),
                      OutlinedButton(
                        onPressed: () => _runDev(SampleSeeder.clear),
                        child: const Text('샘플 데이터 지우기'),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 24),
                OutlinedButton.icon(
                  onPressed: _logout,
                  icon: const Icon(Icons.logout),
                  label: const Text('로그아웃'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
