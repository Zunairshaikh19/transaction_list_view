import 'dart:async';

import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import 'controller.dart';
import 'filter_sheet.dart';
import 'formatting.dart';
import 'grouping.dart';
import 'labels.dart';
import 'models.dart';
import 'skeleton.dart';
import 'theme.dart';
import 'tile.dart';

/// A searchable, filterable transaction history that loads as it scrolls.
///
/// It fills the space it's given, so put it in a `Scaffold` body or an
/// `Expanded`, not straight inside another scroll view.
class TransactionListView extends StatefulWidget {
  const TransactionListView({
    super.key,
    required this.controller,
    this.onTap,
    this.categories = const [],
    this.showSearch = true,
    this.showFilters = true,
    this.showDayTotals = true,
    this.hideAmounts = false,
    this.labels = const TransactionListLabels(),
    this.loadMoreThreshold = 400,
    this.scrollController,
    this.itemBuilder,
    this.dayHeaderBuilder,
    this.emptyBuilder,
    this.errorBuilder,
    this.loadingBuilder,
    this.clock = DateTime.now,
  });

  final TransactionListController controller;
  final ValueChanged<TransactionItem>? onTap;

  /// Offered in the filter sheet. Leave empty to hide that section.
  final List<TransactionCategory> categories;

  final bool showSearch;
  final bool showFilters;

  /// Shows each day's net total in its header.
  ///
  /// The oldest loaded day has no total until the next page arrives, since
  /// more of that day may still be on the way.
  final bool showDayTotals;

  /// Replaces every amount with dots, for a "hide balance" switch.
  final bool hideAmounts;

  final TransactionListLabels labels;

  /// How far from the end, in pixels, to start loading the next page.
  final double loadMoreThreshold;

  final ScrollController? scrollController;

  /// Replaces the row. [TransactionTile] is there if you only want to wrap it.
  final Widget Function(BuildContext context, TransactionItem item)?
  itemBuilder;

  final Widget Function(BuildContext context, TransactionDayGroup group)?
  dayHeaderBuilder;

  /// Replaces both empty states. `controller.isNarrowed` tells them apart.
  final WidgetBuilder? emptyBuilder;

  /// Replaces the full-screen error, shown when the first page fails.
  final Widget Function(BuildContext context, Object error)? errorBuilder;

  final WidgetBuilder? loadingBuilder;

  /// Decides what counts as today. Override it in tests.
  final DateTime Function() clock;

  @override
  State<TransactionListView> createState() => _TransactionListViewState();
}

class _TransactionListViewState extends State<TransactionListView> {
  final _searchField = TextEditingController();
  ScrollController? _ownScroll;
  String _lastSearch = '';

  ScrollController get _scroll =>
      widget.scrollController ?? (_ownScroll ??= ScrollController());

  @override
  void initState() {
    super.initState();
    _attach();
  }

