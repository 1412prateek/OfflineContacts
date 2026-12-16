import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/utils/debouncer.dart';
import '../../domain/entities/contact.dart';
import '../../domain/entities/sync_queue_item.dart';
import '../../domain/entities/sync_summary.dart';

final connectivityStreamProvider = StreamProvider<bool>((ref) async* {
  final service = ref.watch(connectivityServiceProvider);
  yield await service.isOnline;
  yield* service.onConnectivityChanged;
});

final contactsStreamProvider = StreamProvider<List<Contact>>((ref) {
  return ref.watch(watchContactsUseCaseProvider).call();
});

final contactDetailStreamProvider =
    StreamProvider.family<Contact?, String>((ref, localId) {
  return ref.watch(watchContactUseCaseProvider).call(localId);
});

final syncSummaryStreamProvider = StreamProvider<SyncSummary>((ref) {
  return ref.watch(watchSyncSummaryUseCaseProvider).call();
});

final syncQueueStreamProvider = StreamProvider<List<SyncQueueItem>>((ref) {
  return ref.watch(watchSyncSummaryUseCaseProvider).watchQueue();
});

class ContactsListUiState extends Equatable {
  const ContactsListUiState({
    this.isInitialLoading = false,
    this.initialError,
    this.isLoadingMore = false,
    this.footerError,
    this.hasMore = true,
    this.searchQuery = '',
    this.isSearchingRemote = false,
    this.searchLocalOnlyHint = false,
  });

  final bool isInitialLoading;
  final Failure? initialError;
  final bool isLoadingMore;
  final Failure? footerError;
  final bool hasMore;
  final String searchQuery;
  final bool isSearchingRemote;
  final bool searchLocalOnlyHint;

  bool get isSearching => searchQuery.trim().isNotEmpty;

  ContactsListUiState copyWith({
    bool? isInitialLoading,
    Failure? Function()? initialError,
    bool? isLoadingMore,
    Failure? Function()? footerError,
    bool? hasMore,
    String? searchQuery,
    bool? isSearchingRemote,
    bool? searchLocalOnlyHint,
  }) {
    return ContactsListUiState(
      isInitialLoading: isInitialLoading ?? this.isInitialLoading,
      initialError: initialError != null ? initialError() : this.initialError,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      footerError: footerError != null ? footerError() : this.footerError,
      hasMore: hasMore ?? this.hasMore,
      searchQuery: searchQuery ?? this.searchQuery,
      isSearchingRemote: isSearchingRemote ?? this.isSearchingRemote,
      searchLocalOnlyHint: searchLocalOnlyHint ?? this.searchLocalOnlyHint,
    );
  }

  @override
  List<Object?> get props => [
        isInitialLoading,
        initialError,
        isLoadingMore,
        footerError,
        hasMore,
        searchQuery,
        isSearchingRemote,
        searchLocalOnlyHint,
      ];
}

class ContactsListController extends Notifier<ContactsListUiState> {
  final Debouncer _debouncer = Debouncer(duration: AppConstants.searchDebounce);
  int _searchGeneration = 0;

  @override
  ContactsListUiState build() {
    ref.onDispose(_debouncer.dispose);
    Future.microtask(initialize);
    return const ContactsListUiState();
  }

  Future<void> initialize() async {
    final loadNextPage = ref.read(loadNextPageUseCaseProvider);
    final hasCached = await loadNextPage.hasAnyVisibleContacts();
    final pageInfo = await loadNextPage.getPaginationState();

    if (hasCached) {
      state = state.copyWith(
        isInitialLoading: false,
        initialError: () => null,
        hasMore: pageInfo.hasMore,
      );
      return;
    }

    state = state.copyWith(
      isInitialLoading: true,
      initialError: () => null,
    );
    final failure = await loadNextPage();
    final updatedInfo = await loadNextPage.getPaginationState();
    state = state.copyWith(
      isInitialLoading: false,
      initialError: () => failure,
      hasMore: updatedInfo.hasMore,
    );
  }

  Future<void> loadNextPage() async {
    if (state.isLoadingMore || state.isInitialLoading || !state.hasMore || state.isSearching) {
      return;
    }

    state = state.copyWith(
      isLoadingMore: true,
      footerError: () => null,
    );

    final useCase = ref.read(loadNextPageUseCaseProvider);
    final failure = await useCase();
    final pageInfo = await useCase.getPaginationState();

    state = state.copyWith(
      isLoadingMore: false,
      footerError: () => failure,
      hasMore: pageInfo.hasMore,
    );
  }

