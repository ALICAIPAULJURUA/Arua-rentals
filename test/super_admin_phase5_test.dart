import 'dart:async';

import 'package:arua_rentals/core/errors/app_exception.dart';
import 'package:arua_rentals/features/admin/data/admin_records.dart';
import 'package:arua_rentals/features/admin/data/admin_repository.dart';
import 'package:arua_rentals/features/admin/presentation/admin_dashboard_screen.dart';
import 'package:arua_rentals/features/admin/presentation/admin_providers.dart';
import 'package:arua_rentals/features/admin/presentation/admin_settings_copy.dart';
import 'package:arua_rentals/features/admin/presentation/admin_settings_screen.dart';
import 'package:arua_rentals/features/auth/data/app_user.dart';
import 'package:arua_rentals/features/auth/presentation/auth_providers.dart';
import 'package:arua_rentals/features/listings/data/app_config.dart';
import 'package:arua_rentals/features/listings/presentation/app_config_providers.dart';
import 'package:arua_rentals/core/widgets/admin_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _superAdmin = AppUser(
  uid: 'super-admin',
  name: 'Super Admin',
  email: 'super-admin@example.test',
  phone: '',
  role: UserRole.superAdmin,
  hasAdminClaim: true,
  hasSuperAdminClaim: true,
);

const _ordinaryAdmin = AppUser(
  uid: 'ordinary-admin',
  name: 'Ordinary Admin',
  email: 'admin@example.test',
  phone: '',
  role: UserRole.admin,
  hasAdminClaim: true,
);

const _tenant = AppUser(
  uid: 'tenant',
  name: 'Tenant',
  email: 'tenant@example.test',
  phone: '',
  role: UserRole.tenant,
);

const _options = AppConfig(
  categories: [ConfigOption(id: 'rentals', label: 'Rentals', active: true)],
  areas: [ConfigOption(id: 'oli', label: 'Oli', active: true)],
);

