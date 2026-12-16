import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/entities/contact.dart';
import '../../domain/entities/sync_summary.dart';
import '../providers/contacts_providers.dart';
import '../widgets/contact_list_tile.dart';
import '../widgets/offline_banner.dart';

class ContactsHomeScreen extends ConsumerStatefulWidget {
  const ContactsHomeScreen({super.key});

  @override
  ConsumerState<ContactsHomeScreen> createState() => _ContactsHomeScreenState();
}

class _ContactsHomeScreenState extends ConsumerState<ContactsHomeScreen> {
  final _scrollController = ScrollController();
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels >=
        position.maxScrollExtent - AppConstants.scrollLoadThresholdPx) {
      ref.read(contactsListControllerProvider.notifier).loadNextPage();
    }
  }

  Future<void> _handleRefresh() async {
    final failure =
        await ref.read(contactsListControllerProvider.notifier).refresh();
    if (!mounted || failure == null) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(failure.message)));
  }

  @override
  Widget build(BuildContext context) {
    final uiState = ref.watch(contactsListControllerProvider);
    final isOnlineAsync = ref.watch(connectivityStreamProvider);
    final isOnline = isOnlineAsync.value ?? true;
    final syncSummary =
        ref.watch(syncSummaryStreamProvider).value ?? const SyncSummary();

    final contactsAsync = uiState.isSearching
        ? ref.watch(searchResultsStreamProvider)
        : ref.watch(contactsStreamProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Contacts'),
        actions: [
          _SyncSummaryButton(
            summary: syncSummary,
            onPressed: () => context.push('/sync'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (!isOnline) const OfflineBanner(),
            _SearchBarHeader(
              controller: _searchController,
              query: uiState.searchQuery,
              isSearchingRemote: uiState.isSearchingRemote,
              showLocalHint: uiState.searchLocalOnlyHint,
              onChanged: (value) => ref
                  .read(contactsListControllerProvider.notifier)
                  .onSearchChanged(value),
              onClear: () {
                _searchController.clear();
                ref.read(contactsListControllerProvider.notifier).clearSearch();
              },
            ),
            Expanded(
              child: contactsAsync.when(
                loading: () => const _InitialLoadingView(),
                error: (err, _) => _StateMessageView(
                  icon: Icons.error_outline_rounded,
                  title: 'Could not load contacts',
                  message: err.toString(),
                  buttonLabel: 'Retry',
                  onRetry: () => ref
                      .read(contactsListControllerProvider.notifier)
                      .initialize(),
                ),
                data: (contacts) => _buildBody(
                  context,
                  contacts: contacts,
                  uiState: uiState,
                ),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/contact/new'),
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('Add'),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context, {
    required List<Contact> contacts,
    required ContactsListUiState uiState,
  }) {
    if (uiState.isSearching) {
      if (contacts.isEmpty) {
        return _StateMessageView(
          icon: Icons.search_off_rounded,
          title: 'No matching contacts',
          message: 'No contacts matched "${uiState.searchQuery.trim()}".',
          buttonLabel: 'Clear search',
          onRetry: () {
            _searchController.clear();
            ref.read(contactsListControllerProvider.notifier).clearSearch();
          },
        );
      }
      return ListView.builder(
        padding: const EdgeInsets.only(top: 4, bottom: 88),
        itemCount: contacts.length,
        itemBuilder: (context, index) {
          final contact = contacts[index];
          return ContactListTile(
            contact: contact,
            onTap: () => context.push('/contact/${contact.localId}'),
          );
        },
      );
    }

    if (uiState.isInitialLoading && contacts.isEmpty) {
      return const _InitialLoadingView();
    }

    if (contacts.isEmpty && uiState.initialError != null) {
      final isOfflineErr = uiState.initialError is OfflineFailure;
      return _StateMessageView(
        icon: isOfflineErr
            ? Icons.cloud_off_rounded
            : Icons.error_outline_rounded,
        title: isOfflineErr ? 'No cached contacts' : 'Failed to load contacts',
        message: uiState.initialError!.message,
        buttonLabel: 'Retry',
        onRetry: () =>
            ref.read(contactsListControllerProvider.notifier).initialize(),
      );
    }

    if (contacts.isEmpty) {
      return _StateMessageView(
        icon: Icons.contacts_outlined,
        title: 'No contacts yet',
        message: 'Pull down to refresh or tap Add to create a contact.',
        buttonLabel: 'Refresh',
        onRetry: _handleRefresh,
      );
    }

    return RefreshIndicator(
      onRefresh: _handleRefresh,
      child: ListView.builder(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(top: 4, bottom: 88),
        itemCount: contacts.length + 1,
        itemBuilder: (context, index) {
          if (index == contacts.length) {
            return _PaginationFooter(
              isLoadingMore: uiState.isLoadingMore,
              footerError: uiState.footerError,
              hasMore: uiState.hasMore,
              onRetry: () => ref
                  .read(contactsListControllerProvider.notifier)
                  .loadNextPage(),
            );
          }
          final contact = contacts[index];
          return ContactListTile(
            contact: contact,
            onTap: () => context.push('/contact/${contact.localId}'),
          );
        },
      ),
    );
  }
}

class _SyncSummaryButton extends StatelessWidget {
  const _SyncSummaryButton({
    required this.summary,
    required this.onPressed,
  });

  final SyncSummary summary;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final statusColors = Theme.of(context).extension<AppStatusColors>()!;
    final colorScheme = Theme.of(context).colorScheme;

    final String label;
    final IconData icon;
    final Color bg;
    final Color fg;

    if (summary.hasFailed && summary.hasPending) {
      label = '${summary.activePendingCount} pending · ${summary.failedCount} failed';
      icon = Icons.sync_problem_rounded;
      bg = colorScheme.errorContainer;
      fg = colorScheme.onErrorContainer;
    } else if (summary.hasFailed) {
      label = '${summary.failedCount} failed';
      icon = Icons.error_outline_rounded;
      bg = colorScheme.errorContainer;
      fg = colorScheme.onErrorContainer;
    } else if (summary.hasPending) {
      label = '${summary.activePendingCount} pending';
      icon = Icons.sync_rounded;
      bg = statusColors.pendingContainer;
      fg = statusColors.onPendingContainer;
    } else {
      label = 'Synced';
      icon = Icons.cloud_done_outlined;
      bg = statusColors.successContainer;
      fg = statusColors.onSuccessContainer;
    }

    return Semantics(
      button: true,
      label: 'Sync status: $label',
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: fg),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: fg,
                        fontWeight: FontWeight.w600,
                      ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SearchBarHeader extends StatelessWidget {
  const _SearchBarHeader({
    required this.controller,
    required this.query,
    required this.isSearchingRemote,
    required this.showLocalHint,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final String query;
  final bool isSearchingRemote;
  final bool showLocalHint;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: controller,
            onChanged: onChanged,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Search by name or email',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: query.isNotEmpty
                  ? IconButton(
                      tooltip: 'Clear search',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: onClear,
                    )
                  : null,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(999),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(999),
                borderSide: BorderSide(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
            ),
          ),
          if (isSearchingRemote)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: LinearProgressIndicator(minHeight: 2),
            ),
          if (showLocalHint && query.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 4),
              child: Text(
                'Showing local results',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PaginationFooter extends StatelessWidget {
  const _PaginationFooter({
    required this.isLoadingMore,
    required this.footerError,
    required this.hasMore,
    required this.onRetry,
  });

  final bool isLoadingMore;
  final Failure? footerError;
  final bool hasMore;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (isLoadingMore) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (footerError != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                footerError!.message,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.error,
                    ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 12),
            OutlinedButton(
              onPressed: onRetry,
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }
    if (!hasMore) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: Text(
            'No more contacts',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
        ),
      );
    }
    return const SizedBox(height: 16);
  }
}

class _InitialLoadingView extends StatelessWidget {
  const _InitialLoadingView();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(),
          SizedBox(height: 16),
          Text('Loading contacts...'),
        ],
      ),
    );
  }
}

class _StateMessageView extends StatelessWidget {
  const _StateMessageView({
    required this.icon,
    required this.title,
    required this.message,
    required this.buttonLabel,
    required this.onRetry,
  });

  final IconData icon;
  final String title;
  final String message;
  final String buttonLabel;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            Text(
              title,
              style: theme.textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              message,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: Text(buttonLabel),
            ),
          ],
        ),
      ),
    );
  }
}

