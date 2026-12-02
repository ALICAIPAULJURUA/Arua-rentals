import 'dart:async';

import 'package:arua_rentals/app.dart';
import 'package:arua_rentals/core/router/app_router.dart';
import 'package:arua_rentals/core/widgets/loading_view.dart';
import 'package:arua_rentals/features/admin/data/admin_records.dart';
import 'package:arua_rentals/features/admin/presentation/admin_dashboard_screen.dart';
import 'package:arua_rentals/features/admin/presentation/admin_copy.dart';
import 'package:arua_rentals/features/admin/presentation/admin_providers.dart';
import 'package:arua_rentals/features/auth/data/app_user.dart';
import 'package:arua_rentals/features/auth/data/auth_repository.dart';
import 'package:arua_rentals/features/auth/presentation/auth_providers.dart';
import 'package:arua_rentals/features/auth/presentation/auth_account_screens.dart';
import 'package:arua_rentals/features/auth/presentation/login_screen.dart';
import 'package:arua_rentals/features/auth/presentation/register_screen.dart';
import 'package:arua_rentals/features/chat/presentation/chat_providers.dart';
import 'package:arua_rentals/features/listings/data/app_config.dart';
import 'package:arua_rentals/features/listings/data/listing.dart';
import 'package:arua_rentals/features/listings/data/listing_sort.dart';
import 'package:arua_rentals/features/listings/presentation/app_config_providers.dart';
import 'package:arua_rentals/features/listings/presentation/listing_detail_screen.dart';
import 'package:arua_rentals/features/listings/presentation/public_listings_screen.dart';
import 'package:arua_rentals/features/listings/presentation/listings_browse_provider.dart';
import 'package:arua_rentals/features/listings/presentation/listings_providers.dart';
import 'package:arua_rentals/features/listings/presentation/provider_listings_screen.dart';
import 'package:arua_rentals/features/listings/data/supabase_listings_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

class _UnauthenticatedRepository implements AuthRepository {
  @override
  Stream<supabase.User?> get authStateChanges => Stream.value(null);

  @override
  Stream<supabase.AuthState> get authEvents => const Stream.empty();

  @override
  supabase.User? get currentUser => null;

  @override
  Future<AppUser?> loadUser(
    String uid, {
    bool hasAdminClaim = false,
    bool hasSuperAdminClaim = false,
    String? authEmail,
  }) async => null;

  @override
  Future<AppUser> loadOrCreateUser(supabase.User authUser) =>
      throw UnimplementedError();

  @override
  Future<RegistrationResult> register({
    required String email,
    required String password,
    required String name,
    required String phone,
    RoleRequest? roleRequest,
  }) => throw UnimplementedError();

  @override
  Future<void> login({required String email, required String password}) async =>
      throw UnimplementedError();

  @override
  Future<void> refreshSession() async {}

  @override
  Future<void> logout() async {}

  @override
  Future<void> sendPasswordResetEmail(String email) =>
      throw UnimplementedError();

  @override
  Future<void> updatePassword(String password) => throw UnimplementedError();

  @override
  Future<AppUser> updateProfile({
    required String name,
    required String phone,
  }) => throw UnimplementedError();

  @override
  Future<void> requestRole({
    required AppUser profile,
    required RoleRequest requestedRole,
  }) => throw UnimplementedError();
}

