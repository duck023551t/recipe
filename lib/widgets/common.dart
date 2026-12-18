import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../models/recipe.dart';
import '../screens/recipe_detail_screen.dart';
import '../services/db_service.dart';
import '../services/recipe_api.dart';

// ---------- 공통 유틸 ----------
String ymd(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];
String weekdayKo(DateTime d) => _weekdays[d.weekday - 1];
String prettyDate(DateTime d) => '${d.month}월 ${d.day}일 (${weekdayKo(d)})';

String fmt(double v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

double toD(dynamic v) =>
    v is num ? v.toDouble() : (double.tryParse('${v ?? ''}') ?? 0);

int toI(dynamic v) => toD(v).toInt();

/// 이름 첫 글자 (아바타용)
String initial(dynamic name) {
  final s = '${name ?? ''}'.trim();
  return s.isEmpty ? '?' : s.characters.first;
}

/// Firestore Timestamp → "n분 전"
String timeAgo(dynamic t) {
  if (t is! Timestamp) return '방금';
  final d = t.toDate();
  final diff = DateTime.now().difference(d);
  if (diff.inMinutes < 1) return '방금';
  if (diff.inMinutes < 60) return '${diff.inMinutes}분 전';
  if (diff.inHours < 24) return '${diff.inHours}시간 전';
  if (diff.inDays < 7) return '${diff.inDays}일 전';
  return '${d.month}/${d.day}';
}

void toast(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
}

void openDetail(BuildContext context, Recipe r) {
  Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => RecipeDetailScreen(recipe: r)),
  );
}

Future<void> openRecipeById(BuildContext context, String id) async {
  final r = await RecipeApi.instance.findById(id);
  if (!context.mounted) return;
  if (r == null) {
    toast(context, '레시피 정보를 찾을 수 없어요');
    return;
  }
  openDetail(context, r);
}

Future<void> toggleFavorite(BuildContext context, Recipe r, bool isFav) async {
  try {
    await DbService.instance.toggleFavorite(r, isFav);
    if (context.mounted) {
      toast(context, isFav ? '즐겨찾기에서 뺐어요' : '즐겨찾기에 담았어요 ❤️');
    }
  } catch (e) {
    if (context.mounted) toast(context, '저장 실패: $e');
  }
}

// ---------- 공통 위젯 ----------
class NetImage extends StatelessWidget {
  final String url;
  final BoxFit fit;
  final double? width, height;
  const NetImage({
    super.key,
    required this.url,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: width,
      height: height,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      alignment: Alignment.center,
      child: const Text('🍽️', style: TextStyle(fontSize: 28)),
    );
    if (url.isEmpty) return placeholder;
    return Image.network(
      url,
      key: ValueKey(url), // URL이 바뀌면 이미지 위젯을 새로 만들어 웹에서 사진이 남는 문제 방지
      width: width,
      height: height,
      fit: fit,
      // 웹에서 외부 이미지 CORS 우회 (Flutter 3.29+)
      webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
      errorBuilder: (_, __, ___) => placeholder,
    );
  }
}

class LoadingView extends StatelessWidget {
  final String message;
  const LoadingView({super.key, this.message = '불러오는 중…'});
  @override
  Widget build(BuildContext context) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(message),
          ],
        ),
      );
}

class ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const ErrorView({super.key, required this.message, required this.onRetry});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('😥', style: TextStyle(fontSize: 48)),
              const SizedBox(height: 12),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('다시 시도'),
              ),
            ],
          ),
        ),
      );
}

class EmptyView extends StatelessWidget {
  final String emoji;
  final String message;
  const EmptyView({super.key, this.emoji = '🥲', required this.message});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 16),
        child: Column(
          children: [
            Text(emoji, style: const TextStyle(fontSize: 44)),
            const SizedBox(height: 8),
            Text(message,
                textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).colorScheme.outline)),
          ],
        ),
      );
}

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 8),
        child: Row(
          children: [
            Expanded(
              child: Text(text,
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold)),
            ),
            if (trailing != null) trailing!,
          ],
        ),
      );
}

/// 화면이 넓을 때 가운데 정렬 + 최대 폭 제한
class MaxWidth extends StatelessWidget {
  final double width;
  final Widget child;
  const MaxWidth({super.key, this.width = 820, required this.child});
  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: width),
          child: child,
        ),
      );
}
