import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'config.dart';
import 'models/game.dart';
import 'screens/auth_screen.dart';
import 'screens/home_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Object? initError;
  try {
    await Firebase.initializeApp(options: AppConfig.firebaseOptions);
  } catch (e) {
    initError = e;
  }
  runApp(RecipeApp(initError: initError));
}

class RecipeApp extends StatelessWidget {
  final Object? initError;
  const RecipeApp({super.key, this.initError});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Color>(
      valueListenable: themeColor,
      builder: (context, seed, _) => _app(seed),
    );
  }

  Widget _app(Color seed) {
    return MaterialApp(
      title: '동네부엌',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ko'),
      supportedLocales: const [Locale('ko'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: seed),
      ),
      home: initError != null
          ? Scaffold(
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text('Firebase 초기화 실패\n$initError',
                      textAlign: TextAlign.center),
                ),
              ),
            )
          : StreamBuilder<User?>(
              stream: FirebaseAuth.instance.authStateChanges(),
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Scaffold(
                    body: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snap.data == null) {
                  // 로그아웃 시 기본 테마로 복귀
                  WidgetsBinding.instance.addPostFrameCallback(
                      (_) => themeColor.value = themeOptions[0].color);
                  return const AuthScreen();
                }
                return HomeShell(key: ValueKey(snap.data!.uid));
              },
            ),
    );
  }
}
