import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../models/listing.dart';
import '../router/navigation.dart';
import '../theme/app_theme.dart';

/// Bottom space screens need to clear the floating dock.
const double kDockInset = 96;

/// Marks a subtree that sits above the floating dock. Transient UI uses it to
/// decide whether it has to clear the dock or only the system gesture inset.
class KsnDockScope extends InheritedWidget {
  const KsnDockScope({super.key, required super.child});

  static bool isShownIn(BuildContext context) =>
      context.getElementForInheritedWidgetOfExactType<KsnDockScope>() != null;

  @override
  bool updateShouldNotify(KsnDockScope oldWidget) => false;
}

final _php = NumberFormat.decimalPattern('en_PH');
String php(num v) => '₱${_php.format(v)}';
String phpShort(num v) {
  if (v >= 1000000) {
    final m = v / 1000000;
    return '₱${m == m.roundToDouble() ? m.toStringAsFixed(0) : m.toStringAsFixed(m * 100 % 10 == 0 ? 1 : 2)}M';
  }
  return '₱${(v / 1000).round()}K';
}

String sqm(num v) => '${_php.format(v)} sqm';

/// Price line for a catalog listing: never shows `₱0` for unpriced lots.
String listingPrice(Listing lot) =>
    lot.hasPrice ? php(lot.price!) : 'Price on request';

/// Network or asset image with a branded placeholder while loading / on error.
class KsnImage extends StatelessWidget {
  const KsnImage(
    this.asset, {
    super.key,
    this.fit = BoxFit.cover,
    this.radius = 0,
    this.width,
    this.height,
  });
  final String asset;
  final BoxFit fit;
  final double radius;
  final double? width, height;

  bool get _isRemote =>
      asset.startsWith('http://') || asset.startsWith('https://');

  Widget _placeholder() => Container(
    width: width,
    height: height,
    color: KsnColors.surfaceContainer,
    alignment: Alignment.center,
    child: Icon(
      Icons.landscape_outlined,
      color: KsnColors.onSurfaceVariant.withValues(alpha: .5),
      size: 28,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final Widget image;
    if (asset.trim().isEmpty) {
      image = _placeholder();
    } else if (_isRemote) {
      image = Image.network(
        asset,
        fit: fit,
        width: width,
        height: height,
        loadingBuilder: (context, child, progress) =>
            progress == null ? child : _placeholder(),
        errorBuilder: (_, _, _) => _placeholder(),
      );
    } else {
      image = Image.asset(
        asset,
        fit: fit,
        width: width,
        height: height,
        errorBuilder: (_, _, _) => _placeholder(),
      );
    }
    return ClipRRect(borderRadius: BorderRadius.circular(radius), child: image);
  }
}

class KsnLoading extends StatelessWidget {
  const KsnLoading({super.key, this.label = 'Loading lots…'});
  final String label;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(color: KsnColors.primary),
          const SizedBox(height: 16),
          Text(label, style: KsnText.bodyMd.variant),
        ],
      ),
    ),
  );
}

class KsnErrorView extends StatelessWidget {
  const KsnErrorView({
    super.key,
    required this.message,
    this.onRetry,
    this.retryLabel = 'Try again',
  });
  final String message, retryLabel;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.cloud_off_outlined,
            size: 36,
            color: KsnColors.outline,
          ),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: KsnText.bodyMd.variant,
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 16),
            KsnButton(
              label: retryLabel,
              style: KsnButtonStyle.outlined,
              height: 44,
              expand: false,
              onPressed: onRetry,
            ),
          ],
        ],
      ),
    ),
  );
}

class KsnEmptyView extends StatelessWidget {
  const KsnEmptyView({super.key, required this.message, this.icon});
  final String message;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon ?? Icons.search_off, size: 36, color: KsnColors.outline),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: KsnText.bodyMd.variant,
          ),
        ],
      ),
    ),
  );
}

// ───────────────────────── Buttons ─────────────────────────