void main() {
  late ProviderContainer container;

  setUp(() {
    container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(_UnauthenticatedRepository()),
        appConfigProvider.overrideWith(
          (ref) async => const AppConfig(categories: [], areas: []),
        ),
        featuredListingsProvider.overrideWith((ref) async => []),
        listingsBrowseProvider.overrideWith(_EmptyBrowseController.new),
        listingDetailProvider.overrideWith((ref, id) async => _testListing(id)),
      ],
    );
  });

  tearDown(() {
    container.dispose();
  });

  testWidgets('unauthenticated visitors can browse the public home', (
    tester,
  ) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const AruaCityFinderApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(PublicListingsScreen), findsOneWidget);
    expect(find.text('Arua City Finder'), findsOneWidget);
  });

  testWidgets('signed-out visitors can open a shared listing link', (
    tester,
  ) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const AruaCityFinderApp(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    container.read(appRouterProvider).go('/listing/public-listing');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(ListingDetailScreen), findsOneWidget);
    expect(find.text('Test listing'), findsWidgets);
  });

  testWidgets('protected provider route redirects to login', (tester) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const AruaCityFinderApp(),
      ),
    );
    await tester.pumpAndSettle();

    container.read(appRouterProvider).go('/provider');
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('registration only presents role requests, not role assignment', (
    tester,
  ) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const AruaCityFinderApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Register'));
    await tester.pumpAndSettle();

    expect(find.byType(RegisterScreen), findsOneWidget);
    expect(find.text('I want to list properties or services'), findsOneWidget);
    expect(find.text('Request to join as'), findsNothing);

    await tester.tap(find.text('I want to list properties or services'));
    await tester.pumpAndSettle();
    expect(find.text('Request to join as'), findsOneWidget);
    expect(find.textContaining('remain a tenant account'), findsOneWidget);
  });

  testWidgets('List with us preselects a role request during registration', (
    tester,
  ) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const AruaCityFinderApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -1200));
    await tester.pumpAndSettle();
    await tester.tap(find.text('List with us'));
    await tester.pumpAndSettle();

    expect(find.byType(RegisterScreen), findsOneWidget);
    expect(find.text('Request to join as'), findsOneWidget);
    expect(find.textContaining('remain a tenant account'), findsOneWidget);
  });

  testWidgets('a signed-in tenant is denied the admin route', (tester) async {
    container.dispose();
    container = _signedInContainer(
      const AppUser(
        uid: 'test-uid',
        name: 'Tenant',
        email: 'tenant@example.com',
        phone: '',
        role: UserRole.tenant,
      ),
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const AruaCityFinderApp(),
      ),
    );
    await tester.pumpAndSettle();

    container.read(appRouterProvider).go('/admin');
    await tester.pumpAndSettle();

    expect(find.byType(AccessDeniedScreen), findsOneWidget);
  });

  testWidgets('login waits for the profile before honoring an admin redirect', (
    tester,
  ) async {
    final authEvents = StreamController<supabase.User?>.broadcast(sync: true);
    addTearDown(() {
      container.dispose();
      authEvents.close();
    });
    container.dispose();
    container = _dynamicAuthContainer(
      authEvents.stream,
      (user) async => user.id == 'super-admin-id'
          ? const AppUser(
              uid: 'super-admin-id',
              name: 'Super admin',
              email: 'super@example.com',
              phone: '',
              role: UserRole.superAdmin,
              hasSuperAdminClaim: true,
            )
          : const AppUser(
              uid: 'tenant-id',
              name: 'Tenant',
              email: 'tenant@example.com',
              phone: '',
              role: UserRole.tenant,
            ),
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const AruaCityFinderApp(),
      ),
    );
    authEvents.add(null);
    await _pumpRouter(tester);
    container.read(appRouterProvider).go('/admin');
    await _pumpRouter(tester);
    expect(find.byType(LoginScreen), findsOneWidget);

    authEvents.add(_authUser('super-admin-id', superAdmin: true));
    await _pumpRouter(tester);
    expect(find.byType(AdminDashboardScreen), findsOneWidget);
  });

  testWidgets('logout and login as another account discard stale admin route', (
    tester,
  ) async {
    final authEvents = StreamController<supabase.User?>.broadcast(sync: true);
    addTearDown(() {
      container.dispose();
      authEvents.close();
    });
    container.dispose();
    container = _dynamicAuthContainer(
      authEvents.stream,
      (user) async => user.id == 'super-admin-id'
          ? const AppUser(
              uid: 'super-admin-id',
              name: 'Super admin',
              email: 'super@example.com',
              phone: '',
              role: UserRole.superAdmin,
              hasSuperAdminClaim: true,
            )
          : const AppUser(
              uid: 'tenant-id',
              name: 'Tenant',
              email: 'tenant@example.com',
              phone: '',
              role: UserRole.tenant,
            ),
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const AruaCityFinderApp(),
      ),
    );
    authEvents.add(_authUser('super-admin-id', superAdmin: true));
    await _pumpRouter(tester);
    container.read(appRouterProvider).go('/admin');
    await _pumpRouter(tester);
    authEvents.add(null);
    await _pumpRouter(tester);
    expect(find.byType(LoginScreen), findsOneWidget);

    authEvents.add(_authUser('tenant-id'));
    await _pumpRouter(tester);

    expect(find.byType(PublicListingsScreen), findsOneWidget);
    expect(find.byType(AccessDeniedScreen), findsNothing);
  });

  testWidgets('login stays in loading while the authenticated profile loads', (
    tester,
  ) async {
    final authEvents = StreamController<supabase.User?>.broadcast(sync: true);
    final profile = Completer<AppUser?>();
    addTearDown(() {
      container.dispose();
      authEvents.close();
    });
    container.dispose();
    container = _dynamicAuthContainer(
      authEvents.stream,
      (user) => profile.future,
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const AruaCityFinderApp(),
      ),
    );
    authEvents.add(null);
    await _pumpRouter(tester);
    container.read(appRouterProvider).go('/admin');
    await _pumpRouter(tester);

    authEvents.add(_authUser('tenant-id'));
    await _pumpRouter(tester);
    expect(find.byType(LoginScreen), findsNothing);
    expect(find.byType(LoadingView), findsOneWidget);

    profile.complete(
      const AppUser(
        uid: 'tenant-id',
        name: 'Tenant',
        email: 'tenant@example.com',
        phone: '',
        role: UserRole.tenant,
      ),
    );
    await _pumpRouter(tester);
    expect(find.byType(PublicListingsScreen), findsOneWidget);
    expect(find.byType(AccessDeniedScreen), findsNothing);
  });

  testWidgets('profile fetch failure is not presented as access denied', (
    tester,
  ) async {
    final authEvents = StreamController<supabase.User?>.broadcast(sync: true);
    addTearDown(() {
      container.dispose();
      authEvents.close();
    });
    container.dispose();
    container = _dynamicAuthContainer(
      authEvents.stream,
      (user) async => throw StateError('profile temporarily unavailable'),
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const AruaCityFinderApp(),
      ),
    );
    authEvents.add(_authUser('tenant-id'));
    await _pumpRouter(tester);
    container.read(appRouterProvider).go('/admin');
    await _pumpRouter(tester);

    expect(find.byType(ProfileUnavailableScreen), findsOneWidget);
    expect(find.byType(AccessDeniedScreen), findsNothing);
  });

  testWidgets('a signed-in tenant is redirected away from /provider', (
    tester,
  ) async {
    container.dispose();
    container = _signedInContainer(
      const AppUser(
        uid: 'test-uid',
        name: 'Tenant',
        email: 'tenant@example.com',
        phone: '',
        role: UserRole.tenant,
      ),
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const AruaCityFinderApp(),
      ),
    );
    await tester.pumpAndSettle();

    container.read(appRouterProvider).go('/provider');
    await tester.pumpAndSettle();

    expect(find.byType(PublicListingsScreen), findsOneWidget);
    expect(find.byType(ProviderListingsScreen), findsNothing);
  });

  for (final role in [UserRole.landlord, UserRole.provider]) {
    testWidgets('${role.name} can open /provider', (tester) async {
      container.dispose();
      container = _signedInContainer(
        AppUser(
          uid: 'test-uid',
          name: role.name,
          email: '${role.name}@example.com',
          phone: '',
          role: role,
        ),
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const AruaCityFinderApp(),
        ),
      );
      await tester.pumpAndSettle();

      container.read(appRouterProvider).go('/provider');
      await tester.pumpAndSettle();

      expect(find.byType(ProviderListingsScreen), findsOneWidget);
    });
  }

  testWidgets('an admin with both role and claim lands on the dashboard', (
    tester,
  ) async {
    container.dispose();
    container = _signedInContainer(
      const AppUser(
        uid: 'test-uid',
        name: 'Admin',
        email: 'admin@example.com',
        phone: '',
        role: UserRole.admin,
        hasAdminClaim: true,
      ),
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const AruaCityFinderApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AdminDashboardScreen), findsOneWidget);
    expect(find.text(AdminCopy.totalUsers), findsOneWidget);
  });
}

