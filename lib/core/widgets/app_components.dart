import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';

class AppPrimaryButton extends StatelessWidget {
  const AppPrimaryButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final child = loading
        ? const SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : Text(label);
    return icon == null
        ? FilledButton(onPressed: loading ? null : onPressed, child: child)
        : FilledButton.icon(
            onPressed: loading ? null : onPressed,
            icon: Icon(icon),
            label: child,
          );
  }
}

class AppOutlineButton extends StatelessWidget {
  const AppOutlineButton({
    required this.label,
    required this.onPressed,
    this.icon,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => icon == null
      ? OutlinedButton(onPressed: onPressed, child: Text(label))
      : OutlinedButton.icon(
          onPressed: onPressed,
          icon: Icon(icon),
          label: Text(label),
        );
}

enum AppBadgeKind { neutral, primary, secondary, success, warning, error }

class AppBadge extends StatelessWidget {
  const AppBadge({
    required this.label,
    this.kind = AppBadgeKind.neutral,
    this.icon,
    super.key,
  });

  final String label;
  final AppBadgeKind kind;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final (background, foreground) = switch (kind) {
      AppBadgeKind.primary => (
        colors.primaryContainer,
        colors.onPrimaryContainer,
      ),
      AppBadgeKind.secondary => (
        colors.secondaryContainer,
        colors.onSecondaryContainer,
      ),
      AppBadgeKind.success => (
        colors.tertiaryContainer,
        colors.onTertiaryContainer,
      ),
      AppBadgeKind.warning => (
        const Color(0xFFFED7AA),
        const Color(0xFF9A3412),
      ),
      AppBadgeKind.error => (colors.errorContainer, colors.onErrorContainer),
      AppBadgeKind.neutral => (
        colors.surfaceContainerHigh,
        colors.onSurfaceVariant,
      ),
    };
    return Semantics(
      label: label,
      child: Container(
        constraints: const BoxConstraints(minHeight: 24),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: AppSpacing.xxs,
        ),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: AppLayout.statusIconSize, color: foreground),
              const SizedBox(width: AppSpacing.xxs),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall
                    ?.copyWith(color: foreground, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AppVerifiedBadge extends StatelessWidget {
  const AppVerifiedBadge({this.label = 'Verified', super.key});

  final String label;

  @override
  Widget build(BuildContext context) => AppBadge(
    label: label,
    kind: AppBadgeKind.secondary,
    icon: Icons.verified_outlined,
  );
}

enum AppStatusKind { pending, approved, rejected, verified, unverified }

class AppStatusBadge extends StatelessWidget {
  const AppStatusBadge({required this.status, required this.label, super.key});

  final AppStatusKind status;
  final String label;

  @override
  Widget build(BuildContext context) {
    final kind = switch (status) {
      AppStatusKind.pending => AppBadgeKind.warning,
      AppStatusKind.approved || AppStatusKind.verified => AppBadgeKind.success,
      AppStatusKind.rejected => AppBadgeKind.error,
      AppStatusKind.unverified => AppBadgeKind.neutral,
    };
    final icon = switch (status) {
      AppStatusKind.pending => Icons.schedule,
      AppStatusKind.approved ||
      AppStatusKind.verified => Icons.verified_outlined,
      AppStatusKind.rejected => Icons.cancel_outlined,
      AppStatusKind.unverified => Icons.help_outline,
    };
    return AppBadge(label: label, kind: kind, icon: icon);
  }
}

class AppFilterChip extends StatelessWidget {
  const AppFilterChip({
    required this.label,
    required this.selected,
    this.onSelected,
    this.icon,
    super.key,
  });

  final String label;
  final bool selected;
  final ValueChanged<bool>? onSelected;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => FilterChip(
    label: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 18),
          const SizedBox(width: AppSpacing.xxs),
        ],
        Text(label),
      ],
    ),
    selected: selected,
    onSelected: onSelected,
    showCheckmark: false,
    visualDensity: VisualDensity.compact,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.compact),
      side: BorderSide(
        color: selected
            ? Theme.of(context).colorScheme.primary
            : Theme.of(context).colorScheme.outlineVariant,
      ),
    ),
  );
}

class AppSectionHeader extends StatelessWidget {
  const AppSectionHeader({
    required this.title,
    this.subtitle,
    this.action,
    super.key,
  });

