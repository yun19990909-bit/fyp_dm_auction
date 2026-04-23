import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'firebase_options.dart';
import 'providers/auth_provider.dart';
import 'providers/auction_provider.dart';
import 'providers/theme_provider.dart';           // ← 新增這一行
import 'services/auth_service.dart';
import 'services/firestore_service.dart';
import 'theme.dart';
import 'router.dart';


Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );

    // === 本地開發模式：開啟 Emulator ===
    if (kDebugMode) {
      FirebaseFirestore.instance.useFirestoreEmulator('localhost', 8080);
      print('🔧 已連接 Firebase Emulator (localhost:8080)');
    }

    // 開啟離線持久化
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: true,
      cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
    );

  } catch (e) {
    debugPrint('Firebase 初始化失敗：$e');
  }

  runApp(const DarkMarketApp());
}

class DarkMarketApp extends StatelessWidget {
  const DarkMarketApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider(AuthService())),
        ChangeNotifierProvider(create: (_) => AuctionProvider(FirestoreService())),
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
      ],
      child: Builder(
        builder: (context) {
          final router = buildRouter(context);
          final themeProvider = context.watch<ThemeProvider>();

          return MaterialApp.router(
            debugShowCheckedModeBanner: false,
            title: 'Dark Market',
            theme: AppTheme.lightNeonTheme(),
            darkTheme: AppTheme.darkNeonTheme(),
            themeMode: themeProvider.themeMode,

            // 暫時不包 Scaffold，讓各頁面自己管理
            builder: (context, child) {
              return child ?? const SizedBox.shrink();
            },

            routerConfig: router,
          );
        },
      ),
    );
  }
}