ProviderContainer _signedInContainer(AppUser user) => ProviderContainer(
  overrides: [
    supabaseAuthStateProvider.overrideWith(
      (ref) => Stream.value(
        const supabase.User(
          id: 'test-uid',
          appMetadata: {},
          userMetadata: {},
          aud: 'authenticated',
          createdAt: '2026-01-01T00:00:00Z',
        ),
      ),
    ),
    currentAppUserProvider.overrideWith((ref) async => user),
    totalUnreadChatsProvider.overrideWithValue(0),
    appConfigProvider.overrideWith(
      (ref) async => const AppConfig(categories: [], areas: []),
    ),
    featuredListingsProvider.overrideWith((ref) async => []),
    listingsBrowseProvider.overrideWith(_EmptyBrowseController.new),
    listingDetailProvider.overrideWith((ref, id) async => _testListing(id)),
    listingsRepositoryProvider.overrideWithValue(_OwnerListingsRepository()),
    ownerListingStatsProvider.overrideWith(
      (ref) async => const OwnerListingStats(
        total: 0,
        approved: 0,
        pending: 0,
        rejected: 0,
      ),
    ),
    adminDashboardStatsProvider.overrideWith(
      (ref) async => const AdminDashboardStats(
        totalUsers: 1,
        pendingRoleRequests: 0,
        pendingListings: 0,
        approvedListings: 0,
        rejectedListings: 0,
      ),
    ),
    superAdminAnalyticsProvider.overrideWith(
      (ref) async => const SuperAdminAnalyticsData(
        platform: SuperAdminPlatformStats(
          totalUsers: 1,
          tenantUsers: 1,
          landlordUsers: 0,
          providerUsers: 0,
          adminUsers: 0,
          superAdminUsers: 1,
          totalListings: 0,
          pendingListings: 0,
          approvedListings: 0,
          rejectedListings: 0,
        ),
        activeCategories: 0,
        activeAreas: 0,
      ),
    ),
  ],
);

