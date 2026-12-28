import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_dimens.dart';
import '../theme/app_theme.dart';
import 'glass_surface.dart';

class PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool expand;

  const PrimaryButton({super.key, required this.label, required this.onPressed, this.expand = true});

  @override
  Widget build(BuildContext context) {
    final button = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppDimens.buttonRadiusPill),
        boxShadow: onPressed == null
            ? null
            : [
                BoxShadow(color: AppColors.rust.withValues(alpha: 0.18), blurRadius: 12, offset: const Offset(0, 4)),
              ],
      ),
      child: ElevatedButton(
        onPressed: onPressed,
        child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1)),
      ),
    );
    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}

class SecondaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool expand;

  const SecondaryButton({super.key, required this.label, required this.onPressed, this.expand = true});

  @override
  Widget build(BuildContext context) {
    final disabled = onPressed == null;
    final button = GlassSurface(
      radius: AppDimens.buttonRadiusPill,
      tint: AppColors.secondaryButtonBg,
      tintOpacity: disabled ? 0.35 : 0.65,
      padding: EdgeInsets.zero,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(AppDimens.buttonRadiusPill),
          child: SizedBox(
            height: AppDimens.buttonHeight,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: context.type.buttonLabelDark.copyWith(
                    color: disabled ? AppColors.secondaryButtonText.withValues(alpha: 0.5) : AppColors.secondaryButtonText,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}

class TextLinkButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final Color color;

  const TextLinkButton({super.key, required this.label, required this.onPressed, this.color = AppColors.rustText});

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w600,
          decoration: TextDecoration.underline,
          fontFamily: context.type.body.fontFamily,
        ),
      ),
    );
  }
}
