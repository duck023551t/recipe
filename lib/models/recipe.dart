/// 식품안전나라 조리식품 레시피 DB (COOKRCP01) 한 건
class RecipeStep {
  final String text;
  final String image;
  const RecipeStep(this.text, this.image);
}

class Recipe {
  final String id; // RCP_SEQ
  final String name; // RCP_NM
  final String way; // RCP_WAY2 조리방법
  final String category; // RCP_PAT2 요리종류
  final String weight; // INFO_WGT
  final String hashTag; // HASH_TAG
  final String image; // 큰 이미지
  final String thumb; // 작은 이미지
  final String ingredients; // RCP_PARTS_DTLS
  final String tip; // RCP_NA_TIP
  final double kcal, carb, protein, fat, sodium;
  final List<RecipeStep> steps;

  const Recipe({
    required this.id,
    required this.name,
    required this.way,
    required this.category,
    required this.weight,
    required this.hashTag,
    required this.image,
    required this.thumb,
    required this.ingredients,
    required this.tip,
    required this.kcal,
    required this.carb,
    required this.protein,
    required this.fat,
    required this.sodium,
    required this.steps,
  });

  static String _s(dynamic v) => (v ?? '').toString().trim();
  static double _n(dynamic v) => double.tryParse(_s(v)) ?? 0;

  /// http 이미지 → https (GitHub Pages 혼합 콘텐츠 차단 방지)
  static String _img(dynamic v) {
    final s = _s(v);
    if (s.isEmpty) return '';
    return s.startsWith('http://') ? s.replaceFirst('http://', 'https://') : s;
  }

  /// "1. 어쩌구 한다.a" 처럼 앞 번호·끝 영문자 붙는 원본 데이터 정리
  static String _cleanStep(String s) {
    var t = s.replaceAll('\n', ' ').trim();
    t = t.replaceFirst(RegExp(r'^\d+\.\s*'), '');
    t = t.replaceFirst(RegExp(r'[a-zA-Z]$'), '');
    return t.trim();
  }

  factory Recipe.fromJson(Map<String, dynamic> j) {
    final steps = <RecipeStep>[];
    for (var i = 1; i <= 20; i++) {
      final k = i.toString().padLeft(2, '0');
      final text = _cleanStep(_s(j['MANUAL$k']));
      if (text.isEmpty) continue;
      steps.add(RecipeStep(text, _img(j['MANUAL_IMG$k'])));
    }
    final big = _img(j['ATT_FILE_NO_MK']);
    final small = _img(j['ATT_FILE_NO_MAIN']);
    return Recipe(
      id: _s(j['RCP_SEQ']),
      name: _s(j['RCP_NM']),
      way: _s(j['RCP_WAY2']),
      category: _s(j['RCP_PAT2']),
      weight: _s(j['INFO_WGT']),
      hashTag: _s(j['HASH_TAG']),
      image: big.isNotEmpty ? big : small,
      thumb: small.isNotEmpty ? small : big,
      ingredients: _s(j['RCP_PARTS_DTLS']),
      tip: _s(j['RCP_NA_TIP']),
      kcal: _n(j['INFO_ENG']),
      carb: _n(j['INFO_CAR']),
      protein: _n(j['INFO_PRO']),
      fat: _n(j['INFO_FAT']),
      sodium: _n(j['INFO_NA']),
      steps: steps,
    );
  }

  int get stepCount => steps.length;

  /// 조리 단계 수로 계산한 자취생 난이도
  /// (조리 단계 정보가 없는 레시피는 초간단으로 치지 않음)
  bool get isEasy => stepCount >= 1 && stepCount <= 3;

  String get difficulty =>
      isEasy ? '초간단' : (stepCount <= 6 ? '보통' : '도전');

  bool get isLowCal => kcal > 0 && kcal <= 400;

  List<String> get tags => hashTag
      .split(RegExp(r'[#,\s]+'))
      .where((e) => e.isNotEmpty)
      .toList();

  /// 장보기용 재료 목록: (재료 이름, 원문) — 예: ('연두부', '연두부 75g(3/4모)')
  List<MapEntry<String, String>> get ingredientItems {
    final out = <MapEntry<String, String>>[];
    final seen = <String>{};
    for (final seg in ingredients.split(RegExp(r'[,\n]'))) {
      var s = seg.trim();
      if (s.contains(':')) s = s.substring(s.lastIndexOf(':') + 1).trim();
      s = s.replaceFirst(RegExp(r'^[●•·\-\s]+'), '');
      s = s.replaceFirst(
          RegExp(r'^(주재료|부재료|재료|양념장|양념|소스|고명|토핑)\s+'), '');
      s = s.trim();
      if (s.isEmpty || s == name) continue;
      var key = s.replaceAll(RegExp(r'\(.*?\)'), '');
      key = key.replaceFirst(RegExp(r'\s*[\d½¼¾⅓⅔].*$'), '');
      key = key.replaceFirst(RegExp(r'\s+(약간|조금|적당량|소량).*$'), '');
      key = key.trim();
      if (key.isEmpty || key.length > 12) continue;
      if (seen.add(key)) out.add(MapEntry(key, s));
    }
    return out;
  }

  /// Firestore 에 저장할 요약 정보
  Map<String, dynamic> toSummary() => {
        'recipeId': id,
        'name': name,
        'image': thumb.isNotEmpty ? thumb : image,
        'category': category,
        'kcal': kcal,
        'carb': carb,
        'protein': protein,
        'fat': fat,
        'sodium': sodium,
      };
}
