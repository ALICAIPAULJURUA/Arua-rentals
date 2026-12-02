import 'dart:async';

import 'package:arua_rentals/core/errors/app_exception.dart';
import 'package:arua_rentals/core/router/role_access.dart';
import 'package:arua_rentals/core/widgets/admin_widgets.dart';
import 'package:arua_rentals/features/admin/data/admin_records.dart';
import 'package:arua_rentals/features/admin/data/admin_repository.dart';
import 'package:arua_rentals/features/admin/presentation/admin_dashboard_screen.dart';
import 'package:arua_rentals/features/admin/presentation/admin_copy.dart';
import 'package:arua_rentals/features/admin/presentation/admin_providers.dart';
import 'package:arua_rentals/features/admin/presentation/admin_queue_screens.dart';
import 'package:arua_rentals/features/admin/presentation/admin_users_screen.dart';
import 'package:arua_rentals/features/auth/data/app_user.dart';
import 'package:arua_rentals/features/auth/presentation/auth_providers.dart';
import 'package:arua_rentals/features/listings/data/listing.dart';
import 'package:arua_rentals/features/listings/data/supabase_listings_repository.dart';
import 'package:arua_rentals/features/listings/presentation/admin_listings_screen.dart';
import 'package:arua_rentals/features/listings/presentation/listings_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  for (final width in [280.0, 1280.0]) {
    testWidgets('admin overview renders real metrics at $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            adminDashboardStatsProvider.overrideWith(
              (ref) async => const AdminDashboardStats(
                totalUsers: 125,
                pendingRoleRequests: 7,
                pendingListings: 4,
                approvedListings: 93,
                rejectedListings: 3,
              ),
            ),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: MediaQuery(
                data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
                child: AdminOverviewScreen(onNavigate: (_) {}),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('125'), findsOneWidget);
      expect(find.text('7'), findsOneWidget);
      expect(find.text('4'), findsOneWidget);
      expect(find.text('93'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('admin overview displays loading state', (tester) async {
    final statsCompleter = Completer<AdminDashboardStats>();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          adminDashboardStatsProvider.overrideWith(
            (ref) => statsCompleter.future,
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(body: AdminOverviewScreen(onNavigate: _ignoreSection)),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(AdminLoadingList), findsOneWidget);

    statsCompleter.complete(
      const AdminDashboardStats(
        totalUsers: 0,
        pendingRoleRequests: 0,
        pendingListings: 0,
        approvedListings: 0,
        rejectedListings: 0,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('0'), findsNWidgets(5));
  });

  testWidgets('admin moderation card handles missing media and long title', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repository = _Phase4ListingsRepository([
      _listing(
        title: 'A very long property title for responsive moderation review',
      ),
    ]);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [listingsRepositoryProvider.overrideWithValue(repository)],
        child: const MaterialApp(home: Scaffold(body: AdminListingsScreen())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('A very long property title'), findsOneWidget);
    expect(find.text('Property'), findsOneWidget);
    expect(find.text('Review'), findsOneWidget);
    expect(find.text('Approve'), findsOneWidget);
    expect(find.text('Reject'), findsOneWidget);
    expect(find.byIcon(Icons.image_not_supported_outlined), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();
    expect(find.text('Approve this listing?'), findsOneWidget);
    await tester.tap(find.text('Approve').last);
    await tester.pumpAndSettle();
    expect(repository.approvedIds, ['listing-id']);
  });

  testWidgets('moderation queue shows retry after a load error', (
    tester,
  ) async {
    final repository = _Phase4ListingsRepository([])
      ..loadError = const AppException('Moderation queue unavailable.');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [listingsRepositoryProvider.overrideWithValue(repository)],
        child: const MaterialApp(home: Scaffold(body: AdminListingsScreen())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Moderation queue unavailable.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('moderation queue filters by status and loads another page', (
    tester,
  ) async {
    final first = _listing(title: 'Pending listing');
    final second = _listing(
      title: 'Approved listing',
      id: 'listing-id-2',
      status: ListingStatus.approved,
    );
    final repository = _Phase4ListingsRepository([first, second])
      ..secondPageItems = [second];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [listingsRepositoryProvider.overrideWithValue(repository)],
        child: const MaterialApp(home: Scaffold(body: AdminListingsScreen())),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ChoiceChip, 'Approved'));
    await tester.pumpAndSettle();
    expect(repository.lastRequestedStatus, ListingStatus.approved);
    expect(find.text('Approved listing'), findsOneWidget);
    expect(find.text('Pending listing'), findsNothing);

    await tester.drag(find.byType(ListView).last, const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Load more'));
    await tester.pumpAndSettle();
    expect(repository.pageRequests, 3);
    expect(find.text('Approved listing'), findsNWidgets(2));
  });

  testWidgets('role request card supports rejection reason', (tester) async {
    final repository = _Phase4AdminRepository(roleRequests: [_roleRequest()]);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [adminRepositoryProvider.overrideWithValue(repository)],
        child: const MaterialApp(home: Scaffold(body: RoleRequestsScreen())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Grace Akello'), findsOneWidget);
    expect(find.text('Pending review'), findsOneWidget);
    await tester.tap(find.text('Reject'));
    await tester.pumpAndSettle();
    expect(find.text('Reject request'), findsOneWidget);
    await tester.enterText(
      find.byType(TextField),
      'Missing ownership documents',
    );
    await tester.tap(find.text('Reject').last);
    await tester.pumpAndSettle();
    expect(repository.rejectedReasons, ['Missing ownership documents']);
  });

  testWidgets('role request approval confirms before applying', (tester) async {
    final repository = _Phase4AdminRepository(roleRequests: [_roleRequest()]);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [adminRepositoryProvider.overrideWithValue(repository)],
        child: const MaterialApp(home: Scaffold(body: RoleRequestsScreen())),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Approve').first);
    await tester.pumpAndSettle();
    expect(find.text('Approve this request?'), findsOneWidget);
    await tester.tap(find.text('Approve').last);
    await tester.pumpAndSettle();
    expect(repository.approvedRequests, ['request-id']);
  });

  testWidgets('role request queue displays an empty state', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          adminRepositoryProvider.overrideWithValue(_Phase4AdminRepository()),
        ],
        child: const MaterialApp(home: Scaffold(body: RoleRequestsScreen())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('There are no pending role requests.'), findsOneWidget);
  });

  testWidgets('ordinary admin cannot expose super-admin actions', (
    tester,
  ) async {
    final repository = _Phase4AdminRepository(users: [_user()]);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          adminRepositoryProvider.overrideWithValue(repository),
          currentAppUserProvider.overrideWith(
            (ref) async => const AppUser(
              uid: 'ordinary-admin',
              name: 'Ordinary Admin',
              email: 'admin@example.com',
              phone: '',
              role: UserRole.admin,
              hasAdminClaim: true,
            ),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: AdminUsersScreen())),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    expect(find.text('Grant administrator access'), findsNothing);
    expect(find.text('Revoke administrator access'), findsNothing);
    await tester.tap(find.text('Verified'));
    await tester.pumpAndSettle();
    expect(
      find.text('Change this user’s verification status?'),
      findsOneWidget,
    );
    await tester.tap(find.text(AdminCopy.confirm));
    await tester.pumpAndSettle();
    expect(repository.verifiedUsers, {'tenant-id': true});
  });

  testWidgets('super admin confirms revocation and sees the refresh notice', (
    tester,
  ) async {
    final repository = _Phase4AdminRepository(
      users: [_user(role: UserRole.admin)],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          adminRepositoryProvider.overrideWithValue(repository),
          currentAppUserProvider.overrideWith(
            (ref) async => const AppUser(
              uid: 'super-admin',
              name: 'Super Admin',
              email: 'super-admin@example.com',
              phone: '',
              role: UserRole.superAdmin,
              hasSuperAdminClaim: true,
            ),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: AdminUsersScreen())),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Revoke administrator access'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Their previous non-admin role'),
      findsOneWidget,
    );
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();

    expect(repository.adminAccessChanges, {'tenant-id': false});
    expect(find.textContaining('should refresh their session'), findsOneWidget);
  });

  testWidgets('super admin can access admin grant controls', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          adminRepositoryProvider.overrideWithValue(
            _Phase4AdminRepository(users: [_user()]),
          ),
          currentAppUserProvider.overrideWith(
            (ref) async => const AppUser(
              uid: 'super-admin',
              name: 'Super Admin',
              email: 'super-admin@example.com',
              phone: '',
              role: UserRole.superAdmin,
              hasAdminClaim: true,
              hasSuperAdminClaim: true,
            ),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: AdminUsersScreen())),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    expect(find.text('Grant administrator access'), findsOneWidget);
  });

  testWidgets('super admin grant reports success and session refresh needs', (
    tester,
  ) async {
    final repository = _Phase4AdminRepository(users: [_user()]);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          adminRepositoryProvider.overrideWithValue(repository),
          currentAppUserProvider.overrideWith(
            (ref) async => const AppUser(
              uid: 'super-admin',
              name: 'Super Admin',
              email: 'super-admin@example.com',
              phone: '',
              role: UserRole.superAdmin,
              hasSuperAdminClaim: true,
            ),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: AdminUsersScreen())),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Grant administrator access'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();

    expect(repository.adminAccessChanges, {'tenant-id': true});
    expect(find.textContaining('must refresh their session'), findsOneWidget);
  });

  test('ordinary admin role access remains separate from super admin', () {
    expect(
      canManageOwnListings(UserRole.admin, hasSuperAdminClaim: true),
      isFalse,
    );
    expect(
      canAccessAdmin(
        UserRole.admin,
        hasAdminClaim: true,
        hasSuperAdminClaim: false,
      ),
      isTrue,
    );
  });
}

