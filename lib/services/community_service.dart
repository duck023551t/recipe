import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/game.dart';
import '../models/recipe.dart';
import '../widgets/common.dart';

/// 인증 결과
class CertResult {
  final int gained;
  final List<String> reasons;
  final int streak;
  final int beforePoints;
  CertResult(this.gained, this.reasons, this.streak, this.beforePoints);
  int get afterPoints => beforePoints + gained;
  bool get levelUp => levelOf(afterPoints).min != levelOf(beforePoints).min;
}

/// Firestore 구조 (공개 데이터)
/// profiles/{uid}                 { name, region, points, streak, maxStreak, lastCertDate,
///                                  certCount, certRecipeIds[], shareCount, themeIndex }
/// posts/{id}                     요리 인증 피드 { uid, name, region, levelEmoji, recipeId,
///                                  recipeName, recipeImage, kcal, review, likes[], likeCount, commentCount }
/// shares/{id}                    재료 나눔·교환 { uid, name, region, kind, item, want, text, status }
/// {posts|shares}/{id}/comments/{cid}
class CommunityService {
  CommunityService._();
  static final CommunityService instance = CommunityService._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;
  User get _me => FirebaseAuth.instance.currentUser!;
  String get uid => _me.uid;

  DocumentReference<Map<String, dynamic>> get _myProfile =>
      _db.collection('profiles').doc(uid);
  CollectionReference<Map<String, dynamic>> get _profiles =>
      _db.collection('profiles');
  CollectionReference<Map<String, dynamic>> get _posts =>
      _db.collection('posts');
  CollectionReference<Map<String, dynamic>> get _shares =>
      _db.collection('shares');

  // ---------- 공개 프로필 ----------
  Future<void> ensureProfile() async {
    final snap = await _myProfile.get();
    if (snap.exists && '${snap.data()?['name'] ?? ''}'.isNotEmpty) return;
    var name = _me.displayName ?? '';
    if (name.isEmpty) {
      final u = await _db.collection('users').doc(uid).get();
      name = '${u.data()?['name'] ?? ''}';
    }
    if (name.isEmpty) name = (_me.email ?? '자취생').split('@').first;
    await _myProfile.set({
      'uid': uid,
      'name': name,
      'points': FieldValue.increment(0),
    }, SetOptions(merge: true));
  }

  Stream<Map<String, dynamic>> watchMyProfile() =>
      _myProfile.snapshots().map((s) => s.data() ?? <String, dynamic>{});

  Future<Map<String, dynamic>> getMyProfile() async =>
      (await _myProfile.get()).data() ?? <String, dynamic>{};

  Future<void> setRegion(String region) =>
      _myProfile.set({'region': region}, SetOptions(merge: true));

  Future<void> setTheme(int index) =>
      _myProfile.set({'themeIndex': index}, SetOptions(merge: true));

