import 'package:drift/drift.dart';

@TableIndex(name: 'idx_sync_queue_status_retry', columns: {#status, #nextRetryAt})
class SyncQueue extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get contactLocalId => text()();
  TextColumn get operation => text()(); // CREATE, UPDATE, DELETE
  TextColumn get payload => text()(); // JSON snapshot
  TextColumn get status => text().withDefault(const Constant('PENDING'))(); // PENDING, PROCESSING, FAILED
  IntColumn get retryCount => integer().withDefault(const Constant(0))();
  DateTimeColumn get nextRetryAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  TextColumn get lastError => text().nullable()();
}

