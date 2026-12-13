import 'package:flutter/widgets.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';

class HorizontalCalendarView extends StatelessWidget {
  const HorizontalCalendarView({
    super.key,
    required this.calendarItemHeight,
    required this.itemCount,
    required this.initialScrollIndex,
    required this.itemScrollController,
    required this.itemBuilder,
    this.initialAlignment = 0,
  });

  final double calendarItemHeight;
  final int itemCount;
  final int initialScrollIndex;
  final double initialAlignment;
  final ItemScrollController itemScrollController;
  final Widget Function(BuildContext, int) itemBuilder;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: calendarItemHeight,
      child: ScrollablePositionedList.separated(
        itemCount: itemCount,
        initialScrollIndex: initialScrollIndex,
        initialAlignment: initialAlignment,
        scrollDirection: Axis.horizontal,
        itemScrollController: itemScrollController,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemBuilder: itemBuilder,
      ),
    );
  }
}
