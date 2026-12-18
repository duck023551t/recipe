import 'package:flutter/material.dart';

import '../models/game.dart';
import '../services/community_service.dart';
import '../widgets/comments_sheet.dart';
import '../widgets/common.dart';
import '../widgets/region_picker.dart';

/// 커뮤니티: B. 요리 인증 피드 / C. 재료 나눔·교환 / G. 동네 포인트 랭킹
class CommunityScreen extends StatefulWidget {
  const CommunityScreen({super.key});
  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen> {
  late final Stream<Map<String, dynamic>> _profile =
      CommunityService.instance.watchMyProfile();

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('👥 자취생 커뮤니티'),
          bottom: const TabBar(tabs: [
            Tab(text: '🍳 인증 피드'),
            Tab(text: '🤝 나눔·교환'),
            Tab(text: '🏆 동네 랭킹'),
          ]),
        ),
        body: StreamBuilder<Map<String, dynamic>>(
          stream: _profile,
          builder: (context, snap) {
            final p = snap.data ?? {};
            final region = '${p['region'] ?? ''}';
            return TabBarView(
              children: [
                FeedTab(region: region),
                ShareTab(region: region),
                RankingTab(region: region),
              ],
            );
          },
        ),
      ),
    );
  }
}

// ================= B. 인증 피드 =================
class FeedTab extends StatefulWidget {
  final String region;
  const FeedTab({super.key, required this.region});
  @override
  State<FeedTab> createState() => _FeedTabState();
}

class _FeedTabState extends State<FeedTab> {
  late final Stream<List<Map<String, dynamic>>> _stream =
      CommunityService.instance.watchPosts();
  bool _onlyMyRegion = false;

  /// 최근 7일 인증 수 + 좋아요로 인기 요리 집계
  List<Map<String, dynamic>> _weeklyTop(List<Map<String, dynamic>> posts) {
    final weekAgo = DateTime.now().subtract(const Duration(days: 7));
    final agg = <String, Map<String, dynamic>>{};
    for (final p in posts) {
      final t = p['createdAt'];
      final d = t == null ? DateTime.now() : (t as dynamic).toDate() as DateTime;
      if (d.isBefore(weekAgo)) continue;
      final id = '${p['recipeId']}';
      final a = agg.putIfAbsent(
          id,
          () => {
                'recipeId': id,
                'name': p['recipeName'],
                'image': p['recipeImage'],
                'score': 0,
                'count': 0,
              });
      a['count'] = toI(a['count']) + 1;
      a['score'] = toI(a['score']) + 3 + toI(p['likeCount']);
    }
    final list = agg.values.toList()
      ..sort((a, b) => toI(b['score']).compareTo(toI(a['score'])));
    return list.take(5).toList();
  }

  @override
  Widget build(BuildContext context) {
    final me = CommunityService.instance.uid;
    final theme = Theme.of(context);
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _stream,
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(child: Text('피드를 불러오지 못했어요\n${snap.error}'));
        }
        if (!snap.hasData) return const LoadingView();
        final all = snap.data!;
        final posts = _onlyMyRegion && widget.region.isNotEmpty
            ? all.where((p) => p['region'] == widget.region).toList()
            : all;
        final top = _weeklyTop(all);