ProviderContainer _dynamicAuthContainer(
  Stream<supabase.User?> authStream,
  Future<AppUser?> Function(supabase.User user) loadProfile,
) => ProviderContainer(
  overrides: [
    authRepositoryProvider.overrideWithValue(
      _SwitchingAuthRepository(authStream, loadProfile),
    ),
    totalUnreadChatsProvider.overrideWithValue(0),
    appConfigProvider.overrideWith(
      (ref) async => const AppConfig(categories: [], areas: []),
    ),
    featuredListingsProvider.overrideWith((ref) async => []),
    listingsBrowseProvider.overrideWith(_EmptyBrowseController.new),
    listingDetailProvider.overrideWith((ref, id) async => _testListing(id)),
    listingsRepositoryProvider.overrideWithValue(_OwnerListingsRepository()),
    ownerListingStatsProvider.overrideWith(
      (ref) async => const OwnerListingStats(
        total: 0,
        approved: 0,
        pending: 0,
        rejected: 0,
      ),
    ),
    adminDashboardStatsProvider.overrideWith(
      (ref) async => const AdminDashboardStats(
        totalUsers: 1,
        pendingRoleRequests: 0,
        pendingListings: 0,
        approvedListings: 0,
        rejectedListings: 0,
      ),
    ),
    superAdminAnalyticsProvider.overrideWith(
      (ref) async => const SuperAdminAnalyticsData(
        platform: SuperAdminPlatformStats(
          totalUsers: 1,
          tenantUsers: 1,
          landlordUsers: 0,
          providerUsers: 0,
          adminUsers: 0,
          superAdminUsers: 1,
          totalListings: 0,
          pendingListings: 0,
          approvedListings: 0,
          rejectedListings: 0,
        ),
        activeCategories: 0,
        activeAreas: 0,
      ),
    ),
  ],
);

class _SwitchingAuthRepository extends _UnauthenticatedRepository {
  _SwitchingAuthRepository(this._authStateChanges, this._loadProfile);

  final Stream<supabase.User?> _authStateChanges;
  final Future<AppUser?> Function(supabase.User user) _loadProfile;

  @override
  Stream<supabase.User?> get authStateChanges => _authStateChanges;

  @override
  Future<AppUser> loadOrCreateUser(supabase.User authUser) async {
    final profile = await _loadProfile(authUser);
    if (profile == null) {
      throw StateError('The test profile was not found.');
    }
    return profile;
  }
}

Future<void> _pumpRouter(WidgetTester tester) async {
  for (var frame = 0; frame < 8; frame++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

supabase.User _authUser(
  String id, {
  bool admin = false,
  bool superAdmin = false,
}) => supabase.User(
  id: id,
  appMetadata: {'admin': admin, 'super_admin': superAdmin},
  userMetadata: const {},
  aud: 'authenticated',
  createdAt: '2026-01-01T00:00:00Z',
);

class _OwnerListingsRepository extends SupabaseListingsRepository {
  _OwnerListingsRepository()
    : super(
        client: supabase.SupabaseClient(
          'https://test-project.supabase.co',
          'sb_publishable_test',
          authOptions: const supabase.AuthClientOptions(
            autoRefreshToken: false,
          ),
        ),
      );

  @override
  Future<SupabaseListingPage> getOwnerListings({
    int limit = 20,
    ListingCursor? startAfter,
  }) async => const SupabaseListingPage(items: [], nextCursor: null);
}

class _EmptyBrowseController extends ListingsBrowseController {
  @override
  Future<ListingsBrowseState> build() async => const ListingsBrowseState(
    items: [],
    category: null,
    area: null,
    keyword: null,
    sort: ListingSort.newest,
    hasMore: false,
  );
}

Listing _testListing(String id) => Listing(
  id: id,
  ownerId: 'owner-id',
  ownerName: 'Listing owner',
  ownerPhone: '+256701234567',
  type: ListingType.property,
  category: 'Rentals',
  title: 'Test listing',
  description: 'A test listing.',
  priceUgx: 350000,
  priceUnit: ListingPriceUnit.month,
  area: 'Oli',
  amenities: const [],
  imageUrls: const [],
  thumbnailUrl: 'https://example.test/listing.jpg',
  searchKeywords: const [],
  status: ListingStatus.approved,
  ratingAvg: 0,
  ratingCount: 0,
  isFeatured: false,
);
