import 'package:flutter/material.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart' show ltr;
import '../../data/repositories/public_listings_repository.dart';

class ListingPrices extends StatelessWidget {
  const ListingPrices({
    super.key,
    required this.listing,
    this.emphasizeAmount = false,
  });
  final PublicListing listing;
  final bool emphasizeAmount;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (listing.monthlyRentJod case final String amount)
        if (emphasizeAmount)
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: context.t('listingRentAmount', {
                    'amount': ltr(amount.replaceFirst(RegExp(r'\.000$'), '')),
                  }),
                ),
                TextSpan(
                  text: ' ${context.t('perMonth')}',
                  style: context.type.small,
                ),
              ],
            ),
            semanticsLabel: context.t('publicRentPrice', {
              'amount': ltr(amount),
            }),
          )
        else
          Text(context.t('publicRentPrice', {'amount': ltr(amount)})),
      if (listing.salePriceJod case final String amount)
        Text(context.t('publicSalePrice', {'amount': ltr(amount)})),
    ],
  );
}
