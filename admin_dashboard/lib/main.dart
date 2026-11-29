import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'core/config/app_config.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Formats de date en français (DateFormat 'fr_FR').
  await initializeDateFormatting('fr_FR');
  runApp(const ProviderScope(child: UniBusAdminApp()));
}

class UniBusAdminApp extends ConsumerWidget {
  const UniBusAdminApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: '${AppConfig.appName} ${AppConfig.appSubtitle}',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      routerConfig: router,
    );
  }
}
