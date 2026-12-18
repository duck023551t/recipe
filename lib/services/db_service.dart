import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/recipe.dart';

/// Firestore 구조
/// users/{uid}                       { email, name, goalKcal, pantry[] }
/// users/{uid}/favorites/{recipeId}  즐겨찾기
/// users/{uid}/notes/{recipeId}      { memo, rating, cookedCount }
/// users/{uid}/meals/{autoId}        { date, slot, recipeId, name, kcal, ... }
class DbService {
  DbService._();
  static final DbService instance = DbService._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  String get _uid => FirebaseAuth.instance.currentUser!.uid;
  DocumentReference<Map<String, dynamic>> get _user =>
      _db.collection('users').doc(_uid);
  CollectionReference<Map<String, dynamic>> get _favorites =>
      _user.collection('favorites');
  CollectionReference<Map<String, dynamic>> get _notes =>
      _user.collection('notes');
  CollectionReference<Map<String, dynamic>> get _meals =>
      _user.collection('meals');

  // ---------- 프로필 ----------
  Stream<Map<String, dynamic>> watchProfile() =>
      _user.snapshots().map((s) => s.data() ?? <String, dynamic>{});

  Future<Map<String, dynamic>> getProfile() async =>
      (await _user.get()).data() ?? <String, dynamic>{};

  Future<void> setGoalKcal(int kcal) =>
      _user.set({'goalKcal': kcal}, SetOptions(merge: true));

  Future<void> setPantry(List<String> items) =>
      _user.set({'pantry': items}, SetOptions(merge: true));

  /// 장보기 체크 상태 저장
  Future<void> setShoppingChecked(List<String> keys) =>
      _user.set({'shoppingChecked': keys}, SetOptions(merge: true));

  /// 산 재료를 냉장고에 넣기
  Future<void> addToPantry(List<String> items) => _user.set({
        'pantry': FieldValue.arrayUnion(items),
        'shoppingChecked': <String>[],
      }, SetOptions(merge: true));

  // ---------- 즐겨찾기 ----------
  Stream<Set<String>> watchFavoriteIds() =>
      _favorites.snapshots().map((s) => s.docs.map((d) => d.id).toSet());

  Stream<List<Map<String, dynamic>>> watchFavorites() =>
      _favorites.snapshots().map((s) {
        final list = s.docs.map((d) => {...d.data(), 'docId': d.id}).toList();
        list.sort((a, b) => _ms(b['savedAt']).compareTo(_ms(a['savedAt'])));
        return list;
      });

  Future<void> toggleFavorite(Recipe r, bool isFav) async {
    if (isFav) {
      await _favorites.doc(r.id).delete();
    } else {
      await _favorites.doc(r.id).set({
        ...r.toSummary(),
        'savedAt': FieldValue.serverTimestamp(),
      });
    }
  }

  Future<void> removeFavorite(String recipeId) =>
      _favorites.doc(recipeId).delete();

  // ---------- 메모 / 별점 / 만들어본 횟수 ----------
  Future<Map<String, dynamic>> getNote(String recipeId) async =>
      (await _notes.doc(recipeId).get()).data() ?? <String, dynamic>{};

  Stream<Map<String, dynamic>> watchNote(String recipeId) => _notes
      .doc(recipeId)
      .snapshots()
      .map((s) => s.data() ?? <String, dynamic>{});

  Stream<List<Map<String, dynamic>>> watchNotes() =>
      _notes.snapshots().map((s) {
        final list = s.docs.map((d) => {...d.data(), 'docId': d.id}).toList();
        list.sort((a, b) => _ms(b['updatedAt']).compareTo(_ms(a['updatedAt'])));
        return list;
      });

  Future<void> saveNote(Recipe r, {required String memo, required int rating}) =>
      _notes.doc(r.id).set({
        'name': r.name,
        'image': r.thumb,
        'memo': memo,
        'rating': rating,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

  Future<void> addCooked(Recipe r) => _notes.doc(r.id).set({
        'name': r.name,
        'image': r.thumb,
        'cookedCount': FieldValue.increment(1),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

  Future<void> deleteNote(String recipeId) => _notes.doc(recipeId).delete();

  // ---------- 식단 ----------
  Future<void> addMeal(Recipe r, String date, String slot) => _meals.add({
        ...r.toSummary(),
        'date': date,
        'slot': slot,
        'createdAt': FieldValue.serverTimestamp(),
      });

  Future<void> deleteMeal(String docId) => _meals.doc(docId).delete();

  Stream<List<Map<String, dynamic>>> watchMealsOn(String date) => _meals
      .where('date', isEqualTo: date)
      .snapshots()
      .map(_withDocId);

  Stream<List<Map<String, dynamic>>> watchMealsBetween(
          String start, String end) =>
      _meals
          .where('date', isGreaterThanOrEqualTo: start)
          .where('date', isLessThanOrEqualTo: end)
          .snapshots()
          .map(_withDocId);

  List<Map<String, dynamic>> _withDocId(
          QuerySnapshot<Map<String, dynamic>> s) =>
      s.docs.map((d) => {...d.data(), 'docId': d.id}).toList();

  static int _ms(dynamic t) => t is Timestamp
      ? t.millisecondsSinceEpoch
      : DateTime.now().millisecondsSinceEpoch + 1;
}
