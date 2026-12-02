import 'package:arua_rentals/features/auth/presentation/auth_providers.dart';
import 'package:arua_rentals/features/listings/data/app_config.dart';
import 'package:arua_rentals/features/listings/data/listing.dart';
import 'package:arua_rentals/features/listings/presentation/app_config_providers.dart';
import 'package:arua_rentals/features/listings/presentation/listing_form_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _imageUrl = 'https://example.test/existing-image.jpg';

void main() {
  testWidgets('edit form retains existing listing fields and image URLs', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentAppUserProvider.overrideWith((ref) async => null),
          appConfigProvider.overrideWith((ref) async => _config),
        ],
        child: const MaterialApp(
          home: ListingFormScreen(listing: _existingListing),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    final values = tester
        .widgetList<TextFormField>(find.byType(TextFormField))
        .map((field) => field.controller?.text)
        .toList();
    expect(values, contains('Existing Oli apartment'));
    expect(values, contains('A furnished apartment near central Arua.'));
    expect(values, contains('450000'));
    expect(values, contains('+256701234567'));
    expect(values, contains(_imageUrl));
    expect(find.text('Edit listing'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('create form validates required data before saving', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentAppUserProvider.overrideWith((ref) async => null),
          appConfigProvider.overrideWith((ref) async => _config),
        ],
        child: const MaterialApp(home: ListingFormScreen()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    await tester.tap(find.text('Save listing'));
    await tester.pump();

    expect(find.text('This field is required.'), findsWidgets);
    expect(
      find.text('Enter a whole-number price greater than zero.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}

const _config = AppConfig(
  categories: [ConfigOption(id: 'rentals', label: 'Rentals', active: true)],
  areas: [ConfigOption(id: 'oli', label: 'Oli', active: true)],
);

const _existingListing = Listing(
  id: 'existing-id',
  ownerId: 'owner-id',
  ownerName: 'Owner',
  ownerPhone: '+256701234567',
  type: ListingType.property,
  category: 'Rentals',
  title: 'Existing Oli apartment',
  description: 'A furnished apartment near central Arua.',
  priceUgx: 450000,
  priceUnit: ListingPriceUnit.month,
  area: 'Oli',
  amenities: ['Water'],
  imageUrls: [_imageUrl],
  thumbnailUrl: _imageUrl,
  searchKeywords: [],
  status: ListingStatus.approved,
  ratingAvg: 0,
  ratingCount: 0,
  isFeatured: false,
);
