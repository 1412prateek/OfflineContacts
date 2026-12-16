import 'dart:async';

import 'package:drift/drift.dart';

import '../database/app_database.dart' as db;
import '../network/connectivity_service.dart';
import '../utils/clock.dart';
import 'sync_worker.dart';

class SyncEngine {
  SyncEngine({
    required db.AppDatabase database,
    required this._worker,
    required this._connectivity,
    required this._clock,
  }) : _db = database;

  final db.AppDatabase _db;
  final SyncWorker _worker;
  final ConnectivityService _connectivity;
  final Clock _clock;

  StreamSubscription<bool>? _connectivitySub;
  Timer? _retryTimer;
  bool _started = false;

  Future<void> start() async {
    if (_started) return;
    _started = true;

    await _worker.recoverStaleProcessing();

    _connectivitySub = _connectivity.onConnectivityChanged.listen((online) {
      if (online) {
        unawaited(triggerSync());
      } else {
        _retryTimer?.cancel();
        _retryTimer = null;
      }
    });

    await triggerSync();
  }

  Future<void> onAppResumed() => triggerSync();

  Future<void> triggerSync() async {
    _retryTimer?.cancel();
    _retryTimer = null;
    await _worker.drain();
    await _scheduleNextRetryTimer();
  }

  Future<void> _scheduleNextRetryTimer() async {
    if (!await _connectivity.isOnline) return;

    final earliest = await (_db.select(_db.syncQueue)
          ..where((t) => t.status.equals('PENDING') & t.nextRetryAt.isNotNull())
          ..orderBy([(t) => OrderingTerm.asc(t.nextRetryAt)])
          ..limit(1))
        .getSingleOrNull();

    final nextAt = earliest?.nextRetryAt;
    if (nextAt == null) return;

    final delay = nextAt.difference(_clock.now());
    final safeDelay = delay.isNegative ? Duration.zero : delay;
    _retryTimer = Timer(safeDelay, () {
      unawaited(triggerSync());
    });
  }

  Future<void> dispose() async {
    await _connectivitySub?.cancel();
    _connectivitySub = null;
    _retryTimer?.cancel();
    _retryTimer = null;
    _started = false;
  }
}

