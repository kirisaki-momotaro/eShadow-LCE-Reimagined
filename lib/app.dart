import 'package:material_ui/material_ui.dart';

import 'features/studio/studio_screen.dart';

const _ink = Color(0xff191918);
const _paper = Color(0xfffbfaf8);

class EShadowApp extends StatefulWidget {
  const EShadowApp({super.key});

  @override
  State<EShadowApp> createState() => _EShadowAppState();
}

class _EShadowAppState extends State<EShadowApp> {
  Locale? _locale;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'eShadow',
    debugShowCheckedModeBanner: false,
    locale: _locale,
    supportedLocales: const [Locale('en'), Locale('el')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: ThemeData(
      colorScheme: const ColorScheme.light(
        primary: _ink,
        onPrimary: Colors.white,
        secondary: _ink,
        onSecondary: Colors.white,
        surface: _paper,
        onSurface: _ink,
        onSurfaceVariant: Color(0xff64625e),
        surfaceContainerHighest: Color(0xffeeece8),
        outline: Color(0xff84817c),
        outlineVariant: Color(0xffdedbd5),
      ),
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      scaffoldBackgroundColor: _paper,
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
    ),
    home: StudioScreen(
      onLanguageChanged: (locale) => setState(() => _locale = locale),
    ),
  );
}
