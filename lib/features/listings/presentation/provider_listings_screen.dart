import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/constants/ugx_formatter.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_components.dart';
import '../../../core/widgets/app_network_image.dart';
import '../../../core/widgets/app_back_button.dart';
import '../../../core/widgets/fallback_pop_scope.dart';
import '../../../core/widgets/error_view.dart';
import '../data/listing.dart';
import '../data/supabase_listings_repository.dart';
import 'listing_copy.dart';
import 'listing_form_screen.dart';
import 'listings_providers.dart';

class ProviderListingsScreen extends ConsumerStatefulWidget {
  const ProviderListingsScreen({super.key});

  @override
  ConsumerState<ProviderListingsScreen> createState() =>
      _ProviderListingsScreenState();
}

class _ProviderListingsScreenState
    extends ConsumerState<ProviderListingsScreen> {
  static const _pageSize = 20;
  late Future<SupabaseListingPage> _pageFuture;
  final _cursors = <ListingCursor?>[null];
  int _pageIndex = 0;
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    _loadPage();
  }

  void _loadPage() {
    _pageFuture = ref
        .read(listingsRepositoryProvider)
        .getOwnerListings(limit: _pageSize, startAfter: _cursors[_pageIndex]);
  }

  Future<void> _refresh() async {
    ref.invalidate(ownerListingStatsProvider);
    setState(() {
      _pageIndex = 0;
      _cursors
        ..clear()
        ..add(null);
      _loadPage();
    });
    try {
      await _pageFuture;
    } on AppException {
      // The FutureBuilder renders the error state.
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= AppLayout.wideBreakpoint;
    final body = _selectedIndex == 0
        ? _buildDashboard(context)
        : _buildListings(context);
    return FallbackPopScope(
      fallbackRoute: '/',
      child: Scaffold(
        appBar: AppBar(
          leading: const AppBackButton(fallbackRoute: '/'),
          title: Text(
            _selectedIndex == 0 ? 'Owner dashboard' : ListingCopy.providerTitle,
          ),
          actions: [
            IconButton(
              tooltip: ListingCopy.inbox,
              onPressed: () => context.go('/chat'),
              icon: const Icon(Icons.forum_outlined),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: wide
              ? Row(
                  children: [
                    NavigationRail(
                      selectedIndex: _selectedIndex,
                      onDestinationSelected: _onNavigationSelected,
                      labelType: NavigationRailLabelType.all,
                      destinations: const [
                        NavigationRailDestination(
                          icon: Icon(Icons.dashboard_outlined),
                          label: Text('Dashboard'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.home_work_outlined),
                          label: Text('My listings'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.add_circle_outline),
                          label: Text('Add listing'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.forum_outlined),
                          label: Text('Messages'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.favorite_border),
                          label: Text('Saved'),
                        ),
                      ],
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(child: body),
                  ],
                )
              : body,
        ),
        bottomNavigationBar: wide
            ? null
            : NavigationBar(
                selectedIndex: _selectedIndex < 2
                    ? _selectedIndex
                    : _selectedIndex == 3
                    ? 3
                    : 4,
                onDestinationSelected: _onNavigationSelected,
                destinations: const [
                  NavigationDestination(
                    icon: Icon(Icons.dashboard_outlined),
                    selectedIcon: Icon(Icons.dashboard),
                    label: 'Dashboard',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.home_work_outlined),
                    selectedIcon: Icon(Icons.home_work),
                    label: 'Listings',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.add_circle_outline),
                    label: 'Add',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.forum_outlined),
                    label: 'Messages',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.favorite_border),
                    label: 'Saved',
                  ),
                ],
              ),
        floatingActionButton: _selectedIndex == 0
            ? FloatingActionButton.extended(
                onPressed: () => _openForm(),
                icon: const Icon(Icons.add),
                label: const Text(ListingCopy.newListing),
              )
            : null,
      ),
    );
  }

  void _onNavigationSelected(int index) {
    if (index == 2) {
      _openForm();
      return;
    }
    if (index == 3) {
      context.go('/chat');
      return;
    }
    if (index == 4) {
      context.go('/favorites');
      return;
    }
    if (index == _selectedIndex) return;
    setState(() => _selectedIndex = index);
  }

  Widget _buildDashboard(BuildContext context) {
    final stats = ref.watch(ownerListingStatsProvider);
    return RefreshIndicator(
      onRefresh: () async {
        await _refresh();
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          AppSectionHeader(
            title: 'Listing overview',
            subtitle: 'Your current property and service portfolio',
            action: AppPrimaryButton(
              label: ListingCopy.newListing,
              icon: Icons.add,
              onPressed: () => _openForm(),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          stats.when(
            loading: () => const LinearProgressIndicator(),
            error: (error, stackTrace) => ErrorView(
              message: _errorMessage(error),
              retryLabel: ListingCopy.retry,
              onRetry: () => ref.invalidate(ownerListingStatsProvider),
            ),
            data: (value) => LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= AppLayout.wideBreakpoint
                    ? 4
                    : 2;
                final width =
                    (constraints.maxWidth - AppSpacing.sm * (columns - 1)) /
                    columns;
                return Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    SizedBox(
                      width: width,
                      child: AppMetricCard(
                        label: 'Total listings',
                        value: '${value.total}',
                        icon: Icons.home_work_outlined,
                      ),
                    ),
                    SizedBox(
                      width: width,
                      child: AppMetricCard(
                        label: 'Approved',
                        value: '${value.approved}',
                        icon: Icons.check_circle_outline,
                      ),
                    ),
                    SizedBox(
                      width: width,
                      child: AppMetricCard(
                        label: 'Pending',
                        value: '${value.pending}',
                        icon: Icons.schedule,
                      ),
                    ),
                    SizedBox(
                      width: width,
                      child: AppMetricCard(
                        label: 'Rejected',
                        value: '${value.rejected}',
                        icon: Icons.cancel_outlined,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          AppSectionHeader(
            title: 'Recent listings',
            action: TextButton(
              onPressed: () => setState(() => _selectedIndex = 1),
              child: const Text('Manage all'),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          FutureBuilder<SupabaseListingPage>(
            future: _pageFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Column(
                  children: [
                    AppLoadingShimmerCard(),
                    SizedBox(height: AppSpacing.sm),
                    AppLoadingShimmerCard(),
                  ],
                );
              }
              if (snapshot.hasError) {
                return ErrorView(
                  message: _errorMessage(snapshot.error),
                  retryLabel: ListingCopy.retry,
                  onRetry: () => setState(_loadPage),
                );
              }
              final page = snapshot.data!;
              if (page.items.isEmpty) {
                return AppEmptyStateCard(
                  title: 'No listings yet',
                  message: 'Add your first property or service listing to get started.',
                  actionLabel: ListingCopy.newListing,
                  onAction: () => _openForm(),
                );
              }
              return Column(
                children: [
                  for (final listing in page.items.take(5))
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: ProviderListingCard(
                        listing: listing,
                        onEdit: () => _edit(listing),
                        onDelete: () => _delete(listing),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildListings(BuildContext context) => RefreshIndicator(
    onRefresh: _refresh,
    child: FutureBuilder<SupabaseListingPage>(
      future: _pageFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(AppSpacing.md),
            children: const [
              AppLoadingShimmerCard(),
              SizedBox(height: AppSpacing.sm),
              AppLoadingShimmerCard(),
              SizedBox(height: AppSpacing.sm),
              AppLoadingShimmerCard(),
            ],
          );
        }
        if (snapshot.hasError) {
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              SizedBox(
                height: AppLayout.statePlaceholderHeight,
                child: ErrorView(
                  message: _errorMessage(snapshot.error),
                  retryLabel: ListingCopy.retry,
                  onRetry: () => setState(_loadPage),
                ),
              ),
            ],
          );
        }
        final page = snapshot.data!;
        if (page.items.isEmpty) {
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              AppEmptyStateCard(
                title: 'No listings yet',
                message: 'Add a property or service to start managing your listings.',
                actionLabel: ListingCopy.newListing,
                onAction: () => _openForm(),
              ),
            ],
          );
        }
        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            const SizedBox(height: AppSpacing.xs),
            AppSectionHeader(
              title: 'My listings',
              subtitle: '${page.items.length} listing(s) on this page',
            ),
            const SizedBox(height: AppSpacing.sm),
            for (final listing in page.items)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: ProviderListingCard(
                  listing: listing,
                  onEdit: () => _edit(listing),
                  onDelete: () => _delete(listing),
                ),
              ),
            _PageControls(
              canPrevious: _pageIndex > 0,
              canNext: page.nextCursor != null,
              onPrevious: _previousPage,
              onNext: () => _nextPage(page.nextCursor),
            ),
          ],
        );
      },
    ),
  );

  Future<void> _openForm({Listing? listing}) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => ListingFormScreen(listing: listing)),
    );
    if (changed == true && mounted) {
      ref.invalidate(ownerListingStatsProvider);
      setState(_loadPage);
    }
  }

  Future<void> _edit(Listing listing) => _openForm(listing: listing);

  Future<void> _delete(Listing listing) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(ListingCopy.deleteQuestion),
        content: const Text(ListingCopy.deleteWarning),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(ListingCopy.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(ListingCopy.delete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(listingsRepositoryProvider).delete(listing.id);
      if (mounted) {
        ref.invalidate(ownerListingStatsProvider);
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text(ListingCopy.deleted)));
        setState(_loadPage);
      }
    } on AppException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  void _nextPage(ListingCursor? cursor) {
    if (cursor == null) return;
    setState(() {
      _cursors.add(cursor);
      _pageIndex++;
      _loadPage();
    });
  }

  void _previousPage() {
    if (_pageIndex == 0) return;
    setState(() {
      _pageIndex--;
      _loadPage();
    });
  }
}

