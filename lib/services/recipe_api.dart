import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;

import '../config.dart';
import '../models/recipe.dart';

class ApiKeyException implements Exception {
  final String message;
  ApiKeyException(this.message);
  @override
  String toString() => message;
}

/// 식품안전나라 조리식품 레시피 DB 호출
/// URL: http://openapi.foodsafetykorea.go.kr/api/{키}/COOKRCP01/json/{시작}/{끝}
///
/// 웹(특히 https 인 GitHub Pages)에서는 http 혼합 콘텐츠 차단 + CORS 문제가 있어
/// ① https 직접 호출 → ② CORS 프록시 3종 → ③ assets 에 저장한 API 응답 순서로 시도한다.
/// 프록시가 가끔 실패하므로 200건씩 나눠 받고, 실패한 묶음은 자동 재시도한다.
class RecipeApi {
  RecipeApi._();
  static final RecipeApi instance = RecipeApi._();

  static const _chunk = 200;
  static const _maxRows = 1400; // 전체 약 1,100여 건 + 여유

  List<Recipe>? _cache;
  Future<List<Recipe>>? _loading;
  String sourceLabel = '';

  /// 일부 묶음을 끝내 못 불러왔으면 true (화면에 안내 + 다시 시도)
  bool partial = false;

  /// 마지막으로 성공한 호출 경로 (다음 호출에서 먼저 시도)
  int? _bestCandidate;

  List<Recipe> get cached => _cache ?? const [];

  Future<List<Recipe>> loadAll({bool force = false}) {
    if (force) {
      _cache = null;
      _loading = null;
    }
    if (_cache != null) return Future.value(_cache);
    return _loading ??= _load();
  }

  Future<Recipe?> findById(String id) async {
    final all = await loadAll();
    return all.where((r) => r.id == id).firstOrNull;
  }

  Future<List<Recipe>> _load() async {
    Object? lastError;
    final rows = <Map<String, dynamic>>[];
    partial = false;

    // 저장해 둔 실제 API 응답(assets)이 있으면 바탕으로 깔고, 실시간 데이터로 덮어씀
    final assetRows = await _loadAssets();
    rows.addAll(assetRows);

    if (AppConfig.hasKey) {
      // 1) 첫 묶음으로 동작하는 경로를 찾고 전체 개수 확인
      var reachedEnd = false;
      try {
        final first = await _fetchWithRetry(1, _chunk);
        rows.addAll(first);
        if (first.length < _chunk) reachedEnd = true;
      } catch (e) {
        lastError = e;
      }

      // 2) 나머지 묶음은 3개씩 병렬 + 실패 시 재시도
      if (lastError is! ApiKeyException && !reachedEnd) {
        final starts = <int>[
          for (var s = _chunk + 1; s <= _maxRows; s += _chunk) s,
        ];
        var failed = 0;
        for (var i = 0; i < starts.length; i += 3) {
          final group = starts.skip(i).take(3).toList();
          final results = await Future.wait(group.map((s) async {
            try {
              return await _fetchWithRetry(s, s + _chunk - 1);
            } catch (e) {
              lastError = e;
              failed++;
              return <Map<String, dynamic>>[];
            }
          }));
          for (final r in results) {
            rows.addAll(r);
          }
          // 데이터 끝에 도달하면 중단
          if (results.any((r) => r.isNotEmpty && r.length < _chunk)) break;
          if (results.every((r) => r.isEmpty) && failed == 0) break;
        }
        if (failed > 0 && assetRows.isEmpty) partial = true;
      }
    } else {
      lastError = 'config.dart 에 API 키가 없습니다';
    }

    if (rows.isEmpty) {
      _loading = null;
      throw Exception('레시피를 불러오지 못했습니다.\n$lastError');
    }
    if (sourceLabel.isEmpty) sourceLabel = '저장된 API 응답';
    return _finish(rows);
  }

