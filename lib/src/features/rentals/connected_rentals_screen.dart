import 'package:flutter/material.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';
import '../contract/connected_contracts_screen.dart';
import '../offer/connected_rental_offers_screen.dart';

class ConnectedRentalsScreen extends StatefulWidget {
  const ConnectedRentalsScreen({super.key});

  @override
  State<ConnectedRentalsScreen> createState() => _ConnectedRentalsScreenState();
}

class _ConnectedRentalsScreenState extends State<ConnectedRentalsScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final compact =
        MediaQuery.textScalerOf(context).scale(14) > 18 ||
        MediaQuery.sizeOf(context).height < 540;
    final ink = dark
        ? Theme.of(context).colorScheme.onSurface
        : AppColors.textMain;
    return Scaffold(
      backgroundColor: dark ? context.surfaces.page : AppColors.sand,
      body: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: AppDimens.screenPadding,
                vertical: 12,
              ),
              color: dark ? context.surfaces.card : AppColors.card,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!compact) ...[
                    Text(
                      context.t('myRentalsTitle'),
                      style: context.type.body.copyWith(
                        color: dark ? ink : AppColors.rustText,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      context.t('yourRentalJourney'),
                      style: context.type.hero.copyWith(color: ink),
                    ),
                    const SizedBox(height: 18),
                  ],
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SegmentedToggle(
                      labels: [
                        context.t('active'),
                        context.t('offersTab'),
                        context.t('past'),
                      ],
                      selectedIndex: _tab,
                      onChanged: (i) => setState(() => _tab = i),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _tab == 1
                  ? const ConnectedRentalOffersScreen(embedded: true)
                  : ConnectedContractsScreen(pastRentals: _tab == 2),
            ),
          ],
        ),
      ),
    );
  }
}