enum KsnButtonStyle { primary, outlined, tonal, text }

class KsnButton extends StatelessWidget {
  const KsnButton({
    super.key,
    required this.label,
    this.onPressed,
    this.style = KsnButtonStyle.primary,
    this.icon,
    this.trailingIcon,
    this.height = 52,
    this.expand = true,
  });
  final String label;
  final VoidCallback? onPressed;
  final KsnButtonStyle style;
  final IconData? icon, trailingIcon;
  final double height;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final fg = switch (style) {
      KsnButtonStyle.primary => KsnColors.onPrimary,
      KsnButtonStyle.tonal => KsnColors.onPrimaryContainer,
      _ => KsnColors.primary,
    };
    final bg = switch (style) {
      KsnButtonStyle.primary => KsnColors.primary,
      KsnButtonStyle.tonal => KsnColors.primaryContainer,
      _ => Colors.transparent,
    };
    final child = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 20, color: fg),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: KsnText.labelLg.colored(fg),
          ),
        ),
        if (trailingIcon != null) ...[
          const SizedBox(width: 8),
          Icon(trailingIcon, size: 20, color: fg),
        ],
      ],
    );
    return Opacity(
      opacity: onPressed == null ? 0.5 : 1,
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(KsnRadius.md),
        child: InkWell(
          borderRadius: BorderRadius.circular(KsnRadius.md),
          onTap: onPressed,
          child: Container(
            height: height,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(KsnRadius.md),
              border: style == KsnButtonStyle.outlined
                  ? Border.all(color: KsnColors.outlineVariant)
                  : null,
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

class KsnIconButton extends StatelessWidget {
  const KsnIconButton(
    this.icon, {
    super.key,
    this.onTap,
    this.filled = false,
    this.color,
    this.size = 40,
  });
  final IconData icon;
  final VoidCallback? onTap;
  final bool filled;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) => InkResponse(
    onTap: onTap,
    radius: size / 2,
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: filled ? KsnColors.surface : Colors.transparent,
        border: filled ? Border.all(color: KsnColors.outlineVariant) : null,
      ),
      child: Icon(icon, size: 22, color: color ?? KsnColors.onSurface),
    ),
  );
}

// ───────────────────────── Inputs ─────────────────────────

class KsnTextField extends StatelessWidget {
  const KsnTextField({
    super.key,
    this.label,
    this.hint,
    this.icon,
    this.controller,
    this.focusNode,
    this.obscure = false,
    this.keyboardType,
    this.suffix,
    this.maxLines = 1,
    this.initialValue,
    this.onChanged,
    this.onSubmitted,
    this.inputFormatters,
    this.textAlign = TextAlign.start,
    this.readOnly = false,
    this.enabled = true,
    this.errorText,
  });
  final String? label, hint, initialValue, errorText;
  final IconData? icon;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final bool obscure, readOnly, enabled;
  final TextInputType? keyboardType;
  final Widget? suffix;
  final int maxLines;
  final ValueChanged<String>? onChanged, onSubmitted;
  final List<TextInputFormatter>? inputFormatters;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    final field = TextFormField(
      controller: controller,
      focusNode: focusNode,
      initialValue: controller == null ? initialValue : null,
      obscureText: obscure,
      keyboardType: keyboardType,
      maxLines: maxLines,
      onChanged: onChanged,
      onFieldSubmitted: onSubmitted,
      inputFormatters: inputFormatters,
      textAlign: textAlign,
      readOnly: readOnly,
      enabled: enabled,
      style: KsnText.bodyLg,
      decoration: InputDecoration(
        hintText: hint,
        errorText: errorText,
        prefixIcon: icon == null
            ? null
            : Icon(icon, size: 20, color: KsnColors.onSurfaceVariant),
        suffixIcon: suffix,
        constraints: maxLines == 1 ? const BoxConstraints(minHeight: 48) : null,
      ),
    );
    if (label == null) return field;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label!, style: KsnText.labelMd.variant),
        const SizedBox(height: 6),
        field,
      ],
    );
  }
}

