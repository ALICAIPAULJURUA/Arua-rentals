import 'dart:async';

import 'package:arua_rentals/core/errors/app_exception.dart';
import 'package:arua_rentals/features/auth/presentation/auth_providers.dart';
import 'package:arua_rentals/features/favorites/data/favorites_repository.dart';
import 'package:arua_rentals/features/favorites/presentation/favorites_providers.dart';
import 'package:arua_rentals/features/favorites/presentation/favorites_screen.dart';
import 'package:arua_rentals/features/listings/data/listing.dart';
import 'package:arua_rentals/features/listings/presentation/listing_copy.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _firstUserId = 'a1000000-0000-4000-8000-000000000001';
const _secondUserId = 'a1000000-0000-4000-8000-000000000002';
const _firstListingId = 'b1000000-0000-4000-8000-000000000001';
const _secondListingId = 'b1000000-0000-4000-8000-000000000002';

void main() {
  test(
    'saving from another screen reloads the cached favorites page',
    () async {
      final events = StreamController<User?>.broadcast(sync: true);
      final repository = _FakeFavoritesRepository();
      final container = _makeContainer(events.stream, repository);
      final subscription = container.listen(favoritesPageProvider, (_, _) {});
      addTearDown(() async {
        subscription.close();
        container.dispose();
        await events.close();
        await repository.dispose();
      });

      events.add(_user(_firstUserId));
      final initial = await container.read(favoritesPageProvider.future);
      expect(initial.items, isEmpty);

      await container
          .read(favoriteToggleProvider.notifier)
          .setSaved(_listing(_firstListingId), saved: true);
      final refreshed = await container.read(favoritesPageProvider.future);

      expect(repository.pageRequests, contains(_firstUserId));
      expect(repository.pageRequests.length, greaterThanOrEqualTo(2));
      expect(refreshed.items.map((item) => item.listingId), [_firstListingId]);
    },
  );

  test('switching accounts loads only the new account favorites', () async {
    final events = StreamController<User?>.broadcast(sync: true);
    final repository = _FakeFavoritesRepository(
      savedByUser: {
        _firstUserId: [_listing(_firstListingId)],
        _secondUserId: [_listing(_secondListingId)],
      },
    );
    final container = _makeContainer(events.stream, repository);
    final subscription = container.listen(favoritesPageProvider, (_, _) {});
    addTearDown(() async {
      subscription.close();
      container.dispose();
      await events.close();
      await repository.dispose();
    });

    events.add(_user(_firstUserId));
    final firstPage = await container.read(favoritesPageProvider.future);
    expect(firstPage.items.single.listingId, _firstListingId);

    events.add(_user(_secondUserId));
    await Future<void>.delayed(Duration.zero);
    final secondPage = await container.read(favoritesPageProvider.future);

    expect(repository.pageRequests.first, _firstUserId);
    expect(repository.pageRequests.last, _secondUserId);
    expect(secondPage.items.single.listingId, _secondListingId);
  });

  testWidgets('shows the empty favorites state', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          favoritesPageProvider.overrideWith(_EmptyFavoritesPageController.new),
        ],
        child: const MaterialApp(home: FavoritesScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(ListingCopy.noFavoritesTitle), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows a retryable error when favorites cannot load', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          favoritesPageProvider.overrideWith(_ErrorFavoritesPageController.new),
        ],
        child: const MaterialApp(home: FavoritesScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(ListingCopy.favoritesError), findsOneWidget);
    expect(find.text(ListingCopy.retry), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('explains when a favorite image cannot be loaded', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          favoritesPageProvider.overrideWith(
            _UnavailableImageFavoritesPageController.new,
          ),
        ],
        child: const MaterialApp(home: FavoritesScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining(ListingCopy.favoriteImageUnavailable),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}

ProviderContainer _makeContainer(
  Stream<User?> authEvents,
  _FakeFavoritesRepository repository,
) => ProviderContainer(
  overrides: [
    supabaseAuthStateProvider.overrideWith((ref) => authEvents),
    favoritesRepositoryProvider.overrideWithValue(repository),
  ],
);

User _user(String uid) => User.fromJson({
  'id': uid,
  'aud': 'authenticated',
  'role': 'authenticated',
  'email': 'tenant@example.test',
  'app_metadata': <String, dynamic>{},
  'user_metadata': <String, dynamic>{},
  'created_at': '2026-01-01T00:00:00.000Z',
})!;

Listing _listing(String id) => Listing(
  id: id,
  ownerId: 'owner-id',
  ownerName: 'Owner',
  ownerPhone: '+256700111222',
  type: ListingType.property,
  category: 'Rentals',
  title: 'Arua room',
  description: 'A test listing.',
  priceUgx: 350000,
  priceUnit: ListingPriceUnit.month,
  area: 'Oli',
  amenities: const [],
  imageUrls: const [],
  thumbnailUrl: '',
  searchKeywords: const [],
  status: ListingStatus.approved,
  ratingAvg: 0,
  ratingCount: 0,
  isFeatured: false,
);

class _EmptyFavoritesPageController extends FavoritesPageController {
  @override
  Future<FavoritesPageState> build() async =>
      const FavoritesPageState(items: [], hasMore: false);
}

class _ErrorFavoritesPageController extends FavoritesPageController {
  @override
  Future<FavoritesPageState> build() async {
    throw const AppException('offline');
  }
}

class _UnavailableImageFavoritesPageController extends FavoritesPageController {
  @override
  Future<FavoritesPageState> build() async => FavoritesPageState(
    items: [
      FavoriteListing(
        listingId: _firstListingId,
        createdAt: DateTime.utc(2026, 1, 1),
        listing: _listing(_firstListingId),
        hasUnavailableImage: true,
      ),
    ],
    hasMore: false,
  );
}

class _FakeFavoritesRepository extends FavoritesRepository {
  factory _FakeFavoritesRepository({
    Map<String, List<Listing>> savedByUser = const {},
  }) {
    final client = SupabaseClient(
      'https://test-project.supabase.co',
      'sb_publishable_test',
    );
    return _FakeFavoritesRepository._(client, savedByUser: savedByUser);
  }

  _FakeFavoritesRepository._(
    SupabaseClient client, {
    required Map<String, List<Listing>> savedByUser,
  }) : _client = client,
       savedByUser = {
         for (final entry in savedByUser.entries)
           entry.key: List<Listing>.of(entry.value),
       },
       super(client: client);

  final SupabaseClient _client;
  final Map<String, List<Listing>> savedByUser;
  final pageRequests = <String>[];

  Future<void> dispose() async {
    await _client.dispose();
  }

  @override
  Future<FavoriteListingsPage> getPage(
    String uid, {
    int limit = 20,
    FavoriteCursor? startAfter,
  }) async {
    pageRequests.add(uid);
    final items = [
      for (final listing in savedByUser[uid] ?? [])
        FavoriteListing(
          listingId: listing.id,
          createdAt: DateTime.utc(2026, 1, 1),
          listing: listing,
        ),
    ];
    return FavoriteListingsPage(items: items, nextCursor: null);
  }

  @override
  Future<void> setSaved(
    String uid,
    Listing listing, {
    required bool saved,
  }) async {
    final userItems = savedByUser.putIfAbsent(uid, () => []);
    userItems.removeWhere((item) => item.id == listing.id);
    if (saved) userItems.add(listing);
  }
}