        return MaxWidth(
          width: 700,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 40),
            children: [
              Card(
                color: theme.colorScheme.primaryContainer,
                child: const Padding(
                  padding: EdgeInsets.all(14),
                  child: Text(
                      '📸 레시피 상세 화면에서 "오늘 요리 인증"을 하면 여기에 공유되고 포인트가 쌓여요!'),
                ),
              ),
              if (top.isNotEmpty) ...[
                const SectionTitle('🔥 이번 주 인기 요리'),
                SizedBox(
                  height: 128,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: top.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, i) {
                      final t = top[i];
                      return SizedBox(
                        width: 130,
                        child: Card(
                          margin: EdgeInsets.zero,
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () =>
                                openRecipeById(context, '${t['recipeId']}'),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
                                    child: NetImage(url: '${t['image'] ?? ''}')),
                                Padding(
                                  padding: const EdgeInsets.all(6),
                                  child: Text(
                                    '${i + 1}위 ${t['name']}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12),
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
              SectionTitle(
                '🍳 요리 인증 (${posts.length})',
                trailing: FilterChip(
                  label: Text(widget.region.isEmpty
                      ? '우리 동네만'
                      : '${widget.region}만'),
                  selected: _onlyMyRegion,
                  onSelected: (v) {
                    if (widget.region.isEmpty) {
                      showRegionDialog(context);
                      return;
                    }
                    setState(() => _onlyMyRegion = v);
                  },
                ),
              ),
              if (posts.isEmpty)
                const EmptyView(emoji: '🍳', message: '아직 인증글이 없어요. 첫 인증의 주인공이 되어 보세요!'),
              for (final p in posts) _postCard(context, p, me),
            ],
          ),
        );
      },
    );
  }

