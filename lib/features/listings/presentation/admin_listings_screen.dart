import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/ugx_formatter.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/admin_widgets.dart';
import '../../../core/widgets/app_network_image.dart';
import '../../../core/widgets/app_components.dart';
import '../data/listing.dart';
import '../data/supabase_listings_repository.dart';
import 'listing_copy.dart';
import 'listing_form_screen.dart';
import 'listings_providers.dart';
import '../../admin/presentation/admin_copy.dart';

class AdminListingsScreen extends ConsumerStatefulWidget {
  const AdminListingsScreen({super.key});

  @override
  ConsumerState<AdminListingsScreen> createState() =>
      _AdminListingsScreenState();
}

class _AdminListingsScreenState extends ConsumerState<AdminListingsScreen> {
  static const _pageSize = 20;
  final _searchController = TextEditingController();
  late Future<SupabaseListingPage> _pageFuture;
  final _loadedListings = <Listing>[];
  Timer? _debounce;
  ListingStatus? _status;
  String _keyword = '';
  ListingCursor? _nextCursor;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _loadPage();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _loadPage() {
    _pageFuture = ref
        .read(listingsRepositoryProvider)
        .getAdminListings(status: _status, keyword: _keyword, limit: _pageSize);
  }

  void _resetPages() {
    _loadedListings.clear();
    _nextCursor = null;
    _hasMore = true;
    _loadPage();
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      setState(() {
        _keyword = value.trim().toLowerCase();
        _resetPages();
      });
    });
  }

  Future<void> _refresh() async {
    setState(_resetPages);
    try {
      await _pageFuture;
    } on Object {
      // The FutureBuilder renders the error state.
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      const AdminPageHeader(
        title: AdminCopy.listings,
        subtitle: AdminCopy.listingsSubtitle,
      ),
      AdminFilterBar(
        controller: _searchController,
        searchLabel: ListingCopy.searchListings,
        onSearchChanged: _onSearch,
        clearSearchLabel: AdminCopy.clearSearch,
        onClear: () {
          _searchController.clear();
          _onSearch('');
        },
        filters: [
          Wrap(
            spacing: AppSpacing.xs,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xs,
                  vertical: AppSpacing.md,
                ),
                child: Text(
                  AdminCopy.status,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ),
              ChoiceChip(
                label: const Text(ListingCopy.allStatuses),
                selected: _status == null,
                onSelected: (_) => _setStatus(null),
              ),
              for (final status in ListingStatus.values)
                ChoiceChip(
                  label: Text(_statusLabel(status)),
                  selected: _status == status,
                  onSelected: (_) => _setStatus(status),
                ),
            ],
          ),
        ],
        action: FilledButton.icon(
          onPressed: _openForm,
          icon: const Icon(Icons.add),
          label: const Text(ListingCopy.createTitle),
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      Expanded(
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: FutureBuilder<SupabaseListingPage>(
            future: _pageFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const AdminLoadingList(itemCount: 5);
              }
              if (snapshot.hasError) {
                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    SizedBox(
                      height: AppLayout.statePlaceholderHeight,
                      child: AdminErrorState(
                        message: _errorMessage(snapshot.error),
                        retryLabel: ListingCopy.retry,
                        onRetry: () => setState(_resetPages),
                      ),
                    ),
                  ],
                );
              }
              final page = snapshot.data!;
              final listings = _loadedListings.isEmpty
                  ? page.items
                  : _loadedListings;
              if (listings.isEmpty) {
                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: const [
                    SizedBox(
                      height: AppLayout.statePlaceholderHeight,
                      child: AdminEmptyState(
                        title: ListingCopy.adminListings,
                        message: ListingCopy.noListings,
                      ),
                    ),
                  ],
                );
              }
              final hasNextPage = _loadedListings.isEmpty
                  ? page.nextCursor != null
                  : _hasMore;
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(bottom: AppSpacing.lg),
                children: [
                  for (final listing in listings)
                    _AdminListingCard(
                      listing: listing,
                      isBusy: _busyId == listing.id,
                      onEdit: () => _openForm(listing),
                      onReview: () => context.go('/listing/${listing.id}'),
                      onApprove: () => _approve(listing),
                      onReject: () => _reject(listing),
                      onDelete: () => _delete(listing),
                    ),
                  if (hasNextPage)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.md,
                      ),
                      child: Center(
                        child: OutlinedButton.icon(
                          onPressed: _isLoadingMore
                              ? null
                              : () => _loadMore(page),
                          icon: _isLoadingMore
                              ? const SizedBox.square(
                                  dimension: AppSpacing.md,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.expand_more),
                          label: const Text(AdminCopy.loadMore),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    ],
  );

  void _setStatus(ListingStatus? status) {
    if (_status == status) return;
    setState(() {
      _status = status;
      _resetPages();
    });
  }

  Future<void> _loadMore(SupabaseListingPage currentPage) async {
    final cursor = _nextCursor ?? currentPage.nextCursor;
    if (cursor == null || _isLoadingMore) return;
    setState(() {
      if (_loadedListings.isEmpty) _loadedListings.addAll(currentPage.items);
      _isLoadingMore = true;
    });
    try {
      final page = await ref
          .read(listingsRepositoryProvider)
          .getAdminListings(
            status: _status,
            keyword: _keyword,
            startAfter: cursor,
            limit: _pageSize,
          );
      if (!mounted) return;
      setState(() {
        _loadedListings.addAll(page.items);
        _nextCursor = page.nextCursor;
        _hasMore = page.nextCursor != null;
      });
    } on AppException catch (error) {
      _showMessage(error.message);
    } finally {
      if (mounted) setState(() => _isLoadingMore = false);
    }
  }

  Future<void> _openForm([Listing? listing]) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ListingFormScreen(listing: listing, adminMode: true),
      ),
    );
    if (changed == true && mounted) setState(_resetPages);
  }

  Future<void> _approve(Listing listing) async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: ListingCopy.approvalQuestion,
      details: listing.title,
      cancelLabel: ListingCopy.cancel,
      confirmLabel: ListingCopy.approve,
    );
    if (confirmed != true) return;
    await _perform(
      listing.id,
      () => ref
          .read(listingsRepositoryProvider)
          .setStatus(listing.id, ListingStatus.approved),
      ListingCopy.listingApproved,
    );
  }

  Future<void> _reject(Listing listing) async {
    final reason = await ReasonDialog.show(
      context,
      title: ListingCopy.rejectionTitle,
      label: ListingCopy.rejectionReason,
      cancelLabel: ListingCopy.cancel,
      confirmLabel: ListingCopy.reject,
      requiredMessage: ListingCopy.rejectionReasonRequired,
    );
    if (reason == null) return;
    await _perform(
      listing.id,
      () => ref
          .read(listingsRepositoryProvider)
          .setStatus(
            listing.id,
            ListingStatus.rejected,
            rejectionReason: reason,
          ),
      ListingCopy.listingRejected,
    );
  }

  Future<void> _delete(Listing listing) async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: ListingCopy.deleteQuestion,
      details: ListingCopy.deleteWarning,
      cancelLabel: ListingCopy.cancel,
      confirmLabel: ListingCopy.delete,
    );
    if (confirmed != true) return;
    await _perform(
      listing.id,
      () => ref.read(listingsRepositoryProvider).delete(listing.id),
      ListingCopy.deleted,
    );
  }

  Future<void> _perform(
    String id,
    Future<void> Function() action,
    String successMessage,
  ) async {
    setState(() => _busyId = id);
    try {
      await action();
      if (mounted) {
        _showMessage(successMessage);
        setState(_resetPages);
      }
    } on AppException catch (error) {
      _showMessage(error.message);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}

class _AdminListingCard extends StatelessWidget {
  const _AdminListingCard({
    required this.listing,
    required this.isBusy,
    required this.onEdit,
    required this.onReview,
    required this.onApprove,
    required this.onReject,
    required this.onDelete,
  });

  final Listing listing;
  final bool isBusy;
  final VoidCallback onEdit;
  final VoidCallback onReview;
  final VoidCallback onApprove;
  final VoidCallback onReject;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth >= AppLayout.phoneBreakpoint;
      final image = AspectRatio(
        aspectRatio: AppLayout.listingImageAspectRatio,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          child: AppNetworkImage(
            imageUrl: listing.thumbnailUrl,
            semanticLabel: '${AdminCopy.imagePreview}: ${listing.title}',
          ),
        ),
      );
      final details = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              AppBadge(
                label: listing.type == ListingType.property
                    ? ListingCopy.property
                    : ListingCopy.service,
                kind: AppBadgeKind.primary,
                icon: listing.type == ListingType.property
                    ? Icons.home_work_outlined
                    : Icons.handyman_outlined,
              ),
              StatusBadge(
                status: _statusKind(listing.status),
                label: _statusLabel(listing.status),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            listing.title,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.xxs),
          AppPricePill(
            price: formatUgx(listing.priceUgx),
            unit: '/ ${listing.priceUnit.name}',
          ),
          const SizedBox(height: AppSpacing.xs),
          AppLocationLine(location: listing.area, category: listing.category),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            '${AdminCopy.owner}: ${listing.ownerName.isEmpty ? 'Unavailable' : listing.ownerName}',
            style: Theme.of(context).textTheme.bodySmall,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          if (listing.rejectionReason?.trim().isNotEmpty == true) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              '${ListingCopy.moderationReason}: ${listing.rejectionReason}',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: Theme.of(context).colorScheme.error),
            ),
          ],
        ],
      );
      final actions = Wrap(
        spacing: AppSpacing.xs,
        runSpacing: AppSpacing.xs,
        children: [
          OutlinedButton.icon(
            onPressed: isBusy ? null : onReview,
            icon: const Icon(Icons.visibility_outlined),
            label: const Text('Review'),
          ),
          if (listing.status != ListingStatus.approved)
            FilledButton.icon(
              onPressed: isBusy ? null : onApprove,
              icon: const Icon(Icons.check),
              label: const Text(ListingCopy.approve),
            ),
          if (listing.status != ListingStatus.rejected)
            OutlinedButton.icon(
              onPressed: isBusy ? null : onReject,
              icon: const Icon(Icons.close),
              label: const Text(ListingCopy.reject),
            ),
          _ListingActions(
            listing: listing,
            isBusy: isBusy,
            onEdit: onEdit,
            onApprove: onApprove,
            onReject: onReject,
            onDelete: onDelete,
          ),
        ],
      );
      return Card(
        clipBehavior: Clip.antiAlias,
        child: wide
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 240, child: image),
                  Expanded(
                    child: Padding(
                      padding: AppInsets.phonePage,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          details,
                          const SizedBox(height: AppSpacing.sm),
                          actions,
                        ],
                      ),
                    ),
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  image,
                  Padding(
                    padding: AppInsets.phonePage,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        details,
                        const SizedBox(height: AppSpacing.sm),
                        actions,
                      ],
                    ),
                  ),
                ],
              ),
      );
    },
  );
}

