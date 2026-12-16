import 'package:drift/drift.dart';

@TableIndex(name: 'idx_contacts_deleted_visible', columns: {#isDeleted, #listVisible})
class Contacts extends Table {
  TextColumn get localId => text()();
  IntColumn get remoteId => integer().nullable().unique()();
  TextColumn get firstName => text().nullable()();
  TextColumn get lastName => text().nullable()();
  TextColumn get email => text().nullable()();
  TextColumn get phone => text().nullable()();
  TextColumn get image => text().nullable()();
  TextColumn get additionalData => text().withDefault(const Constant('{}'))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  BoolColumn get isDeleted => boolean().withDefault(const Constant(false))();
  TextColumn get syncStatus => text().withDefault(const Constant('synced'))();
  BoolColumn get isLocal => boolean().withDefault(const Constant(false))();
  BoolColumn get hasLocalEdits => boolean().withDefault(const Constant(false))();
  BoolColumn get listVisible => boolean().withDefault(const Constant(false))();

  @override
  Set<Column<Object>> get primaryKey => {localId};
}

