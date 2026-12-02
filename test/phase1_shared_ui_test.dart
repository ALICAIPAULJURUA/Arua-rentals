import 'package:arua_rentals/core/theme/app_theme.dart';
import 'package:arua_rentals/core/widgets/app_components.dart';
import 'package:arua_rentals/features/auth/presentation/auth_providers.dart';
import 'package:arua_rentals/features/listings/data/listing.dart';
import 'package:arua_rentals/features/listings/presentation/listing_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shared buttons and badges wrap long labels without overflow', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AppPrimaryButton(
                  label: 'Submit a very long property or service application for review',
                  onPressed: null,
                ),
                const SizedBox(height: 8),
                const AppOutlineButton(
                  label: 'Request another date and reschedule the physical inspection',
                  onPressed: null,
                ),
                const SizedBox(height: 8),
                const AppVerifiedBadge(
                  label: 'Verified landlord and council-endorsed provider',
                ),
                const SizedBox(height: 8),
                const AppStatusBadge(
                  status: AppStatusKind.pending,
                  label: 'Pending moderation and document verification',
                ),
              ],
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('responsive listing card handles missing image and long text', (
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
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
            child: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 280,
                  child: ResponsiveListingCard(
                    listing: Listing(
                      id: 'listing-1',
                      ownerId: 'owner-1',
                      ownerName: 'Long Property Owner Name',
                      ownerPhone: '+256700000000',
                      type: ListingType.property,
                      category: '',
                      title: 'Large executive three-bedroom residential villa with a very long descriptive title',
                      description: 'Description',
                      priceUgx: 987654321,
                      priceUnit: ListingPriceUnit.month,
                      area: '',
                      amenities: const [],
                      imageUrls: const [],
                      thumbnailUrl: '',
                      searchKeywords: const [],
                      status: ListingStatus.approved,
                      ratingAvg: 4.9,
                      ratingCount: 124,
                      isFeatured: false,
                      ownerVerified: true,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.textContaining('Large executive'), findsOneWidget);
    expect(find.textContaining('987'), findsOneWidget);
    expect(find.byIcon(Icons.image_not_supported_outlined), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final width in [280.0, 360.0, 1280.0]) {
    testWidgets('components fit $width layout width', (tester) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
            child: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    const AppMetricCard(
                      label: 'Portfolio and monthly rental income',
                      value: 'UGX 987,654,321',
                      icon: Icons.payments_outlined,
                    ),
                    const SizedBox(height: 16),
                    const AppEmptyStateCard(
                      title: 'No matching listings',
                      message: 'Try changing the selected division or clearing the active filters.',
                      actionLabel: 'Clear all filters',
                    ),
                    const SizedBox(height: 16),
                    const AppLoadingShimmerCard(),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
    });
  }
}
