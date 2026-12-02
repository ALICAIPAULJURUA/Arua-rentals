import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/ugx_formatter.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_components.dart';
import '../../../core/widgets/app_network_image.dart';
import '../data/listing.dart';
import '../../favorites/presentation/favorite_button.dart';
import 'listing_copy.dart';

class ResponsiveListingCard extends StatelessWidget {
  const ResponsiveListingCard({
    required this.listing,
    this.isSignedIn = false,
    this.enableHero = true,
    super.key,
  });

  final Listing listing;
  final bool isSignedIn;
  final bool enableHero;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      elevation: AppElevation.low,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: InkWell(
        onTap: () => context.go('/listing/${listing.id}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: AppLayout.listingImageAspectRatio,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (enableHero)
                    Hero(
                      tag: 'listing-image-${listing.id}',
                      child: AppNetworkImage(
                        imageUrl: listing.thumbnailUrl,
                        semanticLabel: listing.title,
                      ),
                    )
                  else
                    AppNetworkImage(
                      imageUrl: listing.thumbnailUrl,
                      semanticLabel: listing.title,
                    ),
                  Positioned(
                    top: AppSpacing.xs,
                    right: AppSpacing.xs,
                    child: FavoriteButton(
                      listing: listing,
                      isSignedIn: isSignedIn,
                    ),
                  ),
                  if (listing.ownerVerified)
                    Positioned(
                      left: AppSpacing.xs,
                      bottom: AppSpacing.xs,
                      child: const AppVerifiedBadge(),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    listing.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    '${formatUgx(listing.priceUgx)} / ${_priceUnit(listing.priceUnit)}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: AppTheme.primaryTextColor,
                      fontFamily: 'SpaceGrotesk',
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    '${listing.area}${listing.category.isEmpty ? '' : ' · ${listing.category}'}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: colors.onSurfaceVariant),
                  ),
                  if (listing.ratingCount > 0) ...[
                    const SizedBox(height: AppSpacing.xxs),
                    Row(
                      children: [
                        Icon(
                          Icons.star,
                          size: AppLayout.statusIconSize,
                          color: AppTheme.secondaryColor,
                        ),
                        const SizedBox(width: AppSpacing.xxs),
                        Expanded(
                          child: Text(
                            '${listing.ratingAvg.toStringAsFixed(1)} '
                            '(${listing.ratingCount})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _priceUnit(ListingPriceUnit unit) => switch (unit) {
    ListingPriceUnit.month => ListingCopy.perMonth,
    ListingPriceUnit.job => ListingCopy.perJob,
    ListingPriceUnit.hour => ListingCopy.perHour,
    ListingPriceUnit.fixed => ListingCopy.fixedPrice,
  };
}

class ListingCard extends ResponsiveListingCard {
  const ListingCard({
    required super.listing,
    super.isSignedIn,
    super.enableHero,
    super.key,
  });
}
