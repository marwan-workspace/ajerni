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
                BoxShadow(color: AppColors.rust.withValues(alpha: 0.38), blurRadius: 20, offset: const Offset(0, 10)),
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
      blurSigma: 14,
      padding: EdgeInsets.zero,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(AppDimens.buttonRadiusPill),
          child: SizedBox(
            height: AppDimens.buttonHeight,
            child: Center(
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
  final Color? color;

  const TextLinkButton({super.key, required this.label, required this.onPressed, this.color});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final resolved = color ??
        (colors.brightness == Brightness.dark
            ? colors.primary
            : AppColors.rustText);
    return TextButton(
      onPressed: onPressed,
      child: Text(
        label,
        style: TextStyle(
          color: resolved,
          fontWeight: FontWeight.w600,
          decoration: TextDecoration.underline,
          fontFamily: context.type.body.fontFamily,
        ),
      ),
    );
  }
}

class RoundIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  final Color background;
  final Color foreground;

  const RoundIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.background = AppColors.greenSoft,
    this.foreground = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: AppDimens.iconButtonSize,
      height: AppDimens.iconButtonSize,
      child: Material(
        color: background,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: Icon(icon, color: foreground, size: 20),
        ),
      ),
    );
  }
}