class _Phase4ListingsRepository extends SupabaseListingsRepository {
  _Phase4ListingsRepository(this.items)
    : super(
        client: SupabaseClient(
          'https://test-project.supabase.co',
          'sb_publishable_test',
          authOptions: const AuthClientOptions(autoRefreshToken: false),
        ),
      );

  final List<Listing> items;
  final approvedIds = <String>[];
  List<Listing> secondPageItems = const [];
  AppException? loadError;
  ListingStatus? lastRequestedStatus;
  int pageRequests = 0;

  @override
  Future<SupabaseListingPage> getAdminListings({
    ListingStatus? status,
    int limit = 20,
    ListingCursor? startAfter,
    String? keyword,
  }) async {
    final error = loadError;
    if (error != null) throw error;
    pageRequests++;
    lastRequestedStatus = status;
    final pageItems = startAfter == null ? items : secondPageItems;
    return SupabaseListingPage(
      items: pageItems
          .where((listing) => status == null || listing.status == status)
          .toList(),
      nextCursor: startAfter == null
          ? ListingCursor(
              id: 'next-page',
              createdAt: DateTime.utc(2026),
              priceUgx: 100,
            )
          : null,
    );
  }

  @override
  Future<void> setStatus(
    String id,
    ListingStatus status, {
    String? rejectionReason,
  }) async {
    if (status == ListingStatus.approved) approvedIds.add(id);
  }
}