  // ---------- A. 요리 인증 + 마일리지 ----------
  Future<CertResult> certify({
    required Recipe recipe,
    required String review,
    required bool shareToFeed,
  }) async {
    final now = DateTime.now();
    final today = ymd(now);
    final yesterday = ymd(now.subtract(const Duration(days: 1)));
    final p = await getMyProfile();

    final before = toI(p['points']);
    final last = '${p['lastCertDate'] ?? ''}';
    final already = last == today;
    var streak = toI(p['streak']);
    final certIds = List<String>.from((p['certRecipeIds'] as List?) ?? []);

    var gained = 0;
    final reasons = <String>[];
    if (!already) {
      streak = last == yesterday ? streak + 1 : 1;
      gained += 10;
      reasons.add('오늘의 요리 인증 +10');
      if (streak >= 7) {
        gained += 10;
        reasons.add('🔥 $streak일 연속 인증 +10');
      } else if (streak >= 3) {
        gained += 5;
        reasons.add('🔥 $streak일 연속 인증 +5');
      }
    }
    final isNew = !certIds.contains(recipe.id);
    if (isNew) {
      gained += 5;
      reasons.add('🧭 새 요리 도전 +5');
    }
    if (already) reasons.add('오늘 출석 포인트는 이미 받았어요 (하루 1회)');

    await _myProfile.set({
      'points': FieldValue.increment(gained),
      'certCount': FieldValue.increment(1),
      'streak': streak,
      'maxStreak': max(toI(p['maxStreak']), streak),
      'lastCertDate': today,
      'certRecipeIds': FieldValue.arrayUnion([recipe.id]),
    }, SetOptions(merge: true));

    if (shareToFeed) {
      await _posts.add({
        'uid': uid,
        'name': '${p['name'] ?? _me.displayName ?? '자취생'}',
        'region': '${p['region'] ?? ''}',
        'levelEmoji': levelOf(before + gained).emoji,
        'recipeId': recipe.id,
        'recipeName': recipe.name,
        'recipeImage': recipe.image,
        'kcal': recipe.kcal,
        'review': review,
        'streak': streak,
        'likes': <String>[],
        'likeCount': 0,
        'commentCount': 0,
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
    return CertResult(gained, reasons, streak, before);
  }

  // ---------- B. 인증 피드 ----------
  Stream<List<Map<String, dynamic>>> watchPosts() => _posts
      .orderBy('createdAt', descending: true)
      .limit(150)
      .snapshots()
      .map(_withId);

  Future<void> toggleLike(String postId, bool liked) =>
      _posts.doc(postId).update({
        'likes': liked
            ? FieldValue.arrayRemove([uid])
            : FieldValue.arrayUnion([uid]),
        'likeCount': FieldValue.increment(liked ? -1 : 1),
      });

  Future<void> deletePost(String id) => _posts.doc(id).delete();

  // ---------- C. 재료 나눔·교환 ----------
  Stream<List<Map<String, dynamic>>> watchShares() => _shares
      .orderBy('createdAt', descending: true)
      .limit(150)
      .snapshots()
      .map(_withId);

  Future<void> addShare({
    required String kind,
    required String item,
    required String want,
    required String text,
  }) async {
    final p = await getMyProfile();
    final region = '${p['region'] ?? ''}';
    if (region.isEmpty) throw Exception('먼저 내 동네를 설정해 주세요');
    await _shares.add({
      'uid': uid,
      'name': '${p['name'] ?? '자취생'}',
      'region': region,
      'kind': kind,
      'item': item,
      'want': want,
      'text': text,
      'status': '진행중',
      'commentCount': 0,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await _myProfile.set({
      'shareCount': FieldValue.increment(1),
      'points': FieldValue.increment(5),
    }, SetOptions(merge: true));
  }

  Future<void> setShareStatus(String id, String status) =>
      _shares.doc(id).update({'status': status});

  Future<void> deleteShare(String id) => _shares.doc(id).delete();

  // ---------- 댓글 (posts / shares 공용) ----------
  Stream<List<Map<String, dynamic>>> watchComments(String col, String id) =>
      _db
          .collection(col)
          .doc(id)
          .collection('comments')
          .orderBy('createdAt')
          .snapshots()
          .map(_withId);

  Future<void> addComment(String col, String id, String text) async {
    final p = await getMyProfile();
    final parent = _db.collection(col).doc(id);
    final batch = _db.batch();
    batch.set(parent.collection('comments').doc(), {
      'uid': uid,
      'name': '${p['name'] ?? '자취생'}',
      'text': text,
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.update(parent, {'commentCount': FieldValue.increment(1)});
    await batch.commit();
  }

  Future<void> deleteComment(String col, String id, String commentId) async {
    final parent = _db.collection(col).doc(id);
    final batch = _db.batch();
    batch.delete(parent.collection('comments').doc(commentId));
    batch.update(parent, {'commentCount': FieldValue.increment(-1)});
    await batch.commit();
  }

  // ---------- G. 포인트 랭킹 ----------
  Stream<List<Map<String, dynamic>>> watchRegionRanking(String region) =>
      _profiles.where('region', isEqualTo: region).snapshots().map((s) {
        final list = _withId(s);
        list.sort((a, b) => toI(b['points']).compareTo(toI(a['points'])));
        return list.take(50).toList();
      });

  Stream<List<Map<String, dynamic>>> watchTopRanking() => _profiles
      .orderBy('points', descending: true)
      .limit(50)
      .snapshots()
      .map(_withId);

  List<Map<String, dynamic>> _withId(QuerySnapshot<Map<String, dynamic>> s) =>
      s.docs.map((d) => {...d.data(), 'docId': d.id}).toList();
}