class ProviderListingCard extends StatelessWidget {
  const ProviderListingCard({
    required this.listing,
    required this.onEdit,
    required this.onDelete,
    super.key,
  });

  final Listing listing;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth >= AppLayout.phoneBreakpoint;
      return Card(
        clipBehavior: Clip.antiAlias,
        child: wide
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 240, child: _image()),
                  Expanded(child: _details(context)),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [_image(), _details(context)],
              ),
      );
    },
  );

  Widget _image() => AspectRatio(
    aspectRatio: AppLayout.listingImageAspectRatio,
    child: Stack(
      fit: StackFit.expand,
      children: [
        AppNetworkImage(
          imageUrl: listing.thumbnailUrl,
          semanticLabel: listing.title,
        ),
        Positioned(
          left: AppSpacing.sm,
          top: AppSpacing.sm,
          child: AppStatusBadge(
            status: switch (listing.status) {
              ListingStatus.pending => AppStatusKind.pending,
              ListingStatus.approved => AppStatusKind.approved,
              ListingStatus.rejected => AppStatusKind.rejected,
            },
            label: _statusText(listing.status),
          ),
        ),
      ],
    ),
  );

  Widget _details(BuildContext context) => Padding(
    padding: const EdgeInsets.all(AppSpacing.md),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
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
        const SizedBox(height: AppSpacing.xs),
        Text(
          listing.title,
          style: Theme.of(context).textTheme.titleMedium,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: AppSpacing.xs),
        AppPricePill(
          price: formatUgx(listing.priceUgx),
          unit: '/ ${_priceUnit(listing.priceUnit)}',
        ),
        const SizedBox(height: AppSpacing.xs),
        AppLocationLine(location: listing.area, category: listing.category),
        if (listing.rejectionReason?.trim().isNotEmpty == true) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            '${ListingCopy.moderationReason}: ${listing.rejectionReason}',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: Theme.of(context).colorScheme.error),
          ),
        ],
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [
            OutlinedButton.icon(
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined),
              label: const Text(ListingCopy.edit),
            ),
            TextButton.icon(
              onPressed: onDelete,
              icon: const Icon(Icons.delete_outline),
              label: const Text(ListingCopy.delete),
            ),
          ],
        ),
      ],
    ),
  );

  String _priceUnit(ListingPriceUnit unit) => switch (unit) {
    ListingPriceUnit.month => ListingCopy.perMonth,
    ListingPriceUnit.job => ListingCopy.perJob,
    ListingPriceUnit.hour => ListingCopy.perHour,
    ListingPriceUnit.fixed => ListingCopy.fixedPrice,
  };

  String _statusText(ListingStatus status) => switch (status) {
    ListingStatus.approved => ListingCopy.statusLive,
    ListingStatus.pending => ListingCopy.statusPending,
    ListingStatus.rejected => ListingCopy.statusRejected,
  };
}

class _PageControls extends StatelessWidget {
  const _PageControls({
    required this.canPrevious,
    required this.canNext,
    required this.onPrevious,
    required this.onNext,
  });

  final bool canPrevious;
  final bool canNext;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      TextButton(
        onPressed: canPrevious ? onPrevious : null,
        child: const Text(ListingCopy.previousPage),
      ),
      TextButton(
        onPressed: canNext ? onNext : null,
        child: const Text(ListingCopy.nextPage),
      ),
    ],
  );
}

String _errorMessage(Object? error) =>
    error is AppException ? error.message : ListingCopy.noListings;
