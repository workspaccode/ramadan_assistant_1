import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:ramadan_assistant/core/extensions/context_extensions.dart';

/// Today's Hijri date with the month name, e.g. «٢٧ جمادى الآخرة ١٤٤٨».
String hijriDateLabel(BuildContext context, [HijriCalendar? date]) {
  final day = date ?? HijriCalendar.now();
  // The hijri package keeps its language globally; restore it afterwards.
  final previous = HijriCalendar.language;
  try {
    HijriCalendar.setLocal(context.locale.languageCode == 'en' ? 'en' : 'ar');
    return context.digits(day.toFormat('dd MMMM yyyy'));
  } finally {
    HijriCalendar.setLocal(previous);
  }
}

/// Shared visual language from report/ui/new. The app name remains Tawabti.
class SakinaColors {
  static Color hero(BuildContext context) => HSLColor.fromColor(
    context.primaryColor,
  ).withLightness(context.isDark ? 0.16 : 0.20).toColor();

  /// The tinted fill for chips, badges and the selected row: mint in light,
  /// a raised green tint in dark (where background2 is a sunken near-black).
  static Color mint(BuildContext context) =>
      context.colorScheme.surfaceContainerHighest;

  /// Brand gold. A fill and a mark on the hero; never text on a light surface.
  static Color gold(BuildContext context) => context.ramadanTheme.accent;

  /// Secondary text and icons on [hero] (≥ 5.8:1 in every palette).
  static const onHeroMuted = Color(0xCCFFFFFF);

  /// Text and icons on a [gold] fill (9.6:1).
  static const onGold = Color(0xFF3D2E00);
  static Color tintForeground(
    BuildContext context,
    Color preferred,
    Color tint,
  ) {
    final background = Color.alphaBlend(tint, context.ramadanTheme.cardSurface);
    final foregroundLuminance = preferred.computeLuminance();
    final backgroundLuminance = background.computeLuminance();
    final light = foregroundLuminance > backgroundLuminance
        ? foregroundLuminance
        : backgroundLuminance;
    final dark = foregroundLuminance < backgroundLuminance
        ? foregroundLuminance
        : backgroundLuminance;
    return (light + .05) / (dark + .05) >= 4.5
        ? preferred
        : context.ramadanTheme.textPrimary;
  }
}

/// Corner radius of a card. Rows and fields inside use smaller radii, so
/// corners stay concentric with the card's.
const kSakinaCardRadius = 24.0;

/// The soft lift under a card in light mode: a wide faint shadow and a
/// tight contact shadow, never a line. Dark mode separates by tone alone.
List<BoxShadow> sakinaCardShadow(BuildContext context) => context.isDark
    ? const []
    : const [
        BoxShadow(
          color: Color(0x0F000000),
          blurRadius: 16,
          offset: Offset(0, 4),
        ),
        BoxShadow(
          color: Color(0x0A000000),
          blurRadius: 2,
          offset: Offset(0, 1),
        ),
      ];

