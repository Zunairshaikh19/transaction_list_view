import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import 'formatting.dart';
import 'labels.dart';
import 'models.dart';

/// Opens the filter sheet. Returns null if the user dismisses it.
Future<TransactionFilter?> showTransactionFilterSheet(
  BuildContext context, {
  required TransactionFilter initial,
  List<TransactionCategory> categories = const [],
  TransactionListLabels labels = const TransactionListLabels(),
  DateTime Function() clock = DateTime.now,
}) => showModalBottomSheet<TransactionFilter>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (_) => _FilterSheet(
    initial: initial,
    categories: categories,
    labels: labels,
    today: dayOf(clock()),
  ),
);

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({
    required this.initial,
    required this.categories,
    required this.labels,
    required this.today,
  });

  final TransactionFilter initial;
  final List<TransactionCategory> categories;
  final TransactionListLabels labels;
  final DateTime today;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late TransactionDirection? _direction = widget.initial.direction;
  late final Set<TransactionStatus> _statuses = {...widget.initial.statuses};
  late final Set<String> _categoryIds = {...widget.initial.categoryIds};
  late DateTime? _from = widget.initial.from;
  late DateTime? _to = widget.initial.to;
  late final _min = TextEditingController(
    text: _show(widget.initial.minAmount),
  );
  late final _max = TextEditingController(
    text: _show(widget.initial.maxAmount),
  );

  static String _show(double? value) => value == null
      ? ''
      : value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : '$value';

  // A comma is the decimal mark on many keyboards.
  static double? _parse(TextEditingController field) {
    final value = double.tryParse(field.text.trim().replaceAll(',', '.'));
    return value == null || !value.isFinite ? null : value.abs();
  }

  bool get _amountsOutOfOrder {
    final min = _parse(_min);
    final max = _parse(_max);
    return min != null && max != null && max < min;
  }

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  void _reset() => setState(() {
    _direction = null;
    _statuses.clear();
    _categoryIds.clear();
    _from = _to = null;
    _min.clear();
    _max.clear();
  });

  void _apply() => Navigator.pop(
    context,
    TransactionFilter(
      direction: _direction,
      statuses: _statuses,
      categoryIds: _categoryIds,
      from: _from,
      to: _to,
      minAmount: _parse(_min),
      maxAmount: _parse(_max),
    ),
  );

  // Counts today, so "last 7 days" starts six days ago.
  DateTime _startOfLast(int days) => DateTime(
    widget.today.year,
    widget.today.month,
    widget.today.day - days + 1,
  );

  bool _isLast(int days) => _from == _startOfLast(days) && _to == widget.today;

  Future<void> _pickDates() async {
    final first = DateTime(widget.today.year - 10);
    final from = _from;
    final to = _to;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: first,
      lastDate: widget.today,
      initialDateRange:
          from != null &&
              to != null &&
              !from.isBefore(first) &&
              !to.isAfter(widget.today) &&
              !to.isBefore(from)
          ? DateTimeRange(start: from, end: to)
          : null,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _from = picked.start;
      _to = picked.end;
    });
  }

  @override
  Widget build(BuildContext context) {
    final labels = widget.labels;
    final locale = Localizations.localeOf(context).toString();
    final anyDates = _from == null && _to == null;
    final custom = !anyDates && ![7, 30, 90].any(_isLast);
    final format = DateFormat.yMMMd(locale);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Scrolls with the rest, to leave room for large text and
                  // the keyboard on small phones.
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          labels.filters,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      TextButton(onPressed: _reset, child: Text(labels.reset)),
                    ],
                  ),
                  _Section(labels.type, [
                    _choice(
                      labels.all,
                      _direction == null,
                      () => _direction = null,
                    ),
                    for (final value in TransactionDirection.values)
                      _choice(
                        labels.ofDirection(value),
                        _direction == value,
                        () => _direction = value,
                      ),
                  ]),
                  _Section(labels.date, [
                    _choice(labels.anyTime, anyDates, () => _from = _to = null),
                    for (final (days, label) in [
                      (7, labels.last7Days),
                      (30, labels.last30Days),
                      (90, labels.last90Days),
                    ])
                      _choice(label, _isLast(days), () {
                        _from = _startOfLast(days);
                        _to = widget.today;
                      }),
                    ChoiceChip(
                      label: Text(
                        custom
                            ? [
                                if (_from != null) format.format(_from!),
                                if (_to != null) format.format(_to!),
                              ].join(' – ')
                            : labels.customDates,
                      ),
                      selected: custom,
                      onSelected: (_) => _pickDates(),
                    ),
                  ]),
                  _Section(labels.status, [
                    for (final value in TransactionStatus.values)
                      _toggle(labels.ofStatus(value), _statuses, value),
                  ]),
                  if (widget.categories.isNotEmpty)
                    _Section(labels.category, [
                      for (final category in widget.categories)
                        _toggle(category.label, _categoryIds, category.id),
                    ]),
                  _Section(labels.amount, [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: _amountField(_min, labels.minimum)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _amountField(
                            _max,
                            labels.maximum,
                            error: _amountsOutOfOrder
                                ? labels.amountOrderError
                                : null,
                          ),
                        ),
                      ],
                    ),
                  ]),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: FilledButton(
              onPressed: _amountsOutOfOrder ? null : _apply,
              child: Text(labels.apply),
            ),
          ),
        ],
      ),
    );
  }

  Widget _choice(String label, bool selected, VoidCallback select) =>
      ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => setState(select),
      );

  Widget _toggle<T>(String label, Set<T> values, T value) => FilterChip(
    label: Text(label),
    selected: values.contains(value),
    onSelected: (on) =>
        setState(() => on ? values.add(value) : values.remove(value)),
  );

  Widget _amountField(
    TextEditingController controller,
    String label, {
    String? error,
  }) => TextField(
    controller: controller,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    onChanged: (_) => setState(() {}),
    decoration: InputDecoration(
      labelText: label,
      errorText: error,
      errorMaxLines: 2,
      border: const OutlineInputBorder(),
      isDense: true,
    ),
  );
}

class _Section extends StatelessWidget {
  const _Section(this.title, this.children);

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: children),
      ],
    ),
  );
}
