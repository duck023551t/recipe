import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../config.dart';

class AuthService {
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  static User? get user => _auth.currentUser;

  /// 회원가입: 이메일 / 비밀번호 / 이름
  static Future<void> signUp({
    required String email,
    required String password,
    required String name,
  }) async {
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final u = cred.user!;
    await u.updateDisplayName(name.trim());
    try {
      await FirebaseFirestore.instance.collection('users').doc(u.uid).set({
        'email': email.trim(),
        'name': name.trim(),
        'goalKcal': AppConfig.defaultGoalKcal,
        'pantry': <String>[],
        'createdAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      // 커뮤니티·랭킹용 공개 프로필
      await FirebaseFirestore.instance.collection('profiles').doc(u.uid).set({
        'uid': u.uid,
        'name': name.trim(),
        'points': 0,
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('프로필 저장 실패: $e');
    }
  }

  static Future<void> signIn({
    required String email,
    required String password,
  }) =>
      _auth.signInWithEmailAndPassword(email: email.trim(), password: password);

  static Future<void> signOut() => _auth.signOut();

  /// Firebase 오류 → 한국어 안내
  static String message(Object e) {
    if (e is FirebaseAuthException) {
      switch (e.code) {
        case 'email-already-in-use':
          return '이미 가입된 이메일입니다. 로그인해 주세요.';
        case 'invalid-email':
          return '이메일 형식이 올바르지 않습니다.';
        case 'weak-password':
          return '비밀번호는 6자 이상이어야 합니다.';
        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-credential':
          return '이메일 또는 비밀번호가 올바르지 않습니다.';
        case 'too-many-requests':
          return '시도가 너무 많습니다. 잠시 후 다시 시도해 주세요.';
        case 'operation-not-allowed':
          return 'Firebase 콘솔에서 이메일/비밀번호 로그인을 사용 설정해 주세요.';
        case 'network-request-failed':
          return '네트워크 연결을 확인해 주세요.';
        default:
          return '오류(${e.code}): ${e.message}';
      }
    }
    return '오류: $e';
  }
}
