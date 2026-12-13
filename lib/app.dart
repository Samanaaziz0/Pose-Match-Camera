import 'package:flutter/material.dart';

import 'core/app_state.dart';
import 'core/theme.dart';
import 'screens/start_screens.dart';

class PoseMatchApp extends StatelessWidget {
  const PoseMatchApp({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) => AppScope(
        state: state,
        child: Builder(
          builder: (context) {
            final theme = AppScope.of(context).settings.theme;
            return MaterialApp(
              title: 'PoseMatch Camera',
              debugShowCheckedModeBanner: false,
              theme: buildTheme(Brightness.light),
              darkTheme: buildTheme(Brightness.dark),
              themeMode: const [ThemeMode.system, ThemeMode.light, ThemeMode.dark][theme],
              home: const SplashScreen(),
            );
          },
        ),
      );
}
