import 'package:flutter/material.dart';

import '../ui/app_shell.dart';
import '../ui/floating_window.dart';
import '../ui/pages/history_page.dart';
import '../ui/pages/model_manager_page.dart';
import '../ui/pages/settings_page.dart';
import 'app_controller.dart';

class AiyiApp extends StatelessWidget {
  const AiyiApp({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final isDark = controller.settings.themeMode == 'dark';
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: '爱依',
          color: Colors.transparent,
          themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
          theme: ThemeData(
            pageTransitionsTheme: const PageTransitionsTheme(
              builders: <TargetPlatform, PageTransitionsBuilder>{
                TargetPlatform.macOS: _NoTransitionsBuilder(),
                TargetPlatform.windows: _NoTransitionsBuilder(),
                TargetPlatform.linux: _NoTransitionsBuilder(),
              },
            ),
            brightness: Brightness.light,
            scaffoldBackgroundColor: const Color(0xFFF5F5F7),
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF007AFF),
              onPrimary: Color(0xFFFFFFFF),
              primaryContainer: Color(0xFFE6F0FF),
              onPrimaryContainer: Color(0xFF002C66),
              secondary: Color(0xFF5856D6),
              onSecondary: Color(0xFFFFFFFF),
              secondaryContainer: Color(0xFFE8E6FF),
              onSecondaryContainer: Color(0xFF1A1866),
              tertiary: Color(0xFFFF9500),
              onTertiary: Color(0xFFFFFFFF),
              tertiaryContainer: Color(0xFFFFE8CC),
              onTertiaryContainer: Color(0xFF4D2C00),
              error: Color(0xFFFF3B30),
              onError: Color(0xFFFFFFFF),
              errorContainer: Color(0xFFFFDAD4),
              onErrorContainer: Color(0xFF510004),
              surface: Color(0xFFFFFFFF),
              onSurface: Color(0xFF000000),
              surfaceContainerHighest: Color(0xFFEBEBF0),
              onSurfaceVariant: Color(0xFF3C3C43),
              outline: Color(0xFFC5C6C9),
              outlineVariant: Color(0xFFE3E3E8),
              shadow: Color(0x00000000),
              scrim: Color(0x00000000),
              inverseSurface: Color(0xFF2C2C2E),
              onInverseSurface: Color(0xFFF5F5F7),
              inversePrimary: Color(0xFF5AC8FA),
            ),
            textTheme: const TextTheme(
              displayLarge: TextStyle(
                fontSize: 57,
                fontWeight: FontWeight.w400,
                letterSpacing: -0.25,
                height: 1.12,
                color: Color(0xFF000000),
              ),
              displayMedium: TextStyle(
                fontSize: 45,
                fontWeight: FontWeight.w400,
                letterSpacing: 0,
                height: 1.16,
                color: Color(0xFF000000),
              ),
              displaySmall: TextStyle(
                fontSize: 36,
                fontWeight: FontWeight.w400,
                letterSpacing: 0,
                height: 1.22,
                color: Color(0xFF000000),
              ),
              headlineLarge: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w600,
                letterSpacing: 0,
                height: 1.25,
                color: Color(0xFF000000),
              ),
              headlineMedium: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w600,
                letterSpacing: 0,
                height: 1.29,
                color: Color(0xFF000000),
              ),
              headlineSmall: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w600,
                letterSpacing: 0,
                height: 1.33,
                color: Color(0xFF000000),
              ),
              titleLarge: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w500,
                letterSpacing: 0,
                height: 1.27,
                color: Color(0xFF000000),
              ),
              titleMedium: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.15,
                height: 1.50,
                color: Color(0xFF000000),
              ),
              titleSmall: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.1,
                height: 1.43,
                color: Color(0xFF000000),
              ),
              bodyLarge: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w400,
                letterSpacing: 0.5,
                height: 1.50,
                color: Color(0xFF000000),
              ),
              bodyMedium: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w400,
                letterSpacing: 0.25,
                height: 1.50,
                color: Color(0xFF000000),
              ),
              bodySmall: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w400,
                letterSpacing: 0.4,
                height: 1.46,
                color: Color(0xFF8E8E93),
              ),
              labelLarge: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.1,
                height: 1.29,
                color: Color(0xFF000000),
              ),
              labelMedium: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.5,
                height: 1.33,
                color: Color(0xFF000000),
              ),
              labelSmall: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.5,
                height: 1.45,
                color: Color(0xFF8E8E93),
              ),
            ),
            inputDecorationTheme: InputDecorationTheme(
              filled: true,
              fillColor: const Color(0xFFFFFFFF),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(
                  color: Color(0xFFD1D1D6),
                  width: 1,
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(
                  color: Color(0xFFD1D1D6),
                  width: 1,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(
                  color: Color(0xFF007AFF),
                  width: 2,
                ),
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(
                  color: Color(0xFFFF3B30),
                  width: 1,
                ),
              ),
              focusedErrorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(
                  color: Color(0xFFFF3B30),
                  width: 2,
                ),
              ),
              disabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(
                  color: Color(0xFFE5E5EA),
                  width: 1,
                ),
              ),
              hintStyle: const TextStyle(
                color: Color(0xFF8E8E93),
                fontSize: 15,
              ),
              labelStyle: const TextStyle(
                color: Color(0xFF8E8E93),
                fontSize: 15,
              ),
              floatingLabelStyle: const TextStyle(
                color: Color(0xFF007AFF),
                fontSize: 15,
              ),
              errorStyle: const TextStyle(
                color: Color(0xFFFF3B30),
                fontSize: 12,
              ),
            ),
            cardTheme: CardThemeData(
              color: const Color(0xFFFFFFFF),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(color: Color(0xFFE5E5EA), width: 1),
              ),
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            ),
            listTileTheme: const ListTileThemeData(
              contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              tileColor: Color(0xFFFFFFFF),
              selectedTileColor: Color(0xFFF2F2F7),
              iconColor: Color(0xFF007AFF),
              selectedColor: Color(0xFF007AFF),
              textColor: Color(0xFF000000),
              style: ListTileStyle.list,
              dense: false,
              visualDensity: VisualDensity.compact,
            ),
            snackBarTheme: SnackBarThemeData(
              backgroundColor: const Color(0xFFFFFFFF),
              contentTextStyle: const TextStyle(
                color: Color(0xFF000000),
                fontSize: 15,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
                side: const BorderSide(color: Color(0xFFE5E5EA), width: 1),
              ),
              behavior: SnackBarBehavior.floating,
              elevation: 0,
            ),
            filledButtonTheme: FilledButtonThemeData(
              style: ButtonStyle(
                backgroundColor: WidgetStateProperty.resolveWith((states) {
                  if (states.contains(WidgetState.disabled)) {
                    return const Color(0xFFE5E5EA);
                  }
                  if (states.contains(WidgetState.pressed)) {
                    return const Color(0xFF005EC8);
                  }
                  if (states.contains(WidgetState.hovered)) {
                    return const Color(0xFF0066E0);
                  }
                  return const Color(0xFF007AFF);
                }),
                foregroundColor: WidgetStateProperty.resolveWith((states) {
                  if (states.contains(WidgetState.disabled)) {
                    return const Color(0xFF8E8E93);
                  }
                  return const Color(0xFFFFFFFF);
                }),
                overlayColor: WidgetStateProperty.all(const Color(0x14000000)),
                shape: WidgetStateProperty.all(
                  RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                padding: WidgetStateProperty.all(
                  const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                ),
                textStyle: WidgetStateProperty.all(
                  const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
            ),
            textButtonTheme: TextButtonThemeData(
              style: ButtonStyle(
                foregroundColor: WidgetStateProperty.resolveWith((states) {
                  if (states.contains(WidgetState.disabled)) {
                    return const Color(0xFF8E8E93);
                  }
                  if (states.contains(WidgetState.pressed)) {
                    return const Color(0xFF005EC8);
                  }
                  return const Color(0xFF007AFF);
                }),
                overlayColor: WidgetStateProperty.all(const Color(0x14000000)),
                shape: WidgetStateProperty.all(
                  RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                padding: WidgetStateProperty.all(
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                ),
                textStyle: WidgetStateProperty.all(
                  const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
            ),
            dividerTheme: const DividerThemeData(
              color: Color(0xFFE5E5EA),
              thickness: 1,
              space: 1,
            ),
          ),
          darkTheme: ThemeData(
            brightness: Brightness.dark,
            scaffoldBackgroundColor: const Color(0xFF0F1115),
            colorScheme: const ColorScheme.dark(
              primary: Color(0xFF4D87FF),
              onPrimary: Color(0xFFFFFFFF),
              secondary: Color(0xFF8B5CF6),
              onSecondary: Color(0xFFFFFFFF),
              surface: Color(0xFF151923),
              onSurface: Color(0xFFE5E7EB),
              outline: Color(0xFF303848),
              error: Color(0xFFF87171),
              onError: Color(0xFF1F1111),
            ),
            pageTransitionsTheme: const PageTransitionsTheme(
              builders: <TargetPlatform, PageTransitionsBuilder>{
                TargetPlatform.macOS: _NoTransitionsBuilder(),
                TargetPlatform.windows: _NoTransitionsBuilder(),
                TargetPlatform.linux: _NoTransitionsBuilder(),
              },
            ),
          ),
          navigatorKey: controller.navigatorKey,
          routes: {
            'shell': (context) {
              final args = ModalRoute.of(context)?.settings.arguments;
              final index = args is int ? args : 0;
              return AppShell(controller: controller, initialIndex: index);
            },
            'settings': (context) {
              final args = ModalRoute.of(context)?.settings.arguments;
              final index = args is int ? args : 0;
              return SettingsPage(
                controller: controller,
                initialTabIndex: index,
              );
            },
            'history': (_) => HistoryPage(controller: controller),
            'models': (context) {
              final args = ModalRoute.of(context)?.settings.arguments;
              final index = args is int ? args : 0;
              return ModelManagerPage(
                controller: controller,
                initialTabIndex: index,
              );
            },
          },
          home: FloatingWindow(controller: controller),
        );
      },
    );
  }
}

class _NoTransitionsBuilder extends PageTransitionsBuilder {
  const _NoTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return child;
  }
}
