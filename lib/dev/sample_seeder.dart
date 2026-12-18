import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/recipe.dart';
import '../services/recipe_api.dart';

/// 커뮤니티 시연용 샘플 데이터 (개발 모드에서만 버튼 노출)
/// 모든 문서에 sample: true 를 넣어 나중에 한 번에 지울 수 있게 함.
class SampleSeeder {
  static final _db = FirebaseFirestore.instance;
  static const _home = '서울 성동구';

  // (uid, 이름, 동네, 포인트, 현재연속, 최고연속, 인증수, 나눔수)
  static const _users = [
    ('sample_01', '왕십리 요리왕', _home, 520, 12, 15, 41, 4),
    ('sample_02', '성수 자취3년차', _home, 365, 6, 9, 30, 2),
    ('sample_03', '옥수동 집밥러', _home, 240, 4, 7, 19, 3),
    ('sample_04', '행당 새내기', _home, 130, 2, 3, 11, 1),
    ('sample_05', '금호 다이어터', _home, 85, 1, 4, 7, 0),
    ('sample_06', '한양대 라면탈출', _home, 40, 1, 2, 3, 1),
    ('sample_07', '응봉산 산책러', _home, 15, 0, 1, 1, 0),
    ('sample_08', '망원동 쿡방러', '서울 마포구', 610, 14, 20, 52, 5),
    ('sample_09', '판교 퇴근요리', '경기 성남시', 455, 8, 11, 37, 2),
    ('sample_10', '해운대 자취생', '부산', 300, 3, 6, 24, 1),
    ('sample_11', '관악 고시생', '서울 관악구', 210, 5, 5, 16, 2),
  ];

  static const _reviews = [
    '생각보다 너무 쉬워서 놀람! 15분 컷',
    '간장 반만 넣었는데도 충분히 맛있어요',
    '자취방 원룸 인덕션으로도 가능합니다 👍',
    '다이어트 중인데 칼로리 낮아서 저녁으로 딱',
    '냉장고에 남은 두부 처리 성공 ㅎㅎ',
    '엄마 맛까지는 아니지만 80점!',
    '양념 비율 그대로 하면 실패 없음',
    '내일 도시락으로도 싸갈 예정',
    '다음엔 고춧가루 조금 더 넣어볼게요',
    '사진이랑 비슷하게 나와서 뿌듯',
    '설거지 거리 적어서 자취생 강추',
    '나트륨 낮은데도 싱겁지 않아요',
    '룸메가 맛있다고 또 해달래요',
    '재료 3개로 끝! 이게 되네',
  ];

  static const _comments = [
    '오 맛있어 보여요!',
    '저도 내일 해봐야겠다',
    '레시피 저장했어요 👍',
    '연속 인증 대단하세요 🔥',
    '꿀팁 감사합니다',
    '비주얼 미쳤다',
  ];

  // (작성자, 종류, 재료, 원하는 재료, 내용, 상태, 몇 시간 전)
  static const _shares = [
    ('sample_02', '나눔', '양파 3개', '', '혼자 다 못 먹어서 나눠요. 성수역 2번 출구 근처에서 드릴 수 있어요', '진행중', 2),
    ('sample_01', '교환', '계란 5알', '두부 1모', '계란 한 판 샀는데 너무 많아요. 두부랑 바꾸실 분!', '진행중', 5),
    ('sample_04', '구해요', '대파 반 단', '', '찌개 끓이는데 대파가 없어요ㅠ 커피 한 잔 사드릴게요', '진행중', 1),
    ('sample_03', '나눔', '엄마표 김치 1/4포기', '', '본가에서 너무 많이 받아왔어요. 통 가져오시면 덜어드려요', '진행중', 20),
    ('sample_06', '교환', '감자 4개', '당근 2개', '카레 하려다 당근이 없어서요. 왕십리역 근처', '진행중', 30),
    ('sample_01', '나눔', '냉동 닭가슴살 5팩', '', '대용량으로 샀는데 냉동실이 꽉 찼어요', '완료', 50),
    ('sample_05', '구해요', '간장 조금 (100ml 정도)', '', '작은 병 사기 아까워서요… 빈 병 가져갈게요', '진행중', 8),
    ('sample_02', '교환', '우유 1L (유통기한 12/21)', '요거트', '우유 안 마시게 돼서 요거트로 바꿔요', '진행중', 12),
    ('sample_08', '나눔', '애호박 2개', '', '망원시장에서 너무 많이 샀어요', '진행중', 6),
    ('sample_11', '교환', '라면 5봉', '쌀 1kg', '고시원 탈출 기념 건강식 도전합니다', '진행중', 26),
  ];