// ───────────────────────── Chips, pills, badges ─────────────────────────

class KsnChip extends StatelessWidget {
  const KsnChip(
    this.label, {
    super.key,
    this.selected = false,
    this.onTap,
    this.icon,
    this.compact = false,
    this.wrapLabel = false,
  });
  final String label;
  final bool selected, compact, wrapLabel;
  final VoidCallback? onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final labelText = Text(
      label,
      style: KsnText.labelMd.colored(
        selected ? KsnColors.onPrimary : KsnColors.onSurface,
      ),
    );
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: KsnMotion.state,
        curve: Curves.easeOut,
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 12 : 16,
          // 8 (design `py-sm`) keeps the pill at 36px tall with the 18px label
          // line and the 1px border; 9 made it 38px and clipped tight rows.
          vertical: compact ? 6 : 8,
        ),
        decoration: BoxDecoration(
          color: selected ? KsnColors.primary : KsnColors.surface,
          borderRadius: BorderRadius.circular(KsnRadius.full),
          border: Border.all(
            color: selected ? KsnColors.primary : KsnColors.outlineVariant,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 16,
                color: selected
                    ? KsnColors.onPrimary
                    : KsnColors.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
            ],
            if (wrapLabel) Flexible(child: labelText) else labelText,
          ],
        ),
      ),
    );
  }
}

class KsnPill extends StatelessWidget {
  const KsnPill(
    this.label, {
    super.key,
    this.bg = KsnColors.primaryContainer,
    this.fg = KsnColors.onPrimaryContainer,
    this.icon,
    this.wrapLabel = false,
  });
  final String label;
  final Color bg, fg;
  final IconData? icon;
  final bool wrapLabel;

  factory KsnPill.sand(String label, {Key? key}) => KsnPill(
    label,
    key: key,
    bg: KsnColors.secondaryContainer,
    fg: KsnColors.onSecondaryContainer,
  );
  factory KsnPill.error(String label, {Key? key}) => KsnPill(
    label,
    key: key,
    bg: KsnColors.errorContainer,
    fg: KsnColors.onErrorContainer,
  );

  @override
  Widget build(BuildContext context) {
    final labelText = Text(label, style: KsnText.labelSm.colored(fg));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(KsnRadius.full),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: fg),
            const SizedBox(width: 4),
          ],
          if (wrapLabel) Flexible(child: labelText) else labelText,
        ],
      ),
    );
  }
}

/// Underlined/segmented tab row such as "All (3) · Active (2)".
class KsnTabBarLite extends StatelessWidget {
  const KsnTabBarLite({
    super.key,
    required this.tabs,
    required this.index,
    required this.onChanged,
  });
  final List<String> tabs;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      border: Border(bottom: BorderSide(color: KsnColors.outlineVariant)),
    ),
    child: Row(
      children: [
        for (var i = 0; i < tabs.length; i++)
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onChanged(i),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: i == index
                          ? KsnColors.primary
                          : Colors.transparent,
                      width: 2,
                    ),
                  ),
                ),
                child: Text(
                  tabs[i],
                  textAlign: TextAlign.center,
                  style: KsnText.labelMd
                      .colored(
                        i == index
                            ? KsnColors.primary
                            : KsnColors.onSurfaceVariant,
                      )
                      .weight(i == index ? FontWeight.w600 : FontWeight.w500),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

// ───────────────────────── Images & avatars ─────────────────────────

({Color bg, Color fg}) ksnAvatarToneColors(String tone) {
  switch (tone) {
    case 'clay':
      return (bg: KsnColors.secondary, fg: Colors.white);
    case 'sun':
      return (bg: KsnColors.warmSand, fg: KsnColors.onWarmSand);
    case 'moss':
      return (bg: KsnColors.outline, fg: KsnColors.surface);
    case 'sage':
      return (bg: KsnColors.primaryContainer, fg: KsnColors.onPrimaryContainer);
    default:
      return (bg: KsnColors.primary, fg: KsnColors.onPrimary);
  }
}

class KsnAvatar extends StatelessWidget {
  const KsnAvatar({
    super.key,
    this.asset,
    this.url,
    this.initials = '',
    this.size = 40,
    this.bg = KsnColors.primaryContainer,
    this.fg = KsnColors.onPrimaryContainer,
  });
  final String? asset, url;
  final String initials;
  final double size;
  final Color bg, fg;

  Widget _fallback() => Text(
    initials,
    style: KsnText.labelLg.colored(fg).copyWith(fontSize: size * 0.36),
  );

  @override
  Widget build(BuildContext context) {
    final photo = url;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: bg),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: asset != null
          ? Image.asset(asset!, fit: BoxFit.cover, width: size, height: size)
          : photo != null && photo.isNotEmpty
          ? Image.network(
              photo,
              fit: BoxFit.cover,
              width: size,
              height: size,
              errorBuilder: (_, _, _) => _fallback(),
            )
          : _fallback(),
    );
  }
}

