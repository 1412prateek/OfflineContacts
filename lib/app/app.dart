import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/app_theme.dart';
import 'providers.dart';
import 'router.dart';

class OfflineContactsApp extends ConsumerStatefulWidget {
  const OfflineContactsApp({super.key});

  @override
  ConsumerState<OfflineContactsApp> createState() => _OfflineContactsAppState();
}

class _OfflineContactsAppState extends ConsumerState<OfflineContactsApp> {
  late final AppLifecycleListener _lifecycleListener;

  @override
  void initState() {
    super.initState();
    final engine = ref.read(syncEngineProvider);
    unawaited(engine.start());

    _lifecycleListener = AppLifecycleListener(
      onResume: () {
        unawaited(ref.read(syncEngineProvider).onAppResumed());
      },
    );
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    return MaterialApp.router(
      title: 'Offline Contacts',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,
      routerConfig: router,
    );
  }
}