  static Future<String> seed() async {
    final all = await RecipeApi.instance.loadAll();
    final pool = all.where((r) => r.image.isNotEmpty).toList();
    if (pool.isEmpty) throw Exception('레시피 데이터가 없어요');
    final rand = Random(1218);
    Recipe pick() => pool[rand.nextInt(pool.length)];
    final now = DateTime.now();
    final uids = _users.map((u) => u.$1).toList();
    final names = {for (final u in _users) u.$1: u.$2};
    final regionOf = {for (final u in _users) u.$1: u.$3};

    var batch = _db.batch();
    var ops = 0;
    Future<void> flushIfNeeded() async {
      if (ops >= 400) {
        await batch.commit();
        batch = _db.batch();
        ops = 0;
      }
    }

    // 1) 공개 프로필 (랭킹)
    for (final u in _users) {
      batch.set(_db.collection('profiles').doc(u.$1), {
        'uid': u.$1,
        'name': u.$2,
        'region': u.$3,
        'points': u.$4,
        'streak': u.$5,
        'maxStreak': u.$6,
        'certCount': u.$7,
        'shareCount': u.$8,
        'certRecipeIds': [for (var i = 0; i < min(u.$7, 8); i++) pick().id],
        'lastCertDate': '',
        'sample': true,
      });
      ops++;
    }

    // 2) 요리 인증 피드 (최근 6일, 성동구 위주)
    const posters = [
      'sample_01', 'sample_02', 'sample_03', 'sample_01', 'sample_04',
      'sample_05', 'sample_02', 'sample_08', 'sample_03', 'sample_06',
      'sample_09', 'sample_01', 'sample_07', 'sample_11',
    ];
    // 인기 요리 순위가 생기도록 일부 레시피는 여러 번 인증
    final popular = [pick(), pick()];
    for (var i = 0; i < posters.length; i++) {
      final uid = posters[i];
      final r = i % 4 == 0 ? popular[0] : (i % 5 == 1 ? popular[1] : pick());
      final likers = (List.of(uids)..shuffle(rand))
          .where((x) => x != uid)
          .take(rand.nextInt(7))
          .toList();
      final commenters = (List.of(uids)..shuffle(rand))
          .where((x) => x != uid)
          .take(rand.nextInt(3))
          .toList();
      final ref = _db.collection('posts').doc();
      final created = now.subtract(Duration(hours: 1 + i * 9 + rand.nextInt(5)));
      final level = _levelEmoji(_users.firstWhere((u) => u.$1 == uid).$4);
      batch.set(ref, {
        'uid': uid,
        'name': names[uid],
        'region': regionOf[uid],
        'levelEmoji': level,
        'recipeId': r.id,
        'recipeName': r.name,
        'recipeImage': r.image,
        'kcal': r.kcal,
        'review': _reviews[i % _reviews.length],
        'streak': _users.firstWhere((u) => u.$1 == uid).$5,
        'likes': likers,
        'likeCount': likers.length,
        'commentCount': commenters.length,
        'createdAt': Timestamp.fromDate(created),
        'sample': true,
      });
      ops++;
      for (var c = 0; c < commenters.length; c++) {
        batch.set(ref.collection('comments').doc(), {
          'uid': commenters[c],
          'name': names[commenters[c]],
          'text': _comments[rand.nextInt(_comments.length)],
          'createdAt':
              Timestamp.fromDate(created.add(Duration(minutes: 10 + c * 17))),
          'sample': true,
        });
        ops++;
      }
      await flushIfNeeded();
    }

    // 3) 재료 나눔·교환
    const shareReplies = [
      '혹시 아직 가능할까요?',
      '저 오늘 저녁에 받으러 가도 될까요?',
      '교환 원해요! 댓글 확인 부탁드려요',
    ];
    for (final s in _shares) {
      final ref = _db.collection('shares').doc();
      final created = now.subtract(Duration(hours: s.$7));
      final repliers = (List.of(uids)..shuffle(rand))
          .where((x) => x != s.$1 && regionOf[x] == regionOf[s.$1])
          .take(rand.nextInt(3))
          .toList();
      batch.set(ref, {
        'uid': s.$1,
        'name': names[s.$1],
        'region': regionOf[s.$1],
        'kind': s.$2,
        'item': s.$3,
        'want': s.$4,
        'text': s.$5,
        'status': s.$6,
        'commentCount': repliers.length,
        'createdAt': Timestamp.fromDate(created),
        'sample': true,
      });
      ops++;
      for (var c = 0; c < repliers.length; c++) {
        batch.set(ref.collection('comments').doc(), {
          'uid': repliers[c],
          'name': names[repliers[c]],
          'text': shareReplies[c % shareReplies.length],
          'createdAt':
              Timestamp.fromDate(created.add(Duration(minutes: 20 + c * 30))),
          'sample': true,
        });
        ops++;
      }
      await flushIfNeeded();
    }

    await batch.commit();
    return '샘플 사용자 ${_users.length}명, 인증글 ${posters.length}개, 나눔글 ${_shares.length}개를 넣었어요';
  }

  /// sample: true 인 문서 전부 삭제
  static Future<String> clear() async {
    var count = 0;
    for (final col in ['posts', 'shares']) {
      final snap =
          await _db.collection(col).where('sample', isEqualTo: true).get();
      for (final d in snap.docs) {
        final cs = await d.reference.collection('comments').get();
        for (final c in cs.docs) {
          await c.reference.delete();
        }
        await d.reference.delete();
        count++;
      }
    }
    final profiles =
        await _db.collection('profiles').where('sample', isEqualTo: true).get();
    for (final d in profiles.docs) {
      await d.reference.delete();
      count++;
    }
    return '샘플 문서 $count개를 지웠어요';
  }

  static String _levelEmoji(int p) => p >= 600
      ? '🏆'
      : p >= 300
          ? '👨‍🍳'
          : p >= 150
              ? '🥘'
              : p >= 50
                  ? '🍳'
                  : '🥚';
}