// ───────────────────────── Layout helpers ─────────────────────────

/// Standard sub-screen scaffold with the back-arrow header.
class KsnPage extends StatelessWidget {
  const KsnPage({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
    this.bottom,
    this.onBack,
    this.subtitle,
    this.background = KsnColors.surface,
    this.scroll = true,
    this.onRefresh,
    this.padding = const EdgeInsets.fromLTRB(
      KsnSpace.pageH,
      8,
      KsnSpace.pageH,
      24,
    ),
  });
  final String title;
  final String? subtitle;
  final Widget child;
  final Widget? trailing, bottom;
  final VoidCallback? onBack;
  final Color background;
  final bool scroll;
  final Future<void> Function()? onRefresh;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: background,
    body: SafeArea(
      bottom: bottom == null,
      child: Column(
        children: [
          KsnHeader(
            title: title,
            subtitle: subtitle,
            trailing: trailing,
            onBack: onBack,
          ),
          Expanded(
            child: scroll
                ? (onRefresh == null
                      ? SingleChildScrollView(padding: padding, child: child)
                      : RefreshIndicator(
                          color: KsnColors.primary,
                          onRefresh: onRefresh!,
                          child: SingleChildScrollView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: padding,
                            child: child,
                          ),
                        ))
                : Padding(padding: padding, child: child),
          ),
          if (bottom != null)
            Container(
              padding: EdgeInsets.fromLTRB(
                20,
                12,
                20,
                12 + MediaQuery.of(context).padding.bottom,
              ),
              decoration: const BoxDecoration(
                color: KsnColors.surface,
                border: Border(
                  top: BorderSide(color: KsnColors.outlineVariant),
                ),
              ),
              child: bottom,
            ),
        ],
      ),
    ),
  );
}

class KsnHeader extends StatelessWidget {
  const KsnHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onBack,
    this.showBack = true,
  });
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onBack;
  final bool showBack;

  @override
  Widget build(BuildContext context) => Container(
    // Content-sized with a 56 floor: a tight 56 clips the title and subtitle
    // as soon as the system text scale grows their line boxes.
    constraints: const BoxConstraints(minHeight: 56),
    padding: const EdgeInsets.symmetric(horizontal: 12),
    child: Row(
      children: [
        if (showBack)
          KsnIconButton(
            Icons.arrow_back,
            onTap: onBack ?? () => ksnPop(context),
          )
        else
          const SizedBox(width: 8),
        const SizedBox(width: 4),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: KsnText.headlineSm,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (subtitle != null)
                Text(subtitle!, style: KsnText.labelSm.variant),
            ],
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

class KsnSectionHeader extends StatelessWidget {
  const KsnSectionHeader(this.title, {super.key, this.action, this.onAction});
  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      Expanded(child: Text(title, style: KsnText.headlineSm)),
      if (action != null) ...[
        const SizedBox(width: 12),
        GestureDetector(
          onTap: onAction,
          child: Text(
            action!,
            style: KsnText.labelMd.colored(KsnColors.primary),
          ),
        ),
      ],
    ],
  );
}

