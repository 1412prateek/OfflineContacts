import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/database/app_database.dart';
import '../core/network/connectivity_service.dart';
import '../core/network/dio_client.dart';
import '../core/utils/clock.dart';

final clockProvider = Provider<Clock>((ref) {
  return const SystemClock();
});

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final dioClientProvider = Provider<DioClient>((ref) {
  return DioClient();
});

final connectivityServiceProvider = Provider<ConnectivityService>((ref) {
  return ConnectivityServiceImpl();
});

