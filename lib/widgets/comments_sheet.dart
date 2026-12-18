import 'package:flutter/material.dart';

import '../services/community_service.dart';
import 'common.dart';

/// 댓글 시트 (col: 'posts' 또는 'shares')
Future<void> showComments(BuildContext context,
    {required String col, required String id, required String title}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: _CommentsBody(col: col, id: id, title: title),
    ),
  );
}

class _CommentsBody extends StatefulWidget {
  final String col, id, title;
  const _CommentsBody(
      {required this.col, required this.id, required this.title});
  @override
  State<_CommentsBody> createState() => _CommentsBodyState();
}

class _CommentsBodyState extends State<_CommentsBody> {
  final _input = TextEditingController();
  late final Stream<List<Map<String, dynamic>>> _stream =
      CommunityService.instance.watchComments(widget.col, widget.id);
  bool _sending = false;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final t = _input.text.trim();
    if (t.isEmpty) return;
    setState(() => _sending = true);
    try {
      await CommunityService.instance.addComment(widget.col, widget.id, t);
      _input.clear();
    } catch (e) {
      if (mounted) toast(context, '댓글 실패: $e');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = CommunityService.instance.uid;
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.65,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text('💬 ${widget.title}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium),
          ),
          const Divider(),
          Expanded(
            child: StreamBuilder<List<Map<String, dynamic>>>(
              stream: _stream,
              builder: (context, snap) {
                final list = snap.data ?? [];
                if (list.isEmpty) {
                  return const EmptyView(emoji: '💬', message: '첫 댓글을 남겨 보세요');
                }
                return ListView.builder(
                  itemCount: list.length,
                  itemBuilder: (context, i) {
                    final c = list[i];
                    final mine = c['uid'] == me;
                    return ListTile(
                      dense: true,
                      leading: CircleAvatar(
                        radius: 16,
                        child: Text(initial(c['name'])),
                      ),
                      title: Text('${c['name'] ?? ''} · ${timeAgo(c['createdAt'])}',
                          style: const TextStyle(fontSize: 12)),
                      subtitle: Text('${c['text'] ?? ''}',
                          style: const TextStyle(fontSize: 14)),
                      trailing: mine
                          ? IconButton(
                              icon: const Icon(Icons.close, size: 18),
                              onPressed: () => CommunityService.instance
                                  .deleteComment(
                                      widget.col, widget.id, '${c['docId']}'),
                            )
                          : null,
                    );
                  },
                );
              },
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      decoration: const InputDecoration(
                        hintText: '댓글 입력',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _sending ? null : _send,
                    icon: const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
