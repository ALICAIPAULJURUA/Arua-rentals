import 'package:arua_rentals/features/auth/presentation/auth_providers.dart';
import 'package:arua_rentals/features/listings/data/app_config.dart';
import 'package:arua_rentals/features/listings/data/listing.dart';
import 'package:arua_rentals/features/listings/data/listing_sort.dart';
import 'package:arua_rentals/features/listings/presentation/app_config_providers.dart';
import 'package:arua_rentals/features/listings/presentation/listing_detail_screen.dart';
import 'package:arua_rentals/features/listings/presentation/listings_browse_provider.dart';
import 'package:arua_rentals/features/listings/presentation/public_listings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('property browse displays only properties and bedrooms filter', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          supabaseAuthStateProvider.overrideWith((ref) => Stream.value(null)),
          currentAppUserProvider.overrideWith((ref) async => null),
          appConfigProvider.overrideWith(
            (ref) async => const AppConfig(categories: [], areas: []),
          ),
          featuredListingsProvider.overrideWith((ref) async => []),
          listingsBrowseProvider.overrideWith(_PropertyBrowseController.new),
        ],
        child: const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(1.3)),
            child: PublicListingsScreen(typeFilter: ListingType.property),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Explore properties'), findsOneWidget);
    expect(find.text('2 bed'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('2 bed'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -700));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Property apartment'), findsOneWidget);
    expect(find.text('Service plumber'), findsNothing);
  });

  testWidgets('services browse displays only services', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          supabaseAuthStateProvider.overrideWith((ref) => Stream.value(null)),
          currentAppUserProvider.overrideWith((ref) async => null),
          appConfigProvider.overrideWith(
            (ref) async => const AppConfig(categories: [], areas: []),
          ),
          featuredListingsProvider.overrideWith((ref) async => []),
          listingsBrowseProvider.overrideWith(_ServiceBrowseController.new),
        ],
        child: const MaterialApp(
          home: PublicListingsScreen(typeFilter: ListingType.service),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -700));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Local services'), findsOneWidget);
    expect(find.text('Service plumber'), findsOneWidget);
    expect(find.text('Property apartment'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('listing detail handles missing image and narrow contact tray', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final listing = _listing(
      ListingType.property,
      title: 'A very long executive property title for responsive overflow testing',
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          supabaseAuthStateProvider.overrideWith((ref) => Stream.value(null)),
          currentAppUserProvider.overrideWith((ref) async => null),
          listingDetailProvider.overrideWith((ref, id) async => listing),
        ],
        child: const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(1.3)),
            child: ListingDetailScreen(listingId: 'listing-id'),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.textContaining('very long executive'), findsWidgets);
    expect(find.text('Call'), findsOneWidget);
    expect(find.text('WhatsApp'), findsOneWidget);
    expect(find.text('Chat'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _PropertyBrowseController extends ListingsBrowseController {
  @override
  Future<ListingsBrowseState> build() async => _propertyState();

  @override
  Future<void> applyFilters({
    String? category,
    String? area,
    String? keyword,
    ListingType? type,
    int? bedrooms,
    ListingSort sort = ListingSort.newest,
  }) async {
    state = AsyncData(
      bedrooms == null
          ? _propertyState()
          : ListingsBrowseState(
              items: [if (bedrooms <= 2) _listing(ListingType.property)],
              category: category,
              area: area,
              keyword: keyword,
              sort: sort,
              type: ListingType.property,
              bedrooms: bedrooms,
              hasMore: false,
            ),
    );
  }
}

class _ServiceBrowseController extends ListingsBrowseController {
  @override
  Future<ListingsBrowseState> build() async => ListingsBrowseState(
    items: [_listing(ListingType.service)],
    category: null,
    area: null,
    keyword: null,
    sort: ListingSort.newest,
    type: ListingType.service,
    hasMore: false,
  );

  @override
  Future<void> applyFilters({
    String? category,
    String? area,
    String? keyword,
    ListingType? type,
    int? bedrooms,
    ListingSort sort = ListingSort.newest,
  }) async {
    state = AsyncData(
      ListingsBrowseState(
        items: [_listing(ListingType.service)],
        category: category,
        area: area,
        keyword: keyword,
        sort: sort,
        type: ListingType.service,
        bedrooms: bedrooms,
        hasMore: false,
      ),
    );
  }
}

ListingsBrowseState _propertyState() => ListingsBrowseState(
  items: [_listing(ListingType.property)],
  category: null,
  area: null,
  keyword: null,
  sort: ListingSort.newest,
  type: ListingType.property,
  hasMore: false,
);

Listing _listing(ListingType type, {String? title}) => Listing(
  id: type == ListingType.property ? 'property-id' : 'service-id',
  ownerId: 'owner-id',
  ownerName: '',
  ownerPhone: '+256700000000',
  type: type,
  category: type == ListingType.property ? 'Rentals' : 'Plumbing',
  title:
      title ??
      (type == ListingType.property ? 'Property apartment' : 'Service plumber'),
  description: '',
  priceUgx: 350000,
  priceUnit: type == ListingType.property
      ? ListingPriceUnit.month
      : ListingPriceUnit.job,
  area: '',
  amenities: const [],
  imageUrls: const [],
  thumbnailUrl: '',
  searchKeywords: const [],
  status: ListingStatus.approved,
  ratingAvg: 0,
  ratingCount: 0,
  isFeatured: false,
  bedrooms: type == ListingType.property ? 2 : null,
);