/// A borderless card on the grouped background.
///
/// [highlight] marks the current item (the current step, say) with the mint
/// fill the next-prayer row uses, instead of an outline.
class SakinaCard extends StatelessWidget {
  const SakinaCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
    this.highlight = false,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final fill = highlight
        ? SakinaColors.mint(context)
        : color ?? context.ramadanTheme.cardSurface;
    const shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(kSakinaCardRadius)),
    );
    return SizedBox(
      width: double.infinity,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.all(
            Radius.circular(kSakinaCardRadius),
          ),
          boxShadow: sakinaCardShadow(context),
        ),
        // Material (not DecoratedBox) so ListTile ink and splashes stay
        // visible.
        child: Material(
          color: fill,
          shape: shape,
          clipBehavior: Clip.antiAlias,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Liquid Glass: a translucent, blurred surface for controls that float
/// above the content (the tab bar), lit from the top edge, with a soft
/// shadow and no outline.
class SakinaGlass extends StatelessWidget {
  const SakinaGlass({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(32)),
    this.blur = 24,
  });
  final Widget child;
  final BorderRadius borderRadius;
  final double blur;

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    // Thick enough that labels keep their contrast over any content.
    final fill = dark
        ? const Color(0xFF1E2421).withValues(alpha: .78)
        : Colors.white.withValues(alpha: .74);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? .45 : .10),
            blurRadius: 28,
            offset: const Offset(0, 10),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? .25 : .05),
            blurRadius: 3,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: DecoratedBox(
            decoration: BoxDecoration(color: fill),
            // The specular sheen: light caught along the top edge, fading
            // out by the middle.
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.center,
                  colors: [
                    Colors.white.withValues(alpha: dark ? .10 : .45),
                    Colors.white.withValues(alpha: 0),
                  ],
                ),
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// A tool or row icon: the palette's primary on its tint, one accent family
/// across the app instead of a colour per feature.
class SakinaIconChip extends StatelessWidget {
  const SakinaIconChip(this.icon, {super.key, this.size = 36});
  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    // A rounded square, like the icons in iOS Settings.
    decoration: BoxDecoration(
      color: SakinaColors.mint(context),
      borderRadius: BorderRadius.circular(size * .28),
    ),
    child: Icon(icon, color: context.primaryColor, size: size * .56),
  );
}

class SakinaBadge extends StatelessWidget {
  const SakinaBadge(this.label, {super.key, this.gold = false, this.icon});
  final String label;
  final bool gold;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final tint = gold
        ? SakinaColors.gold(
            context,
          ).withValues(alpha: context.isDark ? .16 : .30)
        : SakinaColors.mint(context);
    final foreground = SakinaColors.tintForeground(
      context,
      gold ? context.ramadanTheme.secondary : context.primaryColor,
      tint,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: gold
            ? SakinaColors.gold(
                context,
              ).withValues(alpha: context.isDark ? .16 : .30)
            : SakinaColors.mint(context),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: foreground),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              style: context.textTheme.labelSmall?.copyWith(color: foreground),
            ),
          ),
        ],
      ),
    );
  }
}

class SakinaSectionTitle extends StatelessWidget {
  const SakinaSectionTitle(this.title, {super.key, this.icon, this.trailing});
  final String title;
  final IconData? icon;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      if (icon != null) ...[
        Icon(icon, color: context.primaryColor, size: 22),
        const SizedBox(width: 8),
      ],
      Expanded(child: Text(title, style: context.textTheme.titleLarge)),
      ?trailing,
    ],
  );
}

/// The root owns tab state; secondary routes can return to any root tab.
class AppTabNavigation {
  static final index = ValueNotifier<int>(0);
  static void select(BuildContext context, int tab) {
    index.value = tab;
    Navigator.of(context).popUntil((route) => route.isFirst);
  }
}

class SakinaSettingsSection extends StatelessWidget {
  const SakinaSettingsSection({
    super.key,
    this.header,
    this.footer,
    required this.children,
  });
  final Widget? header;
  final Widget? footer;
  final List<Widget> children;

  // iOS inset grouped list: the header sits above the card, the rows inside
  // it are split by hairlines.
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (header != null)
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 8),
            child: DefaultTextStyle(
              style: context.textTheme.titleSmall!.copyWith(
                color: context.ramadanTheme.textSecondary,
              ),
              child: header!,
            ),
          ),
        SakinaCard(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var index = 0; index < children.length; index++) ...[
                Material(color: Colors.transparent, child: children[index]),
                if (index < children.length - 1)
                  Divider(
                    height: 1,
                    indent: 16,
                    endIndent: 16,
                    color: context.ramadanTheme.borderColor,
                  ),
              ],
              ?footer,
            ],
          ),
        ),
      ],
    ),
  );
}

