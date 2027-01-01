import 'package:flutter/material.dart';

import '../theme/orva_theme.dart';
import '../logging/orva_diagnostics.dart';

class OrvaPageHeader extends StatelessWidget {
  const OrvaPageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });
  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.headlineMedium),
                if (subtitle != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    subtitle!,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 12), trailing!],
        ],
      ),
    );
  }
}

class OrvaSectionHeader extends StatelessWidget {
  const OrvaSectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
    this.trailing,
  });
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.titleMedium),
        ),
        ?trailing,
        if (actionLabel != null && onAction != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            child: Text(actionLabel!),
          ),
      ],
    );
  }
}

class OrvaSurface extends StatelessWidget {
  const OrvaSurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
    this.onTap,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(16);
    final decoration = BoxDecoration(
      color: color ?? (isDark ? OrvaColors.darkSurface : OrvaColors.surface),
      borderRadius: radius,
      border: Border.all(
        color: isDark ? OrvaColors.darkBorder : OrvaColors.border,
      ),
      boxShadow: isDark
          ? null
          : [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.035),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ],
    );
    if (onTap == null) {
      return Container(padding: padding, decoration: decoration, child: child);
    }
    // Ink paints the decoration above the Material so the tap ripple stays
    // visible instead of being hidden behind an opaque Container.
    return Material(
      color: Colors.transparent,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Ink(padding: padding, decoration: decoration, child: child),
      ),
    );
  }
}

class OrvaEmptyState extends StatelessWidget {
  const OrvaEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.compact = false,
  });
  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: compact ? 44 : 54,
          height: compact ? 44 : 54,
          decoration: BoxDecoration(
            color: OrvaColors.primary.withValues(alpha: 0.09),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Icon(icon, color: OrvaColors.primary, size: compact ? 22 : 26),
        ),
        const SizedBox(height: 12),
        Text(
          title,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 6),
        Text(
          message,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        if (actionLabel != null && onAction != null) ...[
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: onAction,
            icon: const Icon(Icons.add, size: 18),
            label: Text(actionLabel!),
          ),
        ],
      ],
    );
    return Padding(
      padding: EdgeInsets.all(compact ? 16 : 26),
      child: Center(child: content),
    );
  }
}

Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  String actionLabel = 'Confirmar',
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final accent = destructive ? OrvaColors.error : OrvaColors.primary;
      return AlertDialog(
        icon: Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.12),
            shape: BoxShape.circle,
          ),
          child: Icon(
            destructive
                ? Icons.warning_amber_rounded
                : Icons.help_outline_rounded,
            color: accent,
            size: 26,
          ),
        ),
        title: Text(title, textAlign: TextAlign.center),
        content: Text(message, textAlign: TextAlign.center),
        actionsPadding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: destructive
                ? FilledButton.styleFrom(
                    backgroundColor: OrvaColors.error,
                    foregroundColor: Colors.white,
                  )
                : null,
            child: Text(actionLabel),
          ),
        ],
      );
    },
  );
  return result ?? false;
}

void showOrvaError(BuildContext context, Object error) {
  OrvaDiagnostics.instance.recordException(
    error,
    StackTrace.current,
    category: 'ui-operation',
    module: 'presentation',
  );
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    const SnackBar(
      backgroundColor: OrvaColors.error,
      content: Row(
        children: [
          Icon(Icons.error_outline_rounded, color: Colors.white, size: 20),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Não foi possível concluir esta ação. Tente novamente.',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    ),
  );
}

void showOrvaMessage(BuildContext context, String message) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      backgroundColor: OrvaColors.primary900,
      content: Row(
        children: [
          Icon(
            Icons.check_circle_outline_rounded,
            color: OrvaColors.primary300,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(message, style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    ),
  );
}

String formatMinutes(int minutes) {
  final hours = minutes ~/ 60;
  final remaining = minutes % 60;
  if (hours == 0) return '${remaining}min';
  if (remaining == 0) return '${hours}h';
  return '${hours}h ${remaining}min';
}

String formatClock(int minuteOfDay) {
  final h = minuteOfDay ~/ 60;
  final m = minuteOfDay % 60;
  return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
}

String? stringValue(Object? value) => value?.toString();
int intValue(Object? value, [int fallback = 0]) =>
    value is num ? value.toInt() : fallback;
double doubleValue(Object? value, [double fallback = 0]) =>
    value is num ? value.toDouble() : fallback;

/// Keeps controllers owned by a dialog alive until the route is fully disposed,
/// including its exit animation. Disposing right after `showDialog` resolves
/// can rebuild the exiting route against already-disposed controllers.
class DialogDisposer extends StatefulWidget {
  const DialogDisposer({
    super.key,
    required this.onDispose,
    required this.child,
  });

  final VoidCallback onDispose;
  final Widget child;

  @override
  State<DialogDisposer> createState() => _DialogDisposerState();
}

class _DialogDisposerState extends State<DialogDisposer> {
  @override
  void dispose() {
    widget.onDispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