class KsnCard extends StatelessWidget {
  const KsnCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.color = KsnColors.surface,
    this.borderColor = KsnColors.outlineVariant,
    this.radius = KsnRadius.lg,
  });
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Color color, borderColor;
  final double radius;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor),
      ),
      child: child,
    ),
  );
}

enum KsnNoticeTone { info, error, success }

class KsnNotice extends StatelessWidget {
  const KsnNotice({
    super.key,
    required this.message,
    this.tone = KsnNoticeTone.info,
    this.icon,
  });

  final String message;
  final KsnNoticeTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, defaultIcon) = switch (tone) {
      KsnNoticeTone.error => (
        KsnColors.errorContainer,
        KsnColors.onErrorContainer,
        Icons.error_outline,
      ),
      KsnNoticeTone.success => (
        KsnColors.primaryContainer,
        KsnColors.onPrimaryContainer,
        Icons.check_circle_outline,
      ),
      KsnNoticeTone.info => (
        KsnColors.surfaceContainer,
        KsnColors.onSurfaceVariant,
        Icons.info_outline,
      ),
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(KsnRadius.md),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon ?? defaultIcon, size: 18, color: fg),
          const SizedBox(width: 8),
          Expanded(child: Text(message, style: KsnText.labelMd.colored(fg))),
        ],
      ),
    );
  }
}

class KsnDivider extends StatelessWidget {
  const KsnDivider({super.key});
  @override
  Widget build(BuildContext context) =>
      const Divider(height: 1, thickness: 1, color: KsnColors.outlineVariant);
}

class KsnListRow extends StatelessWidget {
  const KsnListRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
    this.trailing,
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: KsnColors.primaryContainer.withValues(alpha: .5),
              borderRadius: BorderRadius.circular(KsnRadius.md),
            ),
            child: Icon(icon, size: 20, color: KsnColors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: KsnText.titleMd.copyWith(fontSize: 15)),
                if (subtitle != null)
                  Text(subtitle!, style: KsnText.labelSm.variant),
              ],
            ),
          ),
          trailing ??
              const Icon(
                Icons.chevron_right,
                color: KsnColors.onSurfaceVariant,
              ),
        ],
      ),
    ),
  );
}

void showKsnToast(BuildContext context, String message) {
  final m = ScaffoldMessenger.of(context);
  m.hideCurrentSnackBar();
  m.showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: KsnColors.onSurface,
      // Clear the dock when the route has one; on dockless routes the Scaffold
      // already lifts floating SnackBars above the system inset.
      margin: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        KsnDockScope.isShownIn(context) ? kDockInset : 20,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(KsnRadius.md),
      ),
      duration: const Duration(seconds: 2),
      content: Text(message, style: KsnText.labelMd.colored(Colors.white)),
    ),
  );
}

Future<T?> showKsnSheet<T>(BuildContext context, WidgetBuilder builder) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      backgroundColor: KsnColors.surface,
      barrierColor: Colors.black54,
      useRootNavigator: true,
      sheetAnimationStyle: const AnimationStyle(
        duration: KsnMotion.surface,
        curve: KsnMotion.surfaceCurve,
      ),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(KsnRadius.xl)),
      ),
      builder: builder,
    );

class KsnSheetHandle extends StatelessWidget {
  const KsnSheetHandle({super.key});
  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      margin: const EdgeInsets.only(top: 10, bottom: 8),
      width: 40,
      height: 4,
      decoration: BoxDecoration(
        color: KsnColors.outlineVariant,
        borderRadius: BorderRadius.circular(2),
      ),
    ),
  );
}

// ───────────────────────── Lot cards ─────────────────────────

