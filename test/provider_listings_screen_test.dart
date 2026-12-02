import 'package:arua_rentals/features/listings/data/listing.dart';
import 'package:arua_rentals/features/listings/presentation/provider_listings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final width in [280.0, 360.0, 1280.0]) {
    testWidgets('owner listing card fits $width width and scaled text', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var editCalled = false;
      var deleteCalled = false;

      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!,
          ),
          home: Scaffold(
            body: ListView(
              children: [
                Center(
                  child: SizedBox(
                    width: width,
                    child: ProviderListingCard(
                      listing: _listing(
                        title: 'A very long property title that must wrap without hiding its price or actions',
                      ),
                      onEdit: () => editCalled = true,
                      onDelete: () => deleteCalled = true,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('A very long property title'), findsOneWidget);
      expect(find.text('UGX 987,654,321'), findsOneWidget);
      expect(find.textContaining('Oli · Rentals'), findsOneWidget);
      expect(find.text('Pending'), findsOneWidget);
      expect(find.text('Edit'), findsOneWidget);
      expect(find.text('Delete'), findsOneWidget);
      expect(find.byIcon(Icons.image_not_supported_outlined), findsOneWidget);
      await tester.drag(find.byType(ListView), const Offset(0, -600));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit'));
      await tester.tap(find.text('Delete'));
      expect(editCalled, isTrue);
      expect(deleteCalled, isTrue);
      expect(tester.takeException(), isNull);
    });
  }
}

Listing _listing({String title = 'Apartment in Arua'}) => Listing(
  id: 'listing-id',
  ownerId: 'owner-id',
  ownerName: 'Owner',
  ownerPhone: '+256701234567',
  type: ListingType.property,
  category: 'Rentals',
  title: title,
  description: 'Listing description',
  priceUgx: 987654321,
  priceUnit: ListingPriceUnit.month,
  area: 'Oli',
  amenities: const [],
  imageUrls: const [],
  thumbnailUrl: '',
  searchKeywords: const [],
  status: ListingStatus.pending,
  ratingAvg: 0,
  ratingCount: 0,
  isFeatured: false,
);