void main() {
  for (final width in [280.0, 1280.0]) {
    testWidgets('super admin analytics uses live provider data at $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var selectedSection = -1;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentAppUserProvider.overrideWith((ref) async => _superAdmin),
            adminRepositoryProvider.overrideWithValue(
              _FakeAdminRepository(
                platform: SuperAdminPlatformStats(
                  totalUsers: 250,
                  tenantUsers: 190,
                  landlordUsers: 30,
                  providerUsers: 20,
                  adminUsers: 8,
                  superAdminUsers: 2,
                  totalListings: 100,
                  pendingListings: 12,
                  approvedListings: 78,
                  rejectedListings: 10,
                ),
              ),
            ),
            appConfigProvider.overrideWith((ref) async => _options),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: MediaQuery(
                data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
                child: SuperAdminAnalyticsScreen(
                  onNavigate: (section) => selectedSection = section,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('250'), findsOneWidget);
      expect(find.text('190'), findsOneWidget);
      expect(find.text('30'), findsOneWidget);
      expect(find.text('20'), findsOneWidget);
      expect(find.text('8'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('100'), findsOneWidget);
      expect(find.text('12'), findsOneWidget);
      expect(find.text('78'), findsOneWidget);
      expect(find.text('10'), findsOneWidget);
      expect(find.text('1'), findsNWidgets(2));
      expect(tester.takeException(), isNull);

      final managementAction = find.text('Manage categories and areas');
      await _scrollToBottom(tester);
      await tester.tap(managementAction);
      expect(selectedSection, 4);
    });
  }

  testWidgets('super admin analytics displays loading state', (tester) async {
    final completer = Completer<SuperAdminAnalyticsData>();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentAppUserProvider.overrideWith((ref) async => _superAdmin),
          superAdminAnalyticsProvider.overrideWith((ref) => completer.future),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: SuperAdminAnalyticsScreen(onNavigate: _ignoreSection),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Platform analytics'), findsOneWidget);
    expect(find.byType(AdminLoadingList), findsOneWidget);
    completer.complete(
      const SuperAdminAnalyticsData(
        platform: SuperAdminPlatformStats(
          totalUsers: 0,
          tenantUsers: 0,
          landlordUsers: 0,
          providerUsers: 0,
          adminUsers: 0,
          superAdminUsers: 0,
          totalListings: 0,
          pendingListings: 0,
          approvedListings: 0,
          rejectedListings: 0,
        ),
        activeCategories: 0,
        activeAreas: 0,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('0'), findsNWidgets(12));
    expect(find.text('No platform activity yet'), findsOneWidget);
  });

  testWidgets('super admin analytics displays provider errors with retry', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        retry: (retryCount, error) => null,
        overrides: [
          currentAppUserProvider.overrideWith((ref) async => _superAdmin),
          superAdminAnalyticsProvider.overrideWith(
            (ref) => Future<SuperAdminAnalyticsData>.error(
              const AppException('Analytics unavailable.'),
            ),
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: SuperAdminAnalyticsScreen(onNavigate: _ignoreSection),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AdminErrorState), findsOneWidget);
    expect(find.text('Analytics unavailable.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  for (final user in [_tenant, _ordinaryAdmin]) {
    testWidgets('${user.role.name} cannot use category or area management', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [currentAppUserProvider.overrideWith((ref) async => user)],
          child: const MaterialApp(home: Scaffold(body: AdminSettingsScreen())),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('You do not have permission to access this page.'),
        findsOneWidget,
      );
      expect(find.text('Add category'), findsNothing);
    });
  }

  testWidgets(
    'ordinary admin retains admin navigation without platform tools',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentAppUserProvider.overrideWith((ref) async => _ordinaryAdmin),
            adminDashboardStatsProvider.overrideWith(
              (ref) async => const AdminDashboardStats(
                totalUsers: 10,
                pendingRoleRequests: 1,
                pendingListings: 2,
                approvedListings: 6,
                rejectedListings: 1,
              ),
            ),
          ],
          child: const MaterialApp(home: AdminDashboardScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Overview'), findsOneWidget);
      expect(find.text('Role requests'), findsOneWidget);
      expect(find.text('Users'), findsOneWidget);
      expect(find.text('Listings'), findsOneWidget);
      expect(find.text('Platform management'), findsNothing);
      expect(find.text('Platform analytics'), findsNothing);
    },
  );

  for (final user in [
    _tenant,
    _ordinaryAdmin,
    AppUser(
      uid: 'landlord',
      name: 'Landlord',
      email: 'landlord@example.test',
      phone: '',
      role: UserRole.landlord,
    ),
    AppUser(
      uid: 'unclaimed-super-admin',
      name: 'Unclaimed Super Admin',
      email: 'unclaimed@example.test',
      phone: '',
      role: UserRole.superAdmin,
      hasAdminClaim: true,
    ),
  ]) {
    testWidgets(
      '${user.role.name} without a trusted claim cannot view platform analytics',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              currentAppUserProvider.overrideWith((ref) async => user),
            ],
            child: MaterialApp(
              home: Scaffold(
                body: SuperAdminAnalyticsScreen(onNavigate: _ignoreSection),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Platform analytics'), findsNothing);
        expect(
          find.text('You do not have permission to access this page.'),
          findsOneWidget,
        );
      },
    );
  }

  testWidgets('super admin can add categories and areas and save ordering', (
    tester,
  ) async {
    final repository = _FakeConfigRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentAppUserProvider.overrideWith((ref) async => _superAdmin),
          appConfigProvider.overrideWith((ref) async => _options),
          appConfigRepositoryProvider.overrideWithValue(repository),
        ],
        child: const MaterialApp(home: Scaffold(body: AdminSettingsScreen())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Rentals'), findsOneWidget);
    expect(find.text('Oli'), findsOneWidget);

    final categoryField = find.widgetWithText(TextField, 'Add category');
    await _dragList(tester, -250);
    await tester.enterText(categoryField, 'Commercial spaces');
    final addCategoryButton = find.widgetWithText(
      OutlinedButton,
      'Add category',
    );
    await tester.tap(addCategoryButton);
    await tester.pumpAndSettle();

    await _dragList(tester, -500);
    final areaField = find.widgetWithText(TextField, 'Add area');
    await tester.enterText(areaField, 'Arua Hill');
    final addAreaButton = find.widgetWithText(OutlinedButton, 'Add area');
    await tester.tap(addAreaButton);
    await tester.pumpAndSettle();
    final saveButtons = find.widgetWithText(FilledButton, 'Save');
    await _scrollToBottom(tester);
    await tester.tap(saveButtons.first);
    await tester.pumpAndSettle();
    await _scrollToBottom(tester);
    await tester.tap(saveButtons.last);
    await tester.pumpAndSettle();

    expect(repository.savedCategories.single.last.label, 'Commercial spaces');
    expect(repository.savedAreas.single.last.label, 'Arua Hill');
  });

  testWidgets('category editing validates and applies a unique label', (
    tester,
  ) async {
    final repository = _FakeConfigRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentAppUserProvider.overrideWith((ref) async => _superAdmin),
          appConfigProvider.overrideWith((ref) async => _options),
          appConfigRepositoryProvider.overrideWithValue(repository),
        ],
        child: const MaterialApp(home: Scaffold(body: AdminSettingsScreen())),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Rename').first);
    await tester.pumpAndSettle();
    expect(find.text('Rename category'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), '');
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(FilledButton, 'Save'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Enter a label.'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), 'Homes');
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(FilledButton, 'Save'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Homes'), findsOneWidget);

    final saveButton = find.widgetWithText(FilledButton, 'Save').first;
    await _scrollToBottom(tester);
    await tester.tap(saveButton);
    await tester.pumpAndSettle();
    expect(repository.savedCategories.single.first.label, 'Homes');
  });

  testWidgets('deactivation requires confirmation and saves inactive state', (
    tester,
  ) async {
    final repository = _FakeConfigRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentAppUserProvider.overrideWith((ref) async => _superAdmin),
          appConfigProvider.overrideWith((ref) async => _options),
          appConfigRepositoryProvider.overrideWithValue(repository),
        ],
        child: const MaterialApp(home: Scaffold(body: AdminSettingsScreen())),
      ),
    );
    await tester.pumpAndSettle();

    final statusSwitch = find.byType(Switch).first;
    await tester.scrollUntilVisible(
      statusSwitch,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(statusSwitch);
    await tester.pumpAndSettle();
    expect(find.text('Change active status?'), findsOneWidget);
    await tester.tap(find.text('Deactivate'));
    await tester.pumpAndSettle();
    expect(find.text('Inactive'), findsOneWidget);
    final saveButton = find.widgetWithText(FilledButton, 'Save').first;
    await tester.scrollUntilVisible(
      saveButton,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(saveButton);
    await tester.pumpAndSettle();
    expect(repository.savedCategories.single.first.active, isFalse);
  });

  testWidgets('category and area error state is shown', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        retry: (retryCount, error) => null,
        overrides: [
          currentAppUserProvider.overrideWith((ref) async => _superAdmin),
          appConfigProvider.overrideWith(
            (ref) => Future<AppConfig>.error(
              const AppException('Configuration unavailable.'),
            ),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: AdminSettingsScreen())),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(AdminErrorState), findsOneWidget);
    expect(find.text('Configuration unavailable.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('empty category and area lists have clear empty states', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentAppUserProvider.overrideWith((ref) async => _superAdmin),
          appConfigProvider.overrideWith(
            (ref) async => const AppConfig(categories: [], areas: []),
          ),
          appConfigRepositoryProvider.overrideWithValue(
            _FakeConfigRepository(),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: AdminSettingsScreen())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(AdminSettingsCopy.noOptions), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('area rename and activation are confirmed and saved', (
    tester,
  ) async {
    final repository = _FakeConfigRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentAppUserProvider.overrideWith((ref) async => _superAdmin),
          appConfigProvider.overrideWith((ref) async => _options),
          appConfigRepositoryProvider.overrideWithValue(repository),
        ],
        child: const MaterialApp(home: Scaffold(body: AdminSettingsScreen())),
      ),
    );
    await tester.pumpAndSettle();

    final renameArea = find.byTooltip('Rename').last;
    await tester.ensureVisible(renameArea);
    await tester.pumpAndSettle();
    await tester.tap(renameArea);
    await tester.pumpAndSettle();
    expect(find.text('Rename area'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'River Oli');
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(FilledButton, 'Save'),
      ),
    );
    await tester.pumpAndSettle();

    final areaSwitch = find.byType(Switch).last;
    await tester.ensureVisible(areaSwitch);
    await tester.pumpAndSettle();
    await tester.tap(areaSwitch);
    await tester.pumpAndSettle();
    expect(find.text('Change active status?'), findsOneWidget);
    await tester.tap(find.text('Deactivate'));
    await tester.pumpAndSettle();

    final saveButtons = find.widgetWithText(FilledButton, 'Save');
    await tester.ensureVisible(saveButtons.last);
    await tester.pumpAndSettle();
    await tester.tap(saveButtons.last);
    await tester.pumpAndSettle();

    expect(repository.savedAreas.single.single.label, 'River Oli');
    expect(repository.savedAreas.single.single.active, isFalse);
  });

  testWidgets('category and area labels remain usable on narrow screens', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const longCategory =
        'Residential and commercial property listings across Arua';
    const longArea =
        'Arua central neighbourhood and surrounding residential areas';

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentAppUserProvider.overrideWith((ref) async => _superAdmin),
          appConfigProvider.overrideWith(
            (ref) async => const AppConfig(
              categories: [
                ConfigOption(
                  id: 'residential-commercial',
                  label: longCategory,
                  active: true,
                ),
              ],
              areas: [
                ConfigOption(id: 'arua-central', label: longArea, active: true),
              ],
            ),
          ),
          appConfigRepositoryProvider.overrideWithValue(
            _FakeConfigRepository(),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: AdminSettingsScreen())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(longCategory), findsOneWidget);
    expect(find.text(longArea), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _scrollToBottom(WidgetTester tester) async {
  await _dragList(tester, -5000);
}

Future<void> _dragList(WidgetTester tester, double distance) async {
  await tester.drag(find.byType(ListView).first, Offset(0, distance));
  await tester.pumpAndSettle();
}

class _FakeConfigRepository extends AppConfigRepository {
  _FakeConfigRepository()
    : super(
        client: SupabaseClient(
          'https://test-project.supabase.co',
          'sb_publishable_test',
          authOptions: const AuthClientOptions(autoRefreshToken: false),
        ),
      );

  final savedCategories = <List<ConfigOption>>[];
  final savedAreas = <List<ConfigOption>>[];

  @override
  Future<void> saveCategories(List<ConfigOption> options) async {
    savedCategories.add(options);
  }

  @override
  Future<void> saveAreas(List<ConfigOption> options) async {
    savedAreas.add(options);
  }

  @override
  Future<void> seedDefaults() async {}
}

class _FakeAdminRepository extends AdminRepository {
  _FakeAdminRepository({required this.platform})
    : super(
        client: SupabaseClient(
          'https://test-project.supabase.co',
          'sb_publishable_test',
          authOptions: const AuthClientOptions(autoRefreshToken: false),
        ),
      );

  final SuperAdminPlatformStats platform;

  @override
  Future<SuperAdminPlatformStats> getPlatformAnalytics() async => platform;
}

void _ignoreSection(int _) {}
