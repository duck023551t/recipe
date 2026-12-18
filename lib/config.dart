import 'package:firebase_core/firebase_core.dart';

class AppConfig {
  /// 식품안전나라(foodsafetykorea.go.kr) 오픈API 인증키
  /// 직접 아래 defaultValue 에 붙여넣거나, 실행 시 --dart-define=FOOD_API_KEY=키 로 넣는다.
  static const String foodApiKey = String.fromEnvironment(
    'FOOD_API_KEY',
    defaultValue: '77ee7dd5b08b45b6ab22',
  );

  static bool get hasKey =>
      foodApiKey.isNotEmpty && !foodApiKey.startsWith('PASTE');

  /// Firebase 콘솔 > 프로젝트 설정 > 내 앱(웹) 의 firebaseConfig 값
  static const FirebaseOptions firebaseOptions = FirebaseOptions(
    apiKey: "AIzaSyDCNCPaL3B6KmnYLjN_gWh-eVRqU0bUtlU",
    authDomain: "reicpe-app-c5463.firebaseapp.com",
    projectId: "reicpe-app-c5463",
    storageBucket: "reicpe-app-c5463.firebasestorage.app",
    messagingSenderId: "24755280563",
    appId: "1:24755280563:web:3540de121bd55e5caf6ec6"
  );

  /// 기본 하루 목표 칼로리
  static const int defaultGoalKcal = 2000;
}
