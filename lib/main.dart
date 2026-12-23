import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'pages.dart';

const supabaseUrl = 'https://fehlxsetmihqxigrdmzb.supabase.co';
const supabaseKey = 'sb_publishable_UrePzfzjVL3yjM6ZYj4nEg_T3UYq3Kl';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: supabaseUrl, anonKey: supabaseKey);
  runApp(const App());
}

class P {
  static const lavender = Color(0xFFCDB4FF);
  static const peach = Color(0xFFFFC8B8);
  static const gold = Color(0xFFFFE3A3);
  static const pink = Color(0xFFFFD1E8);
  static const cream = Color(0xFFFFF8F3);
  static const plum = Color(0xFF4A3A63);
}

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Sagi Wallet',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          scaffoldBackgroundColor: P.cream,
          colorScheme: ColorScheme.fromSeed(seedColor: P.lavender, primary: const Color(0xFF9B7FD9), surface: P.cream),
          textTheme: GoogleFonts.quicksandTextTheme().apply(bodyColor: P.plum, displayColor: P.plum),
          cardTheme: CardThemeData(color: Colors.white, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
          inputDecorationTheme: InputDecorationTheme(
            filled: true, fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none)),
          navigationBarTheme: const NavigationBarThemeData(backgroundColor: Colors.white, indicatorColor: P.pink),
        ),
        home: StreamBuilder<AuthState>(
          stream: Supabase.instance.client.auth.onAuthStateChange,
          builder: (_, __) => Supabase.instance.client.auth.currentSession == null ? const AuthPage() : const Shell(),
        ),
      );
}