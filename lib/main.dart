import 'package:flutter/material.dart';
import 'games/custom/custom_game_storage.dart';
import 'games/games.dart';
import 'screens/start_screen.dart';
import 'utils/game_state_storage.dart';
import 'utils/licenses.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerLicenses();
  await CustomGameStorage.load();
  final session = await GameStateStorage.load();
  runApp(OdinScoreKeeperApp(resumed: session == null ? null : resumeScreen(session)));
}

/// The app is dark: it is used at the game table, often in the evening.
/// Screens use these defaults instead of setting colours themselves.
final ThemeData appTheme = () {
  final scheme = ColorScheme.fromSeed(seedColor: Colors.deepPurple, brightness: Brightness.dark).copyWith(
    surface: const Color(0xFF212121), // Colors.grey[900]
  );
  // Component styles derive from the text theme so they keep its font.
  final text = ThemeData(colorScheme: scheme, useMaterial3: true).textTheme;
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: Colors.black,
    canvasColor: Colors.grey[900],
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.grey[900],
      foregroundColor: Colors.white,
      centerTitle: true,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: text.titleMedium!.copyWith(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600),
    ),
    cardTheme: CardThemeData(
      color: Colors.grey[900],
      elevation: 0,
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.grey[900],
      titleTextStyle: text.titleLarge!.copyWith(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w600),
      contentTextStyle: text.bodyMedium!.copyWith(color: Colors.white70, fontSize: 15, height: 1.4),
    ),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: Colors.grey[900], modalBackgroundColor: Colors.grey[900]),
    // Menus are dark grey; Material 3 menu items use labelTextStyle.
    popupMenuTheme: PopupMenuThemeData(
      color: Colors.grey[850],
      textStyle: text.bodyLarge!.copyWith(color: Colors.white),
      labelTextStyle: WidgetStatePropertyAll(text.bodyLarge!.copyWith(color: Colors.white, fontSize: 15)),
    ),
    listTileTheme: const ListTileThemeData(textColor: Colors.white, iconColor: Colors.white70),
    dividerTheme: const DividerThemeData(color: Colors.white24),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.grey[850],
      hintStyle: text.bodyLarge!.copyWith(color: Colors.white38),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.deepPurpleAccent, width: 2),
      ),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: Colors.deepPurpleAccent,
      selectionColor: Colors.deepPurple.withValues(alpha: 0.5),
      selectionHandleColor: Colors.deepPurpleAccent,
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(color: Colors.grey[800], borderRadius: BorderRadius.circular(6)),
      textStyle: text.bodySmall!.copyWith(color: Colors.white, fontSize: 13),
    ),
  );
}();

class OdinScoreKeeperApp extends StatelessWidget {
  /// The screen of a game that was in progress when the app was closed.
  final Widget? resumed;

  const OdinScoreKeeperApp({super.key, this.resumed});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Open Game Scores',
      theme: appTheme,
      home: resumed ?? const StartScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}
