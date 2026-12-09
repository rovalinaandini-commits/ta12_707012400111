
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import 'data/db_helper.dart';
import 'pages/auth_page.dart';
import 'pages/home_page.dart';
import 'pages/splash_page.dart';
import 'utils/app_theme.dart';

const String themeKey = 'silapor_theme';

const String supabaseUrl =
    String.fromEnvironment('SUPABASE_URL');

const String supabaseKey =
    String.fromEnvironment('SUPABASE_KEY');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SiLaporApp());
}

class SiLaporApp extends StatefulWidget {
  const SiLaporApp({super.key});

  @override
  State<SiLaporApp> createState() => _SiLaporAppState();
}

class _SiLaporAppState extends State<SiLaporApp> {
  late Future<void> _initFuture;

  bool _isDark = false;
  SharedPreferencesAsync? _prefs;

  @override
  void initState() {
    super.initState();
    _initFuture = _initializeApp();
  }

  Future<void> _initializeApp() async {
    if (supabaseUrl.isEmpty || supabaseKey.isEmpty) {
      throw Exception(
        'SUPABASE_URL atau SUPABASE_KEY belum diatur.',
      );
    }

    // Pengaturan database untuk Flutter Web.
    if (kIsWeb) {
      databaseFactory = databaseFactoryFfiWeb;
    }

    // Membaca pengaturan tema.
    final prefs = SharedPreferencesAsync();
    final savedTheme = await prefs.getString(themeKey);

    _isDark = savedTheme == 'dark';
    _prefs = prefs;

    // Inisialisasi Supabase.
    await Supabase.initialize(
      url: supabaseUrl,
      anonKey: supabaseKey,
    );

    // Inisialisasi database lokal.
    await DBHelper.instance.initDatabase();
  }

  Future<void> _toggleTheme(bool value) async {
    setState(() {
      _isDark = value;
    });

    await _prefs?.setString(
      themeKey,
      value ? 'dark' : 'light',
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SiLapor',
      debugShowCheckedModeBanner: false,

      themeMode: _isDark
          ? ThemeMode.dark
          : ThemeMode.light,

      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,

      home: FutureBuilder<void>(
        future: _initFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const SplashPage();
          }

          if (snapshot.hasError) {
            return SplashPage(
              errorMessage: snapshot.error.toString(),
            );
          }

          return StreamBuilder<AuthState>(
            stream: Supabase.instance.client.auth.onAuthStateChange,
            builder: (context, snapshot) {
              final session =
                  Supabase.instance.client.auth.currentSession;

              if (session == null) {
                return const AuthPage();
              }

              return HomePage(
                key: ValueKey(session.user.id),
                user: session.user,
                isDark: _isDark,
                onThemeChanged: _toggleTheme,
              );
            },
          );
        },
      ),
    );
  }
}