  Future<Failure?> refresh() async {
    final failure = await ref.read(refreshContactsUseCaseProvider).call();
    final pageInfo =
        await ref.read(loadNextPageUseCaseProvider).getPaginationState();
    state = state.copyWith(
      initialError: () => null,
      footerError: () => null,
      hasMore: pageInfo.hasMore,
    );
    return failure;
  }

  void onSearchChanged(String raw) {
    final trimmed = raw.trim();
    state = state.copyWith(
      searchQuery: raw,
      isSearchingRemote: trimmed.isNotEmpty,
      searchLocalOnlyHint: false,
    );

    _debouncer.cancel();
    _searchGeneration++;
    final gen = _searchGeneration;

    if (trimmed.isEmpty) {
      unawaited(
        ref.read(searchContactsUseCaseProvider).fetchRemote('', generation: gen),
      );
      state = state.copyWith(
        isSearchingRemote: false,
        searchLocalOnlyHint: false,
      );
      return;
    }

    _debouncer.run(() async {
      final result = await ref
          .read(searchContactsUseCaseProvider)
          .fetchRemote(trimmed, generation: gen);

      if (gen != _searchGeneration || result.isStale) {
        return;
      }

      state = state.copyWith(
        isSearchingRemote: false,
        searchLocalOnlyHint: result.usedLocalOnly,
      );
    });
  }

  void clearSearch() => onSearchChanged('');
}

final contactsListControllerProvider =
    NotifierProvider<ContactsListController, ContactsListUiState>(
  ContactsListController.new,
);

final searchResultsStreamProvider = StreamProvider<List<Contact>>((ref) {
  final query = ref.watch(
    contactsListControllerProvider.select((s) => s.searchQuery),
  );
  if (query.trim().isEmpty) {
    return Stream.value(const []);
  }
  return ref.watch(searchContactsUseCaseProvider).watchLocal(query);
});

class ContactFormState extends Equatable {
  const ContactFormState({
    this.isSaving = false,
    this.errorMessage,
  });

  final bool isSaving;
  final String? errorMessage;

  @override
  List<Object?> get props => [isSaving, errorMessage];
}

class ContactFormController extends Notifier<ContactFormState> {
  bool _inFlight = false;

  @override
  ContactFormState build() => const ContactFormState();

  /// Double-tap safe submit: [_inFlight] guard prevents concurrent creates/updates.
  Future<Contact?> submit({
    String? localId,
    required String firstName,
    String? lastName,
    required String email,
    required String phone,
  }) async {
    if (_inFlight) return null;
    _inFlight = true;
    state = const ContactFormState(isSaving: true);

    try {
      final Contact? saved;
      if (localId == null) {
        saved = await ref.read(createContactUseCaseProvider).call(
              firstName: firstName,
              lastName: lastName,
              email: email,
              phone: phone,
            );
      } else {
        saved = await ref.read(updateContactUseCaseProvider).call(
              localId: localId,
              firstName: firstName,
              lastName: lastName,
              email: email,
              phone: phone,
            );
      }
      state = const ContactFormState(isSaving: false);
      return saved;
    } catch (e) {
      state = ContactFormState(
        isSaving: false,
        errorMessage: 'Failed to save contact: $e',
      );
      return null;
    } finally {
      _inFlight = false;
    }
  }
}

final contactFormControllerProvider =
    NotifierProvider<ContactFormController, ContactFormState>(
  ContactFormController.new,
);

class SyncStatusController extends Notifier<bool> {
  @override
  bool build() => false;

  Future<void> retryItem(int queueId) async {
    state = true;
    try {
      await ref.read(retrySyncUseCaseProvider).retryItem(queueId);
    } finally {
      state = false;
    }
  }

  Future<void> retryAll() async {
    state = true;
    try {
      await ref.read(retrySyncUseCaseProvider).retryAll();
    } finally {
      state = false;
    }
  }
}

final syncStatusControllerProvider =
    NotifierProvider<SyncStatusController, bool>(SyncStatusController.new);