  final String title;
  final String? subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final text = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title, style: Theme.of(context).textTheme.headlineSmall),
          if (subtitle != null) ...[
            const SizedBox(height: AppSpacing.xxs),
            Text(
              subtitle!,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      );
      if (action == null) return text;
      return Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(child: text),
          const SizedBox(width: AppSpacing.sm),
          Flexible(flex: 0, child: action!),
        ],
      );
    },
  );
}

class AppSearchField extends StatelessWidget {
  const AppSearchField({
    required this.controller,
    required this.hintText,
    this.onChanged,
    this.onSubmitted,
    this.trailing,
    super.key,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    onChanged: onChanged,
    onSubmitted: onSubmitted,
    textInputAction: TextInputAction.search,
    decoration: InputDecoration(
      hintText: hintText,
      prefixIcon: const Icon(Icons.search),
      suffixIcon: trailing,
    ),
  );
}

class AppPricePill extends StatelessWidget {
  const AppPricePill({required this.price, this.unit, super.key});

  final String price;
  final String? unit;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(maxWidth: 220),
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.sm,
      vertical: AppSpacing.xxs,
    ),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.primary,
      borderRadius: BorderRadius.circular(AppRadius.pill),
    ),
    child: Wrap(
      alignment: WrapAlignment.start,
      crossAxisAlignment: WrapCrossAlignment.end,
      spacing: AppSpacing.xxs,
      children: [
        Text(
          price,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
            color: Theme.of(context).colorScheme.onPrimary,
            fontFamily: 'SpaceGrotesk',
            fontWeight: FontWeight.w700,
          ),
        ),
        if (unit != null)
          Text(
            unit!,
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: Theme.of(context).colorScheme.onPrimary),
          ),
      ],
    ),
  );
}

class AppLocationLine extends StatelessWidget {
  const AppLocationLine({required this.location, this.category, super.key});

  final String location;
  final String? category;

  @override
  Widget build(BuildContext context) {
    final label = [
      if (location.trim().isNotEmpty) location,
      if (category != null && category!.trim().isNotEmpty) category!,
    ].join(' · ');
    if (label.isEmpty) return const SizedBox.shrink();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          Icons.location_on_outlined,
          size: AppLayout.statusIconSize,
          color: Theme.of(context).colorScheme.secondary,
        ),
        const SizedBox(width: AppSpacing.xxs),
        Expanded(
          child: Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

class AppMetricCard extends StatelessWidget {
  const AppMetricCard({
    required this.label,
    required this.value,
    this.icon,
    this.detail,
    super.key,
  });

  final String label;
  final String value;
  final IconData? icon;
  final Widget? detail;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              if (icon != null) ...[
                const SizedBox(width: AppSpacing.xs),
                Icon(
                  icon,
                  size: 20,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            value,
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(fontFamily: 'SpaceGrotesk'),
          ),
          if (detail != null) ...[
            const SizedBox(height: AppSpacing.xxs),
            detail!,
          ],
        ],
      ),
    ),
  );
}

class AppEmptyStateCard extends StatelessWidget {
  const AppEmptyStateCard({
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.inbox_outlined,
            size: AppLayout.statusPlaceholderIconSize,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: AppSpacing.md),
            AppOutlineButton(label: actionLabel!, onPressed: onAction),
          ],
        ],
      ),
    ),
  );
}

class AppLoadingShimmerCard extends StatelessWidget {
  const AppLoadingShimmerCard({this.showImage = true, super.key});

  final bool showImage;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showImage)
          const AspectRatio(
            aspectRatio: AppLayout.listingImageAspectRatio,
            child: _ShimmerBlock(),
          ),
        const Padding(
          padding: EdgeInsets.all(AppSpacing.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ShimmerBlock(height: 16),
              SizedBox(height: AppSpacing.xs),
              _ShimmerBlock(height: 16, width: 140),
              SizedBox(height: AppSpacing.sm),
              _ShimmerBlock(height: 12, width: 180),
            ],
          ),
        ),
      ],
    ),
  );
}

class _ShimmerBlock extends StatelessWidget {
  const _ShimmerBlock({this.width, this.height});

  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(AppRadius.compact),
    ),
  );
}
