import 'package:flutter/material.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/widgets/common_widgets.dart' show ltr;
import '../../data/repositories/public_listings_repository.dart';

class ListingPrices extends StatelessWidget {
  const ListingPrices({super.key, required this.listing});
  final PublicListing listing;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (listing.monthlyRentJod case final String amount)
        Text(context.t('publicRentPrice', {'amount': ltr(amount)})),
      if (listing.salePriceJod case final String amount)
        Text(context.t('publicSalePrice', {'amount': ltr(amount)})),
    ],
  );
}
