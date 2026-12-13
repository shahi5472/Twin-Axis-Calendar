import 'package:flutter/material.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import 'package:sticky_headers/sticky_headers.dart';
import 'package:twin_axis_calendar/src/calendar_event_view.dart';
import 'package:twin_axis_calendar/src/horizontal_calendar_view.dart';

/// A customizable twin calendar widget that displays a horizontal date selector
/// and a vertical list of events for the selected date.
///
/// The [TwinCalendarMain] widget is designed to be flexible and allows for
/// extensive customization of its appearance and behavior.
class TwinCalendarMain<T> extends StatefulWidget {
  const TwinCalendarMain({
    super.key,
    required this.items,
    required this.onEventBuilder,
    required this.horizontalCalendarItemBuilder,
    this.onEmptyBuilder,
    this.selectedDate,
    this.stickyHeaderBuilder,
    this.daysInPast = 365,
    this.daysInFuture = 365,
    this.horizontalScrollAlignment = 0.4,
    this.calendarItemHeight = 95,
    this.scrollDuration = const Duration(milliseconds: 350),
    this.scrollCurve = Curves.ease,
    this.disableOnCalendarTap = false,
  });

  /// The initially selected date. If not provided, the current date is used.
  final DateTime? selectedDate;

  /// A builder function for creating a sticky header for each date in the vertical event list.
  final Widget Function(DateTime date)? stickyHeaderBuilder;

  /// A function that returns a list of items (events) for a given date.
  final List<T> Function(DateTime date) items;

  /// A builder function for creating a widget to display when there are no events for a selected date.
  final Widget Function()? onEmptyBuilder;

  /// A builder function for creating a widget for each event in the vertical list.
  final Widget Function(DateTime date, T item) onEventBuilder;

  /// A builder function for creating the items in the horizontal date selector.
  /// It provides the `BuildContext`, the `date`, and a boolean `isSelected`.
  final Widget Function(BuildContext context, DateTime date, bool isSelected) horizontalCalendarItemBuilder;

  /// The number of days to show in the past from the initial date.
  final int daysInPast;

  /// The number of days to show in the future from the initial date.
  final int daysInFuture;

  /// The alignment of the selected date in the horizontal calendar view.
  /// 0.0 is the left, 0.5 is the center, 1.0 is the right.
  final double horizontalScrollAlignment;

  /// The height of horizontal calendar view.
  final double calendarItemHeight;

  /// The duration of the scroll animation when a date is selected.
  final Duration scrollDuration;

  /// The curve of the scroll animation when a date is selected.
  final Curve scrollCurve;

  /// Determines whether tapping on a horizontal calendar item is enabled.
  ///
  /// If set to `true`, taps on calendar items will be disabled.
  /// If set to `false`, users can interact with and select calendar items.
  final bool disableOnCalendarTap;

  @override
  State<TwinCalendarMain<T>> createState() => _TwinCalendarMainState<T>();
}

class _TwinCalendarMainState<T> extends State<TwinCalendarMain<T>> with AutomaticKeepAliveClientMixin {
  // ### CONTROLLERS ###
  final ItemScrollController _horizontalScrollController = ItemScrollController();
  final ItemScrollController _verticalScrollController = ItemScrollController();
  final ItemPositionsListener _verticalItemPositionsListener = ItemPositionsListener.create();

  // ### STATE ###
  // Selection lives in a notifier so a change only rebuilds the visible
  // horizontal items, not both lists (and every event widget).
  late final ValueNotifier<DateTime> _selectedDate;
  late final List<DateTime> _dateList;
  late final DateTime _startDate;
  late final int _initialDateIndex;

  bool _isProgrammaticScroll = false;
  int _scrollGeneration = 0;

  @override
  void initState() {
    super.initState();
    _initializeDates();
    _verticalItemPositionsListener.itemPositions.addListener(_onVerticalScroll);
  }