class _Phase4AdminRepository extends AdminRepository {
  _Phase4AdminRepository({this.roleRequests = const [], this.users = const []})
    : super(
        client: SupabaseClient(
          'https://test-project.supabase.co',
          'sb_publishable_test',
          authOptions: const AuthClientOptions(autoRefreshToken: false),
        ),
      );

  final List<AdminRoleRequest> roleRequests;
  final List<AdminUserRecord> users;
  final rejectedReasons = <String>[];
  final approvedRequests = <String>[];
  final verifiedUsers = <String, bool>{};
  final adminAccessChanges = <String, bool>{};

  @override
  Future<AdminPage<AdminRoleRequest>> getPendingRoleRequests({
    int limit = 20,
    AdminCursor? startAfter,
  }) async => AdminPage(items: roleRequests, lastDocument: null);

  @override
  Future<void> rejectRoleRequest(String requestId, String reason) async {
    rejectedReasons.add(reason);
  }

  @override
  Future<void> approveRoleRequest(String requestId, RoleRequest role) async {
    approvedRequests.add(requestId);
  }

  @override
  Future<AdminPage<AdminUserRecord>> listUsers({
    int limit = 20,
    AdminCursor? startAfter,
  }) async => AdminPage(items: users, lastDocument: null);

  @override
  Future<void> setUserVerified(String uid, bool isVerified) async {
    verifiedUsers[uid] = isVerified;
  }

  @override
  Future<void> setUserAdminAccess(String uid, {required bool enabled}) async {
    adminAccessChanges[uid] = enabled;
  }
}

Listing _listing({
  required String title,
  String id = 'listing-id',
  ListingStatus status = ListingStatus.pending,
}) => Listing(
  id: id,
  ownerId: 'owner-id',
  ownerName: 'Arua Property Owner',
  ownerPhone: '+256701234567',
  type: ListingType.property,
  category: 'Rentals',
  title: title,
  description: 'A listing requiring moderation.',
  priceUgx: 987654321,
  priceUnit: ListingPriceUnit.month,
  area: 'Oli',
  amenities: const [],
  imageUrls: const [],
  thumbnailUrl: '',
  searchKeywords: const [],
  status: status,
  ratingAvg: 0,
  ratingCount: 0,
  isFeatured: false,
);

AdminRoleRequest _roleRequest() => AdminRoleRequest(
  id: 'request-id',
  uid: 'request-user-id',
  name: 'Grace Akello',
  email: 'grace@example.com',
  phone: '+256701234567',
  requestedRole: RoleRequest.landlord,
  createdAt: DateTime.utc(2026),
);

AdminUserRecord _user({UserRole role = UserRole.tenant}) => AdminUserRecord(
  uid: 'tenant-id',
  name: 'Tenant User',
  email: 'tenant@example.com',
  phone: '+256701234567',
  role: role,
  isVerified: false,
  accountStatus: 'active',
);

void _ignoreSection(int _) {}