class SakinaSettingsTile extends StatelessWidget {
  const SakinaSettingsTile({
    super.key,
    required this.title,
    this.subtitle,
    this.additionalInfo,
    this.leading,
    this.trailing,
    this.onTap,
  });
  final Widget title;
  final Widget? subtitle;
  final Widget? additionalInfo;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 12)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DefaultTextStyle(
                    style: context.textTheme.bodyMedium!,
                    child: title,
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 4),
                    DefaultTextStyle(
                      style: context.textTheme.bodySmall!,
                      child: subtitle!,
                    ),
                  ],
                  if (additionalInfo != null) ...[
                    const SizedBox(height: 8),
                    DefaultTextStyle(
                      style: context.textTheme.bodySmall!,
                      child: additionalInfo!,
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 8), trailing!],
          ],
        ),
      ),
    ),
  );
}

class AppShellScope extends InheritedWidget {
  const AppShellScope({super.key, required super.child, this.activeTab = 0});
  final int activeTab;
  static bool contains(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppShellScope>() != null;
  static bool isActive(BuildContext context, int tab) {
    final shell = context.dependOnInheritedWidgetOfExactType<AppShellScope>();
    return shell == null || shell.activeTab == tab;
  }

  @override
  bool updateShouldNotify(AppShellScope oldWidget) =>
      activeTab != oldWidget.activeTab;
}

/// The tab bar: a Liquid Glass capsule floating over the content.
///
/// The Scaffold that holds it sets `extendBody: true`, so content scrolls
/// under the glass; scroll views pad their end by
/// `MediaQuery.paddingOf(context).bottom` to clear it.
class SakinaBottomBar extends StatelessWidget {
  const SakinaBottomBar({super.key, this.selectedIndex = 0, this.onSelected});
  final int selectedIndex;
  final ValueChanged<int>? onSelected;

  /// The bar for a tab page's own Scaffold: null inside the shell, which
  /// already shows one, so the page keeps the shell's bottom inset.
  static Widget? standalone(BuildContext context, {int selectedIndex = 0}) =>
      AppShellScope.contains(context)
      ? null
      : SakinaBottomBar(selectedIndex: selectedIndex);

  @override
  Widget build(BuildContext context) {
    if (AppShellScope.contains(context) && onSelected == null) {
      return const SizedBox.shrink();
    }
    final labels = [
      context.loc.ui_home,
      'tab_prayers'.tr(),
      'tab_adhkar'.tr(),
      'tab_tasbih'.tr(),
    ];
    final icons = [
      (Icons.home_outlined, Icons.home_rounded),
      (Icons.access_time_rounded, Icons.access_time_filled_rounded),
      (Icons.auto_stories_outlined, Icons.auto_stories_rounded),
      (Icons.touch_app_outlined, Icons.touch_app_rounded),
    ];
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: SakinaGlass(
          borderRadius: const BorderRadius.all(Radius.circular(34)),
          child: NavigationBarTheme(
            data: NavigationBarThemeData(
              height: 68,
              backgroundColor: Colors.transparent,
              surfaceTintColor: Colors.transparent,
              shadowColor: Colors.transparent,
              elevation: 0,
              indicatorColor: SakinaColors.mint(context),
              indicatorShape: const StadiumBorder(),
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              labelTextStyle: WidgetStateProperty.resolveWith(
                (states) => context.textTheme.labelSmall?.copyWith(
                  // Not textSecondary: over the hero card scrolling under
                  // the glass that fell to ~4:1.
                  color: states.contains(WidgetState.selected)
                      ? context.primaryColor
                      : context.ramadanTheme.textPrimary,
                  fontSize: 11,
                  fontWeight: states.contains(WidgetState.selected)
                      ? FontWeight.w600
                      : FontWeight.w400,
                ),
              ),
              iconTheme: WidgetStateProperty.resolveWith(
                (states) => IconThemeData(
                  size: 23,
                  color: states.contains(WidgetState.selected)
                      ? context.primaryColor
                      : context.ramadanTheme.textPrimary,
                ),
              ),
            ),
            child: NavigationBar(
              selectedIndex: selectedIndex,
              onDestinationSelected:
                  onSelected ??
                  (index) => AppTabNavigation.select(context, index),
              destinations: List.generate(
                labels.length,
                (i) => NavigationDestination(
                  icon: Icon(icons[i].$1),
                  selectedIcon: Icon(icons[i].$2),
                  label: labels[i],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