  @override
  void didUpdateWidget(covariant TwinCalendarMain<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    final selectedDate = widget.selectedDate;
    if (selectedDate == null || selectedDate == oldWidget.selectedDate) return;

    final dateOnly = _dateOnly(selectedDate);
    if (dateOnly == _selectedDate.value) return;

    final index = _indexOf(dateOnly);
    if (index == null) return;

    _selectedDate.value = dateOnly;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _scrollToIndex(index);
    });
  }

  static DateTime _dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

  void _initializeDates() {
    final initialDate = _dateOnly(widget.selectedDate ?? DateTime.now());
    // Calendar-day arithmetic (day +/- n) is normalised by DateTime and is
    // DST-safe, unlike adding 24h Durations to a local time.
    _startDate = DateTime(initialDate.year, initialDate.month, initialDate.day - widget.daysInPast);
    _dateList = List.generate(
      widget.daysInPast + widget.daysInFuture + 1,
      (i) => DateTime(_startDate.year, _startDate.month, _startDate.day + i),
      growable: false,
    );
    _initialDateIndex = widget.daysInPast;
    _selectedDate = ValueNotifier(initialDate);
  }

  /// O(1) date -> index lookup. UTC avoids DST-shortened/lengthened days.
  int? _indexOf(DateTime dateOnly) {
    final start = DateTime.utc(_startDate.year, _startDate.month, _startDate.day);
    final index = DateTime.utc(dateOnly.year, dateOnly.month, dateOnly.day).difference(start).inDays;
    return index >= 0 && index < _dateList.length ? index : null;
  }

  @override
  void dispose() {
    _verticalItemPositionsListener.itemPositions.removeListener(_onVerticalScroll);
    _selectedDate.dispose();
    super.dispose();
  }

  Future<void> _scrollToIndex(int index) async {
    if (!_horizontalScrollController.isAttached || !_verticalScrollController.isAttached) return;

    // Each call takes a new generation so an earlier, interrupted animation
    // cannot re-enable vertical scroll tracking while a newer one is running.
    final generation = ++_scrollGeneration;
    _isProgrammaticScroll = true;
    try {
      await Future.wait([
        _horizontalScrollController.scrollTo(
          index: index,
          duration: widget.scrollDuration,
          curve: widget.scrollCurve,
          alignment: widget.horizontalScrollAlignment,
        ),
        _verticalScrollController.scrollTo(
          index: index,
          duration: widget.scrollDuration,
          curve: widget.scrollCurve,
        ),
      ]);
    } finally {
      if (mounted && generation == _scrollGeneration) {
        _isProgrammaticScroll = false;
      }
    }
  }

  void _onDateTapped(int index) {
    if (_dateList[index] == _selectedDate.value) return;
    _selectedDate.value = _dateList[index];
    _scrollToIndex(index);
  }

  void _onVerticalScroll() {
    if (_isProgrammaticScroll) return;

    final positions = _verticalItemPositionsListener.itemPositions.value;
    if (positions.isEmpty) return;

    // The top item is the last one whose leading edge is near/above the top.
    // Fall back to the first visible item if none qualifies.
    ItemPosition? top;
    ItemPosition? first;
    for (final position in positions) {
      if (position.itemLeadingEdge < 0.1 && (top == null || position.itemLeadingEdge > top.itemLeadingEdge)) {
        top = position;
      }
      if (first == null || position.itemLeadingEdge < first.itemLeadingEdge) {
        first = position;
      }
    }
    final index = (top ?? first!).index;

    final newDate = _dateList[index];
    if (_selectedDate.value == newDate) return;
    _selectedDate.value = newDate;
    if (_horizontalScrollController.isAttached) {
      _horizontalScrollController.scrollTo(
        index: index,
        duration: const Duration(milliseconds: 500),
        curve: Curves.ease,
        alignment: widget.horizontalScrollAlignment,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Column(
      children: [
        HorizontalCalendarView(
          calendarItemHeight: widget.calendarItemHeight,
          itemCount: _dateList.length,
          initialScrollIndex: _initialDateIndex,
          initialAlignment: widget.horizontalScrollAlignment,
          itemScrollController: _horizontalScrollController,
          itemBuilder: (context, index) {
            final date = _dateList[index];
            return ValueListenableBuilder<DateTime>(
              valueListenable: _selectedDate,
              builder: (context, selectedDate, _) => InkWell(
                onTap: widget.disableOnCalendarTap ? null : () => _onDateTapped(index),
                child: widget.horizontalCalendarItemBuilder(context, date, date == selectedDate),
              ),
            );
          },
        ),
        CalendarEventView(
          itemCount: _dateList.length,
          initialScrollIndex: _initialDateIndex,
          itemScrollController: _verticalScrollController,
          itemPositionsListener: _verticalItemPositionsListener,
          itemBuilder: (context, index) {
            final date = _dateList[index];
            final events = widget.items(date);

            return StickyHeader(
              header: widget.stickyHeaderBuilder?.call(date) ?? const SizedBox(),
              content: events.isEmpty
                  ? widget.onEmptyBuilder?.call() ?? const Center(child: Text('No events'))
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [for (final event in events) widget.onEventBuilder(date, event)],
                    ),
            );
          },
        ),
      ],
    );
  }

  @override
  bool get wantKeepAlive => true;
}