  List<Recipe> _finish(List<Map<String, dynamic>> rows) {
    final map = <String, Recipe>{};
    for (final row in rows) {
      final r = Recipe.fromJson(row);
      if (r.id.isNotEmpty && r.name.isNotEmpty) map[r.id] = r;
    }
    final list = map.values.toList()
      ..sort((a, b) =>
          (int.tryParse(a.id) ?? 0).compareTo(int.tryParse(b.id) ?? 0));
    _cache = list;
    return list;
  }

  Future<List<Map<String, dynamic>>> _fetchWithRetry(int start, int end) async {
    Object? err;
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        return await _fetchRange(start, end);
      } on ApiKeyException {
        rethrow;
      } catch (e) {
        err = e;
        await Future.delayed(Duration(milliseconds: 600 * (attempt + 1)));
      }
    }
    throw Exception('$start~$end 불러오기 실패: $err');
  }

  List<MapEntry<String, Uri>> _candidates(int start, int end) {
    final path =
        'openapi.foodsafetykorea.go.kr/api/${AppConfig.foodApiKey}/COOKRCP01/json/$start/$end';
    final httpUrl = 'http://$path';
    final enc = Uri.encodeComponent(httpUrl);
    return [
      if (Uri.base.scheme == 'http') MapEntry('실시간 API', Uri.parse(httpUrl)),
      MapEntry('실시간 API', Uri.parse('https://$path')),
      MapEntry('실시간 API (프록시)', Uri.parse('https://corsproxy.io/?url=$enc')),
      MapEntry('실시간 API (프록시)',
          Uri.parse('https://api.allorigins.win/raw?url=$enc')),
      MapEntry('실시간 API (프록시)',
          Uri.parse('https://api.codetabs.com/v1/proxy/?quest=$httpUrl')),
    ];
  }

  Future<List<Map<String, dynamic>>> _fetchRange(int start, int end) async {
    final candidates = _candidates(start, end);
    // 직전에 성공한 경로부터 시도
    final order = <int>[
      if (_bestCandidate != null && _bestCandidate! < candidates.length)
        _bestCandidate!,
      for (var i = 0; i < candidates.length; i++)
        if (i != _bestCandidate) i,
    ];

    Object? lastError;
    for (final idx in order) {
      final c = candidates[idx];
      try {
        final res =
            await http.get(c.value).timeout(const Duration(seconds: 20));
        if (res.statusCode != 200) {
          lastError = 'HTTP ${res.statusCode}';
          continue;
        }
        final rows = _parse(utf8.decode(res.bodyBytes));
        _bestCandidate = idx;
        sourceLabel = c.key;
        return rows;
      } on ApiKeyException {
        rethrow; // 키 문제는 다른 경로로 재시도해도 같으므로 바로 중단
      } catch (e) {
        lastError = e;
      }
    }
    throw Exception('API 호출 실패: $lastError');
  }

  List<Map<String, dynamic>> _parse(String body) {
    final decoded = jsonDecode(body);
    if (decoded is! Map) throw const FormatException('응답 형식 오류');
    final svc = decoded['COOKRCP01'];
    final result = (svc is Map ? svc['RESULT'] : null) ?? decoded['RESULT'];
    if (result is Map) {
      final code = '${result['CODE']}';
      if (code == 'INFO-200') return []; // 해당 데이터 없음 (끝 도달)
      if (code != 'INFO-000') {
        throw ApiKeyException('API 오류 $code: ${result['MSG']}');
      }
    }
    final rows = svc is Map ? svc['row'] : null;
    if (rows is List) {
      return rows.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    return [];
  }

  Future<List<Map<String, dynamic>>> _loadAssets() async {
    final rows = <Map<String, dynamic>>[];
    for (final name in ['assets/recipes_1.json', 'assets/recipes_2.json']) {
      try {
        rows.addAll(_parse(await rootBundle.loadString(name)));
      } catch (_) {}
    }
    return rows;
  }
}