  @override
  void didUpdateWidget(TransactionListView old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_onChange);
      _attach();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChange);
    _searchField.dispose();
    _ownScroll?.dispose();
    super.dispose();
  }

  void _attach() {
    _searchField.text = _lastSearch = widget.controller.search;
    widget.controller.addListener(_onChange);
    _checkEndAfterFrame();
    // Starting notifies listeners, which isn't allowed while building.
    scheduleMicrotask(() {
      if (mounted) unawaited(widget.controller.start());
    });
  }

  void _onChange() {
    // Follow a search the app cleared itself, but never interrupt typing.
    final search = widget.controller.search;
    if (search != _lastSearch) {
      _lastSearch = search;
      if (_searchField.text.trim() != search) _searchField.text = search;
    }
    setState(() {});
    // A short page may not fill the screen, and then nobody can scroll.
    _checkEndAfterFrame();
  }

  void _checkEndAfterFrame() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _loadMoreIfNear(_scroll.position);
    });
  }

  void _loadMoreIfNear(ScrollMetrics metrics) {
    if (metrics.hasContentDimensions &&
        metrics.extentAfter < widget.loadMoreThreshold) {
      unawaited(widget.controller.loadMore());
    }
  }

  Future<void> _openFilters() async {
    final controller = widget.controller;
    final filter = await showTransactionFilterSheet(
      context,
      initial: controller.filter,
      categories: widget.categories,
      labels: widget.labels,
      clock: widget.clock,
    );
    if (filter != null && mounted) controller.setFilter(filter);
  }

  void _clearAll() {
    _searchField.clear();
    widget.controller.clearSearchAndFilter();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (widget.showSearch || widget.showFilters) _toolbar(context),
      if (widget.showFilters) _directionChips(),
      Expanded(child: _body(context)),
    ],
  );

  Widget _toolbar(BuildContext context) {
    final labels = widget.labels;
    final scheme = Theme.of(context).colorScheme;
    final count = widget.controller.filter.activeCount;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 8, 4),
      child: Row(
        children: [
          Expanded(
            child: !widget.showSearch
                ? const SizedBox.shrink()
                : ValueListenableBuilder(
                    valueListenable: _searchField,
                    builder: (context, value, _) => TextField(
                      controller: _searchField,
                      onChanged: widget.controller.setSearch,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: labels.searchHint,
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: value.text.isEmpty
                            ? null
                            : IconButton(
                                tooltip: labels.clearSearch,
                                icon: const Icon(Icons.close),
                                onPressed: () {
                                  _searchField.clear();
                                  widget.controller.setSearch('');
                                },
                              ),
                        filled: true,
                        fillColor: scheme.surfaceContainerHigh,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
          ),
          if (widget.showFilters)
            IconButton(
              tooltip: count == 0
                  ? labels.filters
                  : '${labels.filters} ($count)',
              onPressed: _openFilters,
              icon: Badge(
                isLabelVisible: count > 0,
                label: Text('$count'),
                backgroundColor: scheme.primary,
                textColor: scheme.onPrimary,
                child: const Icon(Icons.tune),
              ),
            ),
        ],
      ),
    );
  }

  Widget _directionChips() {
    final controller = widget.controller;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        spacing: 8,
        children: [
          for (final direction in [null, ...TransactionDirection.values])
            ChoiceChip(
              showCheckmark: false,
              label: Text(
                direction == null
                    ? widget.labels.all
                    : widget.labels.ofDirection(direction),
              ),
              selected: controller.filter.direction == direction,
              onSelected: (_) => controller.setFilter(
                controller.filter.withDirection(direction),
              ),
            ),
        ],
      ),
    );
  }

  Widget _body(BuildContext context) {
    final controller = widget.controller;
    final labels = widget.labels;
    final phase = controller.phase;

    if (controller.isEmpty) {
      if (phase == TransactionListPhase.failed) {
        return widget.errorBuilder?.call(context, controller.error!) ??
            _Message(
              icon: Icons.cloud_off_outlined,
              title: labels.errorTitle,
              message: labels.errorMessage,
              action: labels.retry,
              onAction: controller.retry,
            );
      }
      if (phase != TransactionListPhase.ready) {
        return widget.loadingBuilder?.call(context) ??
            TransactionListSkeleton(semanticLabel: labels.loading);
      }
    }

    return RefreshIndicator(
      onRefresh: controller.refresh,
      child: NotificationListener<ScrollUpdateNotification>(
        onNotification: (notification) {
          if (notification.depth == 0) _loadMoreIfNear(notification.metrics);
          return false;
        },
        child: CustomScrollView(
          controller: _scroll,
          // Lets a short list be pulled to refresh too.
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            if (controller.isEmpty)
              SliverFillRemaining(hasScrollBody: false, child: _empty(context))
            else ...[
              if (phase == TransactionListPhase.failed &&
                  !controller.failedLoadingMore)
                SliverToBoxAdapter(
                  child: _RetryRow(
                    message: labels.refreshError,
                    action: labels.retry,
                    onRetry: controller.retry,
                  ),
                ),
              for (final group in controller.groups)
                SliverMainAxisGroup(
                  key: ValueKey(group.day),
                  slivers: [
                    PinnedHeaderSliver(child: _dayHeader(context, group)),
                    SliverList.builder(
                      itemCount: group.items.length,
                      itemBuilder: (context, index) =>
                          _row(context, group.items[index]),
                    ),
                  ],
                ),
              SliverToBoxAdapter(child: _footer(context)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, TransactionItem item) =>
      widget.itemBuilder?.call(context, item) ??
      TransactionTile(
        key: ValueKey(item.id),
        item: item,
        labels: widget.labels,
        hideAmount: widget.hideAmounts,
        onTap: widget.onTap == null ? null : () => widget.onTap!(item),
      );

  Widget _dayHeader(BuildContext context, TransactionDayGroup group) {
    final custom = widget.dayHeaderBuilder;
    if (custom != null) return custom(context, group);

    final controller = widget.controller;
    final partial = controller.hasMore && group == controller.groups.last;
    final locale = Localizations.localeOf(context).toString();
    final theme = Theme.of(context);
    final style = theme.textTheme.labelLarge?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return ColoredBox(
      color: TransactionListTheme.of(context).headerColor!,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          spacing: 12,
          children: [
            Flexible(
              child: Semantics(
                header: true,
                child: Text(_dayName(group.day, locale), style: style),
              ),
            ),
            if (widget.showDayTotals && !widget.hideAmounts && !partial)
              Flexible(
                child: Text(
                  group.totals.entries
                      .map((e) => formatAmount(e.value, e.key, locale: locale))
                      .join(' · '),
                  textDirection: TextDirection.ltr,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: style?.copyWith(
                    fontWeight: FontWeight.w400,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _dayName(DateTime day, String locale) {
    final today = dayOf(widget.clock());
    if (day == today) return widget.labels.today;
    // Not minus 24 hours: days are 23 or 25 hours long when clocks change.
    if (day == DateTime(today.year, today.month, today.day - 1)) {
      return widget.labels.yesterday;
    }
    return day.year == today.year
        ? DateFormat.MMMEd(locale).format(day)
        : DateFormat.yMMMEd(locale).format(day);
  }

  Widget _empty(BuildContext context) {
    final custom = widget.emptyBuilder;
    if (custom != null) return custom(context);
    final labels = widget.labels;
    return widget.controller.isNarrowed
        ? _Message(
            icon: Icons.search_off,
            title: labels.noResultsTitle,
            message: labels.noResultsMessage,
            action: labels.clearAll,
            onAction: _clearAll,
          )
        : _Message(
            icon: Icons.receipt_long_outlined,
            title: labels.emptyTitle,
            message: labels.emptyMessage,
          );
  }

  Widget _footer(BuildContext context) {
    final controller = widget.controller;
    final labels = widget.labels;
    if (controller.failedLoadingMore) {
      return _RetryRow(
        message: labels.loadMoreError,
        action: labels.retry,
        onRetry: controller.retry,
      );
    }
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: SizedBox(
        height: 72,
        child: Center(
          child: controller.hasMore
              ? const SizedBox.square(
                  dimension: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                )
              : Text(
                  labels.end,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
        ),
      ),
    );
  }
}

class _RetryRow extends StatelessWidget {
  const _RetryRow({
    required this.message,
    required this.action,
    required this.onRetry,
  });

  final String message;
  final String action;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    child: Row(
      children: [
        Icon(Icons.error_outline, color: Theme.of(context).colorScheme.error),
        const SizedBox(width: 12),
        Expanded(child: Text(message)),
        TextButton(onPressed: onRetry, child: Text(action)),
      ],
    ),
  );
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    required this.message,
    this.action,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (action != null) ...[
              const SizedBox(height: 20),
              FilledButton.tonal(onPressed: onAction, child: Text(action!)),
            ],
          ],
        ),
      ),
    );
  }
}
