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
class RecipeApi {
  RecipeApi._();
  static final RecipeApi instance = RecipeApi._();

  List<Recipe>? _cache;
  Future<List<Recipe>>? _loading;
  String sourceLabel = '';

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
    if (AppConfig.hasKey) {
      // 500건씩 나눠서 병렬 호출 (프록시 응답 크기 제한 대비)
      const ranges = [
        [1, 500],
        [501, 1000],
        [1001, 1500],
      ];
      final results = await Future.wait(ranges.map((r) async {
        try {
          return await _fetchRange(r[0], r[1]);
        } catch (e) {
          lastError = e;
          return <Map<String, dynamic>>[];
        }
      }));
      final rows = results.expand((e) => e).toList();
      if (rows.isNotEmpty) return _finish(rows);
    } else {
      lastError = 'config.dart 에 API 키가 없습니다';
    }

    // ③ 저장해 둔 실제 API 응답(assets)
    final assetRows = await _loadAssets();
    if (assetRows.isNotEmpty) {
      sourceLabel = '저장된 API 응답';
      return _finish(assetRows);
    }
    _loading = null;
    throw Exception('레시피를 불러오지 못했습니다.\n$lastError');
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

  Future<List<Map<String, dynamic>>> _fetchRange(int start, int end) async {
    final path =
        'openapi.foodsafetykorea.go.kr/api/${AppConfig.foodApiKey}/COOKRCP01/json/$start/$end';
    final httpUrl = 'http://$path';
    final enc = Uri.encodeComponent(httpUrl);

    final candidates = <MapEntry<String, Uri>>[
      if (Uri.base.scheme == 'http') MapEntry('실시간 API', Uri.parse(httpUrl)),
      MapEntry('실시간 API', Uri.parse('https://$path')),
      MapEntry('실시간 API (프록시)', Uri.parse('https://corsproxy.io/?url=$enc')),
      MapEntry('실시간 API (프록시)',
          Uri.parse('https://api.allorigins.win/raw?url=$enc')),
      MapEntry('실시간 API (프록시)',
          Uri.parse('https://api.codetabs.com/v1/proxy/?quest=$httpUrl')),
    ];

    Object? lastError;
    for (final c in candidates) {
      try {
        final res = await http.get(c.value).timeout(const Duration(seconds: 25));
        if (res.statusCode != 200) {
          lastError = 'HTTP ${res.statusCode}';
          continue;
        }
        final rows = _parse(utf8.decode(res.bodyBytes));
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
      if (code == 'INFO-200') return []; // 해당 데이터 없음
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
