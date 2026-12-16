import 'dart:async';

import 'package:dio/dio.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/network/connectivity_service.dart';
import '../../../../core/utils/clock.dart';
import '../../domain/entities/contact.dart';
import '../../domain/entities/sync_queue_item.dart';
import '../../domain/entities/sync_summary.dart';
import '../../domain/repositories/contacts_repository.dart';
import '../datasources/contacts_local_datasource.dart';
import '../datasources/contacts_remote_datasource.dart';
import '../models/contact_dto.dart';

class ContactsRepositoryImpl implements ContactsRepository {
  ContactsRepositoryImpl({
    required this._local,
    required this._remote,
    required this._connectivity,
    required this._clock,
    this.pageSize = AppConstants.pageSize,
    this.onMutationQueued,
  });

  final ContactsLocalDataSource _local;
  final ContactsRemoteDataSource _remote;
  final ConnectivityService _connectivity;
  final Clock _clock;
  final int pageSize;
  final Future<void> Function()? onMutationQueued;

  bool _isLoadingPage = false;
  bool _isRefreshing = false;
  int _latestSearchGeneration = 0;
  CancelToken? _activeSearchToken;

  @override
  Stream<List<Contact>> watchContacts() => _local.watchVisibleContacts();

  @override
  Stream<Contact?> watchContact(String localId) => _local.watchContact(localId);

  @override
  Stream<List<Contact>> watchSearchContacts(String query) =>
      _local.watchSearchContacts(query);

  @override
  Stream<SyncSummary> watchSyncSummary() => _local.watchSyncSummary();

  @override
  Stream<List<SyncQueueItem>> watchSyncQueue() => _local.watchSyncQueue();

  @override
  Future<bool> hasAnyVisibleContacts() => _local.hasAnyVisibleContacts();

  @override
  Future<PaginationState> getPaginationState() async {
    final nextSkipStr = await _local.getMetadata('next_skip');
    final totalStr = await _local.getMetadata('total');
    final nextSkip = nextSkipStr != null ? (int.tryParse(nextSkipStr) ?? 0) : 0;
    final total = totalStr != null ? int.tryParse(totalStr) : null;
    final hasMore = total == null || nextSkip < total;
    return PaginationState(nextSkip: nextSkip, total: total, hasMore: hasMore);
  }

  Future<UsersPageDto> _fetchUsersWithRetry({required int skip}) async {
    try {
      return await _remote.fetchUsers(limit: pageSize, skip: skip);
    } on AppException catch (e) {
      if (e.failure is TimeoutFailure && await _connectivity.isOnline) {
        await Future<void>.delayed(const Duration(milliseconds: 300));
        return _remote.fetchUsers(limit: pageSize, skip: skip);
      }
      rethrow;
    }
  }

  @override
  Future<Failure?> loadNextPage() async {
    if (_isLoadingPage) return null;
    final state = await getPaginationState();
    if (!state.hasMore) return null;

    if (!await _connectivity.isOnline) {
      return const OfflineFailure();
    }

    _isLoadingPage = true;
    try {
      final page = await _fetchUsersWithRetry(skip: state.nextSkip);
      final newNextSkip = state.nextSkip + page.users.length;
      await _local.upsertRemoteUsers(
        page.users,
        fromMainList: true,
        now: _clock.now(),
        nextSkip: newNextSkip,
        total: page.total,
      );
      return null;
    } on AppException catch (e) {
      return e.failure;
    } catch (_) {
      return const UnknownFailure();
    } finally {
      _isLoadingPage = false;
    }
  }

  @override
  Future<Failure?> refreshContacts() async {
    if (_isRefreshing) return null;
    if (!await _connectivity.isOnline) {
      return const OfflineFailure();
    }

    _isRefreshing = true;
    try {
      final page = await _fetchUsersWithRetry(skip: 0);
      final currentState = await getPaginationState();
      final preservedNextSkip = currentState.nextSkip > page.users.length
          ? currentState.nextSkip
          : page.users.length;

      await _local.upsertRemoteUsers(
        page.users,
        fromMainList: true,
        now: _clock.now(),
        nextSkip: preservedNextSkip,
        total: page.total,
        lastRefreshAt: _clock.now(),
      );
      return null;
    } on AppException catch (e) {
      return e.failure;
    } catch (_) {
      return const UnknownFailure();
    } finally {
      _isRefreshing = false;
    }
  }

  @override
  Future<SearchRemoteResult> searchRemote(
    String query, {
    required int generation,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      _latestSearchGeneration = generation;
      _activeSearchToken?.cancel('Search cleared');
      _activeSearchToken = null;
      return const SearchRemoteResult();
    }

    if (generation < _latestSearchGeneration) {
      return const SearchRemoteResult(isStale: true);
    }
    _latestSearchGeneration = generation;
    _activeSearchToken?.cancel('Superseded by newer search');
    final token = CancelToken();
    _activeSearchToken = token;

    if (!await _connectivity.isOnline) {
      return const SearchRemoteResult(usedLocalOnly: true);
    }

    try {
      final page = await _remote.searchUsers(
        query: trimmed,
        limit: pageSize,
        skip: 0,
        cancelToken: token,
      );

      if (generation != _latestSearchGeneration) {
        return const SearchRemoteResult(isStale: true);
      }

      await _local.upsertRemoteUsers(
        page.users,
        fromMainList: false,
        now: _clock.now(),
      );
      return const SearchRemoteResult();
    } on AppException catch (e) {
      if (e.failure is CancelledFailure || generation != _latestSearchGeneration) {
        return const SearchRemoteResult(isStale: true);
      }
      return SearchRemoteResult(failure: e.failure, usedLocalOnly: true);
    } catch (_) {
      return const SearchRemoteResult(
        failure: UnknownFailure(),
        usedLocalOnly: true,
      );
    }
  }

  @override
  Future<Contact> createContact({
    required String firstName,
    String? lastName,
    required String email,
    required String phone,
  }) async {
    final created = await _local.createLocalContact(
      firstName: firstName,
      lastName: lastName,
      email: email,
      phone: phone,
      now: _clock.now(),
    );
    if (onMutationQueued != null) {
      unawaited(onMutationQueued!());
    }
    return created;
  }

  @override
  Future<Contact?> updateContact({
    required String localId,
    required String firstName,
    String? lastName,
    required String email,
    required String phone,
  }) async {
    final updated = await _local.updateLocalContact(
      localId: localId,
      firstName: firstName,
      lastName: lastName,
      email: email,
      phone: phone,
      now: _clock.now(),
    );
    if (updated != null && onMutationQueued != null) {
      unawaited(onMutationQueued!());
    }
    return updated;
  }

  @override
  Future<void> deleteContact(String localId) async {
    await _local.deleteLocalContact(
      localId: localId,
      now: _clock.now(),
    );
    if (onMutationQueued != null) {
      unawaited(onMutationQueued!());
    }
  }

  @override
  Future<void> retrySyncItem(int queueId) async {
    await _local.retrySyncItem(queueId);
    if (onMutationQueued != null) {
      unawaited(onMutationQueued!());
    }
  }

  @override
  Future<void> retryAllFailed() async {
    await _local.retryAllFailed();
    if (onMutationQueued != null) {
      unawaited(onMutationQueued!());
    }
  }
}