  Widget _postCard(BuildContext context, Map<String, dynamic> p, String me) {
    final likes = List<String>.from((p['likes'] as List?) ?? []);
    final liked = likes.contains(me);
    final mine = p['uid'] == me;
    final id = '${p['docId']}';
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            leading: CircleAvatar(child: Text(initial(p['name']))),
            title: Text('${p['levelEmoji'] ?? ''} ${p['name'] ?? ''}'),
            subtitle: Text([
              if ('${p['region'] ?? ''}'.isNotEmpty) '📍 ${p['region']}',
              timeAgo(p['createdAt']),
              if (toI(p['streak']) >= 2) '🔥 ${toI(p['streak'])}일 연속',
            ].join(' · ')),
            trailing: mine
                ? IconButton(
                    tooltip: '삭제',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () =>
                        CommunityService.instance.deletePost(id),
                  )
                : null,
          ),
          InkWell(
            onTap: () => openRecipeById(context, '${p['recipeId']}'),
            child: NetImage(url: '${p['recipeImage'] ?? ''}', height: 220),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('🍳 ${p['recipeName']} 만들었어요! (${fmt(toD(p['kcal']))} kcal)',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text('${p['review'] ?? ''}'),
              ],
            ),
          ),
          Row(
            children: [
              TextButton.icon(
                onPressed: () async {
                  try {
                    await CommunityService.instance.toggleLike(id, liked);
                  } catch (e) {
                    if (context.mounted) toast(context, '실패: $e');
                  }
                },
                icon: Icon(liked ? Icons.favorite : Icons.favorite_border,
                    color: Colors.redAccent),
                label: Text('${toI(p['likeCount'])}'),
              ),
              TextButton.icon(
                onPressed: () => showComments(context,
                    col: 'posts', id: id, title: '${p['recipeName']} 인증 댓글'),
                icon: const Icon(Icons.chat_bubble_outline),
                label: Text('${toI(p['commentCount'])}'),
              ),
              const Spacer(),
              TextButton(
                onPressed: () => openRecipeById(context, '${p['recipeId']}'),
                child: const Text('레시피 보기'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ================= C. 재료 나눔·교환 =================
class ShareTab extends StatefulWidget {
  final String region;
  const ShareTab({super.key, required this.region});
  @override
  State<ShareTab> createState() => _ShareTabState();
}

class _ShareTabState extends State<ShareTab> {
  late final Stream<List<Map<String, dynamic>>> _stream =
      CommunityService.instance.watchShares();
  bool _onlyMyRegion = true;
  String _kind = '전체';
  bool _hideDone = false;

  static const _kinds = ['나눔', '교환', '구해요'];

  Color _kindColor(String k) => switch (k) {
        '나눔' => Colors.green,
        '교환' => Colors.blue,
        _ => Colors.orange,
      };

  Future<void> _write() async {
    if (widget.region.isEmpty) {
      await showRegionDialog(context);
      return;
    }
    final item = TextEditingController();
    final want = TextEditingController();
    final text = TextEditingController();
    var kind = '나눔';
    var saving = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text('🤝 ${widget.region} 재료 글쓰기'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SegmentedButton<String>(
                    segments: [
                      for (final k in _kinds)
                        ButtonSegment(value: k, label: Text(k)),
                    ],
                    selected: {kind},
                    onSelectionChanged: (v) => setD(() => kind = v.first),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: item,
                    decoration: InputDecoration(
                      labelText: kind == '구해요' ? '구하는 재료' : '내놓는 재료',
                      hintText: '예) 양파 2개, 계란 5알',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  if (kind == '교환') ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: want,
                      decoration: const InputDecoration(
                        labelText: '받고 싶은 재료',
                        hintText: '예) 두부 1모',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    controller: text,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: '내용 (유통기한, 거래 장소 등)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text('✍️ 글 작성 시 +5P',
                      style: TextStyle(fontSize: 12)),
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
                      if (item.text.trim().isEmpty) {
                        toast(ctx, '재료를 입력해 주세요');
                        return;
                      }
                      setD(() => saving = true);
                      try {
                        await CommunityService.instance.addShare(
                          kind: kind,
                          item: item.text.trim(),
                          want: kind == '교환' ? want.text.trim() : '',
                          text: text.text.trim(),
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) toast(context, '등록했어요! +5P 🎉');
                      } catch (e) {
                        setD(() => saving = false);
                        if (ctx.mounted) toast(ctx, '등록 실패: $e');
                      }
                    },
              child: Text(saving ? '등록 중…' : '등록'),
            ),
          ],
        ),
      ),
    );
    item.dispose();
    want.dispose();
    text.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.region.isEmpty) {
      return const RegionRequired(
          message: '내 동네를 설정하면\n같은 동네 자취생과 재료를 나누고 바꿀 수 있어요!');
    }
    final me = CommunityService.instance.uid;
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _stream,
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(child: Text('불러오지 못했어요\n${snap.error}'));
        }
        if (!snap.hasData) return const LoadingView();
        final list = snap.data!.where((s) {
          if (_onlyMyRegion && s['region'] != widget.region) return false;
          if (_kind != '전체' && s['kind'] != _kind) return false;
          if (_hideDone && s['status'] == '완료') return false;
          return true;
        }).toList();

        return MaxWidth(
          width: 700,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 40),
            children: [
              FilledButton.icon(
                onPressed: _write,
                icon: const Icon(Icons.edit),
                label: Text('${widget.region}에 나눔·교환 글쓰기'),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  FilterChip(
                    label: Text('📍 ${widget.region}만'),
                    selected: _onlyMyRegion,
                    onSelected: (v) => setState(() => _onlyMyRegion = v),
                  ),
                  for (final k in ['전체', ..._kinds])
                    ChoiceChip(
                      label: Text(k),
                      selected: _kind == k,
                      onSelected: (_) => setState(() => _kind = k),
                    ),
                  FilterChip(
                    label: const Text('완료 숨기기'),
                    selected: _hideDone,
                    onSelected: (v) => setState(() => _hideDone = v),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (list.isEmpty)
                const EmptyView(
                    emoji: '🥕', message: '아직 글이 없어요.\n남는 재료를 이웃과 나눠 보세요!'),
              for (final s in list) _shareCard(context, s, me),
            ],
          ),
        );
      },
    );
  }

  Widget _shareCard(BuildContext context, Map<String, dynamic> s, String me) {
    final done = s['status'] == '완료';
    final mine = s['uid'] == me;
    final id = '${s['docId']}';
    final kind = '${s['kind'] ?? '나눔'}';
    return Opacity(
      opacity: done ? 0.5 : 1,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: _kindColor(kind),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(kind,
                        style: const TextStyle(
                            color: Colors.white, fontWeight: FontWeight.bold)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('${s['item'] ?? ''}',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 16)),
                  ),
                  Chip(
                    label: Text(done ? '완료' : '진행중'),
                    visualDensity: VisualDensity.compact,
                  ),
                  if (mine)
                    PopupMenuButton<String>(
                      onSelected: (v) {
                        if (v == 'delete') {
                          CommunityService.instance.deleteShare(id);
                        } else {
                          CommunityService.instance.setShareStatus(id, v);
                        }
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem(
                            value: done ? '진행중' : '완료',
                            child: Text(done ? '진행중으로 변경' : '완료 처리')),
                        const PopupMenuItem(value: 'delete', child: Text('삭제')),
                      ],
                    ),
                ],
              ),
              if ('${s['want'] ?? ''}'.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('🔁 원하는 재료: ${s['want']}'),
                ),
              if ('${s['text'] ?? ''}'.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('${s['text']}'),
                ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${s['name'] ?? ''} · 📍 ${s['region'] ?? ''} · ${timeAgo(s['createdAt'])}',
                      style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.outline),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => showComments(context,
                        col: 'shares', id: id, title: '${s['item']}'),
                    icon: const Icon(Icons.chat_bubble_outline, size: 18),
                    label: Text('연락하기 ${toI(s['commentCount'])}'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ================= G. 포인트 랭킹 =================
class RankingTab extends StatefulWidget {
  final String region;
  const RankingTab({super.key, required this.region});
  @override
  State<RankingTab> createState() => _RankingTabState();
}

class _RankingTabState extends State<RankingTab> {
  bool _local = true;
  Stream<List<Map<String, dynamic>>>? _stream;
  String _boundKey = '';

  Stream<List<Map<String, dynamic>>> _streamFor() {
    final key = _local ? 'local:${widget.region}' : 'all';
    if (_stream == null || key != _boundKey) {
      _boundKey = key;
      _stream = _local
          ? CommunityService.instance.watchRegionRanking(widget.region)
          : CommunityService.instance.watchTopRanking();
    }
    return _stream!;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final me = CommunityService.instance.uid;
    return MaxWidth(
      width: 700,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: SegmentedButton<bool>(
              segments: [
                ButtonSegment(
                    value: true,
                    label: Text(widget.region.isEmpty
                        ? '📍 우리 동네'
                        : '📍 ${widget.region}')),
                const ButtonSegment(value: false, label: Text('🌏 전체')),
              ],
              selected: {_local},
              onSelectionChanged: (v) => setState(() => _local = v.first),
            ),
          ),
          Expanded(
            child: (_local && widget.region.isEmpty)
                ? const RegionRequired(message: '내 동네를 설정하면\n동네 요리왕 순위를 볼 수 있어요!')
                : StreamBuilder<List<Map<String, dynamic>>>(
                    stream: _streamFor(),
                    builder: (context, snap) {
                      if (snap.hasError) {
                        return Center(child: Text('${snap.error}'));
                      }
                      if (!snap.hasData) return const LoadingView();
                      final list = snap.data!;
                      if (list.isEmpty) {
                        return const EmptyView(message: '아직 랭킹이 없어요');
                      }
                      return ListView.builder(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 40),
                        itemCount: list.length,
                        itemBuilder: (context, i) {
                          final p = list[i];
                          final pts = toI(p['points']);
                          final isMe = p['docId'] == me;
                          final medal = i < 3 ? ['🥇', '🥈', '🥉'][i] : '${i + 1}';
                          return Card(
                            color: isMe
                                ? theme.colorScheme.primaryContainer
                                : null,
                            child: ListTile(
                              leading: SizedBox(
                                width: 36,
                                child: Center(
                                  child: Text(medal,
                                      style: const TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.bold)),
                                ),
                              ),
                              title: Text(
                                  '${p['name'] ?? ''}${isMe ? ' (나)' : ''}'),
                              subtitle: Text(
                                  '${levelOf(pts).label} · 🔥 ${toI(p['streak'])}일 · 인증 ${toI(p['certCount'])}회${_local ? '' : ' · ${p['region'] ?? ''}'}'),
                              trailing: Text('${pts}P',
                                  style: theme.textTheme.titleMedium
                                      ?.copyWith(fontWeight: FontWeight.bold)),
                            ),
                          );
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
