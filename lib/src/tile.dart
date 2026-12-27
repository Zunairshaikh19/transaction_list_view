import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import 'formatting.dart';
import 'labels.dart';
import 'models.dart';
import 'theme.dart';

/// The default row. Use it inside your own `itemBuilder` to wrap or extend it.
class TransactionTile extends StatelessWidget {
  const TransactionTile({
    super.key,
    required this.item,
    this.onTap,
    this.labels = const TransactionListLabels(),
    this.hideAmount = false,
  });

  final TransactionItem item;
  final VoidCallback? onTap;
  final TransactionListLabels labels;

  /// Shows dots in place of the amount.
  final bool hideAmount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = TransactionListTheme.of(context);
    final locale = Localizations.localeOf(context).toString();
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    final failed = item.status == TransactionStatus.failed;
    final incoming = item.direction == TransactionDirection.incoming;
    final time = DateFormat.jm(locale).format(item.date.toLocal());
    final details = [item.subtitle ?? item.category?.label, time].nonNulls;
    final amount = hideAmount
        ? '••••••'
        : formatAmount(item.amountMinor, item.currency, locale: locale);
    final statusColor = failed ? colors.failedColor : colors.pendingColor;

    return Semantics(
      container: true,
      button: onTap != null,
      onTap: onTap,
      excludeSemantics: true,
      label: [
        item.title,
        ...details,
        labels.ofDirection(item.direction),
        if (hideAmount)
          labels.hiddenAmount
        else
          formatAmount(
            item.amountMinor,
            item.currency,
            locale: locale,
            showSign: false,
          ),
        if (item.status != TransactionStatus.completed)
          labels.ofStatus(item.status),
      ].join(', '),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              _Avatar(item: item),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      details.join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: muted,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              // Caps the amount so large text can't push the title out.
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.sizeOf(context).width * 0.45,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        amount,
                        // Keeps the sign in front in right-to-left languages.
                        textDirection: TextDirection.ltr,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          decoration: failed && !hideAmount
                              ? TextDecoration.lineThrough
                              : null,
                          color: failed
                              ? theme.colorScheme.onSurfaceVariant
                              : incoming
                              ? colors.incomingColor
                              : colors.outgoingColor,
                        ),
                      ),
                    ),
                    if (item.status != TransactionStatus.completed) ...[
                      const SizedBox(height: 2),
                      Text(
                        labels.ofStatus(item.status),
                        style: muted?.copyWith(
                          color: statusColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.item});

  final TransactionItem item;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = item.category?.color ?? scheme.primary;
    final icon = item.category?.icon;
    return Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
      ),
      child: icon != null
          ? Icon(icon, color: color, size: 22)
          : Text(
              item.title.isEmpty
                  ? '?'
                  : item.title.characters.first.toUpperCase(),
              textScaler: TextScaler.noScaling,
              style: TextStyle(color: color, fontWeight: FontWeight.w700),
            ),
    );
  }
}
