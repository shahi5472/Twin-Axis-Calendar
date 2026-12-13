import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twin_axis_calendar/twin_axis_calendar.dart';

void main() {
  final initialDate = DateTime(2025, 6, 15);

  Widget buildCalendar({
    DateTime? selectedDate,
    List<String> Function(DateTime date)? items,
    void Function(DateTime date)? onItemsRequested,
  }) {
    return MaterialApp(
      home: Scaffold(
        body: TwinCalendarMain<String>(
          selectedDate: selectedDate ?? initialDate,
          daysInPast: 30,
          daysInFuture: 30,
          items: (date) {
            onItemsRequested?.call(date);
            return items?.call(date) ?? ['Event ${date.day}/${date.month}'];
          },
          onEventBuilder: (date, item) => SizedBox(height: 200, child: Text(item)),
          stickyHeaderBuilder: (date) => Text('Header ${date.day}/${date.month}'),
          horizontalCalendarItemBuilder: (context, date, isSelected) => SizedBox(
            width: 60,
            child: Text(isSelected ? 'sel-${date.day}/${date.month}' : 'day-${date.day}/${date.month}'),
          ),
        ),
      ),
    );
  }

  testWidgets('starts on the initial date', (tester) async {
    await tester.pumpWidget(buildCalendar());
    await tester.pumpAndSettle();

    expect(find.text('sel-15/6'), findsOneWidget);
    expect(find.text('Event 15/6'), findsOneWidget);
  });

  testWidgets('tapping a date selects it and scrolls the event list', (tester) async {
    await tester.pumpWidget(buildCalendar());
    await tester.pumpAndSettle();

    await tester.tap(find.text('day-16/6'));
    await tester.pumpAndSettle();

    expect(find.text('sel-16/6'), findsOneWidget);
    expect(find.text('day-15/6'), findsOneWidget);
    expect(find.text('Header 16/6'), findsWidgets);
  });

  testWidgets('selection changes do not rebuild event items', (tester) async {
    var itemsCalls = 0;
    await tester.pumpWidget(buildCalendar(onItemsRequested: (_) => itemsCalls++));
    await tester.pumpAndSettle();

    itemsCalls = 0;
    await tester.tap(find.text('day-16/6'));
    await tester.pump();

    expect(itemsCalls, 0);
  });

  testWidgets('shows the empty builder fallback', (tester) async {
    await tester.pumpWidget(buildCalendar(items: (_) => const []));
    await tester.pumpAndSettle();

    expect(find.text('No events'), findsWidgets);
  });

  testWidgets('updating selectedDate scrolls to that date', (tester) async {
    await tester.pumpWidget(buildCalendar());
    await tester.pumpAndSettle();

    await tester.pumpWidget(buildCalendar(selectedDate: DateTime(2025, 6, 20)));
    await tester.pumpAndSettle();

    expect(find.text('sel-20/6'), findsOneWidget);
    expect(find.text('Event 20/6'), findsOneWidget);
  });

  testWidgets('date range spans DST transitions without gaps or duplicates', (tester) async {
    final seen = <DateTime>{};
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TwinCalendarMain<String>(
            selectedDate: DateTime(2025, 11, 2, 0, 30),
            daysInPast: 2,
            daysInFuture: 2,
            items: (date) => const [],
            onEventBuilder: (date, item) => const SizedBox(),
            horizontalCalendarItemBuilder: (context, date, isSelected) {
              seen.add(date);
              return SizedBox(width: 10, child: Text('${date.day}'));
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(seen, {DateTime(2025, 10, 31), for (var d = 1; d <= 4; d++) DateTime(2025, 11, d)});
  });
}