class KsnFavoriteButton extends StatelessWidget {
  const KsnFavoriteButton({
    super.key,
    required this.saved,
    required this.onTap,
    this.size = 36,
  });
  final bool saved;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: .92),
      ),
      child: Icon(
        saved ? Icons.favorite : Icons.favorite_border,
        size: 20,
        color: saved ? KsnColors.error : KsnColors.onSurface,
      ),
    ),
  );
}

class KsnCompareButton extends StatelessWidget {
  const KsnCompareButton({
    super.key,
    required this.comparing,
    required this.onTap,
    this.size = 36,
  });
  final bool comparing;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: comparing ? 'Remove from compare' : 'Compare',
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: comparing
              ? KsnColors.primary
              : Colors.white.withValues(alpha: .92),
        ),
        child: Icon(
          Icons.compare_arrows,
          size: 18,
          color: comparing ? KsnColors.onPrimary : KsnColors.onSurface,
        ),
      ),
    ),
  );
}

/// Elevated lot card: photo header, price + area, location line.
class KsnLotCard extends StatelessWidget {
  const KsnLotCard({
    super.key,
    required this.lot,
    required this.saved,
    required this.onTap,
    required this.onToggleSaved,
    this.comparing = false,
    this.onToggleCompare,
    this.width,
    this.aspect = 16 / 9,
    this.showPerSqm = false,
    this.badge,
  });
  final Listing lot;
  final bool saved;
  final VoidCallback onTap, onToggleSaved;
  final bool comparing;
  final VoidCallback? onToggleCompare;
  final double? width;
  final double aspect;
  final bool showPerSqm;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final perSqm = lot.effectivePricePerSqm;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: width,
        decoration: BoxDecoration(
          color: KsnColors.surface,
          borderRadius: BorderRadius.circular(KsnRadius.lg),
          border: Border.all(color: KsnColors.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: aspect,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  KsnImage(lot.cover),
                  Positioned(
                    left: 12,
                    top: 12,
                    child: KsnPill(
                      badge ?? (lot.isVerified ? 'Verified' : lot.propertyType),
                      icon: lot.isVerified
                          ? Icons.verified
                          : Icons.sell_outlined,
                      wrapLabel: true,
                    ),
                  ),
                  Positioned(
                    right: 12,
                    top: 12,
                    child: KsnFavoriteButton(
                      saved: saved,
                      onTap: onToggleSaved,
                    ),
                  ),
                  if (onToggleCompare != null)
                    Positioned(
                      right: 12,
                      top: 56,
                      child: KsnCompareButton(
                        comparing: comparing,
                        onTap: onToggleCompare!,
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Text(
                          listingPrice(lot),
                          style: KsnText.headlineSm.tabular.colored(
                            KsnColors.primary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          showPerSqm && perSqm != null
                              ? '${php(perSqm.round())} / sqm'
                              : sqm(lot.areaSqm.round()),
                          style: KsnText.labelMd.variant.tabular,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        size: 16,
                        color: KsnColors.onSurfaceVariant,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          lot.locationLine,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: KsnText.bodyMd.variant,
                        ),
                      ),
                      if (showPerSqm)
                        Text(
                          sqm(lot.areaSqm.round()),
                          style: KsnText.labelMd.variant.tabular,
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact horizontal lot tile (Home "Newly listed", saved/recent).
class KsnLotTile extends StatelessWidget {
  const KsnLotTile({
    super.key,
    required this.lot,
    required this.onTap,
    this.subtitle,
  });
  final Listing lot;
  final VoidCallback onTap;
  final String? subtitle;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(KsnRadius.lg),
        border: Border.all(color: KsnColors.outlineVariant),
      ),
      child: Row(
        children: [
          KsnImage(lot.cover, radius: KsnRadius.md, width: 72, height: 72),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(listingPrice(lot), style: KsnText.titleMd.tabular),
                Text(
                  subtitle ?? '${lot.cityShort} · ${sqm(lot.areaSqm.round())}',
                  style: KsnText.labelMd.variant,
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
