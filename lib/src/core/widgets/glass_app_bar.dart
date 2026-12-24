import 'package:flutter/material.dart';

/// The app bar for secondary/utility screens (admin,
/// filters, create listing, verify-a-contract) so every screen in the app
/// shares the same chrome, not just the rental journey.
class GlassAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final List<Widget>? actions;

  /// Shown in place of the plain [title].
  final Widget? titleWidget;

  const GlassAppBar({super.key, required this.title, this.actions, this.titleWidget});

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(title: titleWidget ?? Text(title), actions: actions);
  }
}
