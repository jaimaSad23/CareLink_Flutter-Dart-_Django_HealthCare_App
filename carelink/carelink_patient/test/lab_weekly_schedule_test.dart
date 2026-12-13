import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/features/labs/domain/lab_slot.dart';
import '../lib/features/labs/presentation/widgets/lab_slot_picker.dart';
import '../lib/features/labs/presentation/utils/lab_formatters.dart';

void main() {
  test('weekly API does not need a dated occurrence', () {
    final slot = LabSlot.fromJson({'weekly_slot_id': 4, 'day_of_week': 1, 'start_time': '16:00:00'});
    expect(slot.dayOfWeek, 1);
    expect(labScheduleTime(slot.startTime), '4:00 PM');
    expect(labScheduleTime('00:00:00'), '12:00 AM');
    expect(labScheduleTime('12:30:00'), '12:30 PM');
  });
  testWidgets('show selected weekday times without calendar dates', (tester) async {
    int? day = 1;
    LabSlot? selected;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: StatefulBuilder(builder: (context, setState) =>
      LabWeeklyChoices(slots: const [LabSlot(4, 1, '16:00:00'), LabSlot(5, 2, '09:00:00')],
        selectedWeekday: day, selectedSlot: selected,
        onWeekdaySelected: (value) => setState(() { day = value; selected = null; }),
        onSlotSelected: (value) => setState(() => selected = value),
      )))));
    expect(find.text('4:00 PM'), findsOneWidget);
    expect(find.text('9:00 AM'), findsNothing);
    await tester.tap(find.text('Tuesday'));
    await tester.pumpAndSettle();
    expect(find.text('4:00 PM'), findsNothing);
    expect(find.text('9:00 AM'), findsOneWidget);
    await tester.tap(find.text('9:00 AM'));
    await tester.pumpAndSettle();
    expect(selected?.id, 5);
    expect(find.textContaining(RegExp(r'\d{4}-\d{2}-\d{2}')), findsNothing);
  });
}
