import 'package:equatable/equatable.dart';

import '../../../../core/errors/failures.dart';
import '../entities/contact.dart';
import '../entities/sync_queue_item.dart';
import '../entities/sync_summary.dart';

class PaginationState extends Equatable {
  const PaginationState({
    this.nextSkip = 0,
    this.total,
    this.hasMore = true,
  });

  final int nextSkip;
  final int? total;
  final bool hasMore;

  @override
  List<Object?> get props => [nextSkip, total, hasMore];
}

class SearchRemoteResult extends Equatable {
  const SearchRemoteResult({
    this.failure,
    this.isStale = false,
    this.usedLocalOnly = false,
  });

  final Failure? failure;
  final bool isStale;
  final bool usedLocalOnly;

  @override
  List<Object?> get props => [failure, isStale, usedLocalOnly];
}

abstract class ContactsRepository {
  Stream<List<Contact>> watchContacts();
  Stream<Contact?> watchContact(String localId);
  Stream<List<Contact>> watchSearchContacts(String query);
  Stream<SyncSummary> watchSyncSummary();
  Stream<List<SyncQueueItem>> watchSyncQueue();

  Future<bool> hasAnyVisibleContacts();
  Future<PaginationState> getPaginationState();

  /// Loads the next page from remote into local DB. Returns null on success, or a [Failure].
  Future<Failure?> loadNextPage();

  /// Refreshes page 1 (skip=0) and reconciles with local DB without losing local edits/deletions.
  Future<Failure?> refreshContacts();

  /// Triggers a remote search for [query] with stale-generation protection.
  Future<SearchRemoteResult> searchRemote(
    String query, {
    required int generation,
  });

  Future<Contact> createContact({
    required String firstName,
    String? lastName,
    required String email,
    required String phone,
  });

  Future<Contact?> updateContact({
    required String localId,
    required String firstName,
    String? lastName,
    required String email,
    required String phone,
  });

  Future<void> deleteContact(String localId);

  Future<void> retrySyncItem(int queueId);
  Future<void> retryAllFailed();
}