class _ListingActions extends StatelessWidget {
  const _ListingActions({
    required this.listing,
    required this.isBusy,
    required this.onEdit,
    required this.onApprove,
    required this.onReject,
    required this.onDelete,
  });

  final Listing listing;
  final bool isBusy;
  final VoidCallback onEdit;
  final VoidCallback onApprove;
  final VoidCallback onReject;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    tooltip: AdminCopy.actions,
    enabled: !isBusy,
    onSelected: (action) {
      switch (action) {
        case 'edit':
          onEdit();
        case 'approve':
          onApprove();
        case 'reject':
          onReject();
        case 'delete':
          onDelete();
      }
    },
    itemBuilder: (context) => [
      const PopupMenuItem<String>(value: 'edit', child: Text(ListingCopy.edit)),
      const PopupMenuItem<String>(
        value: 'delete',
        child: Text(ListingCopy.delete),
      ),
    ],
    icon: isBusy
        ? const SizedBox.square(
            dimension: AppSpacing.lg,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : const Icon(Icons.more_vert),
  );
}

AdminStatusKind _statusKind(ListingStatus status) => switch (status) {
  ListingStatus.pending => AdminStatusKind.pending,
  ListingStatus.approved => AdminStatusKind.approved,
  ListingStatus.rejected => AdminStatusKind.rejected,
};

String _statusLabel(ListingStatus status) => switch (status) {
  ListingStatus.pending => ListingCopy.statusPending,
  ListingStatus.approved => ListingCopy.statusApproved,
  ListingStatus.rejected => ListingCopy.statusRejected,
};

String _errorMessage(Object? error) =>
    error is AppException ? error.message : AdminCopy.queueError;
