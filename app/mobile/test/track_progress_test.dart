import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/shared/widgets/track_progress.dart';

Widget _app(List<TrackLane> lanes, {bool still = false}) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: still),
        child: Center(child: SizedBox(width: 320, child: TrackProgress(lanes: lanes, child: const Text('6,240')))),
      ),
    );

TrackLane _lane(double v, [String label = 'Steps']) => TrackLane(value: v, color: Colors.orange, label: label);

List<double> _drawn(WidgetTester t) => t.state<TrackProgressState>(find.byType(TrackProgress)).drawn;

void main() {
  test('a missing goal or a broken number draws an empty lane, a beaten goal draws a full one', () {
    expect(TrackLane.of(done: 500, goal: 0, color: Colors.orange, label: 'x').value, 0);
    expect(_lane(double.nan).value, 0);
    expect(_lane(double.infinity).value, 0);
    expect(_lane(-1).value, 0);
    expect(_lane(1.7).value, 1);
    expect(TrackLane.of(done: 6000, goal: 8000, color: Colors.orange, label: 'x').value, 0.75);
  });

  testWidgets('fills once, then rests at the real value', (tester) async {
    await tester.pumpWidget(_app([_lane(0.5), _lane(0.25, 'Water')]));
    expect(_drawn(tester), [0, 0]);
    await tester.pumpAndSettle();
    expect(_drawn(tester), [0.5, 0.25]);
    expect(find.text('6,240'), findsOneWidget);
  });

  testWidgets('moves on from the old value when it changes, also when a lane is added', (tester) async {
    await tester.pumpWidget(_app([_lane(0.5)]));
    await tester.pumpAndSettle();
    await tester.pumpWidget(_app([_lane(0.8), _lane(0.1, 'Water')]));
    expect(_drawn(tester).first, 0.5);
    await tester.pumpAndSettle();
    expect(_drawn(tester), [0.8, 0.1]);
  });

  testWidgets('shows the final value at once when the phone asks for less motion', (tester) async {
    await tester.pumpWidget(_app([_lane(0.5)], still: true));
    expect(_drawn(tester), [0.5]);
  });

  testWidgets('screen readers hear each lane', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app([_lane(0.5), _lane(0.25, 'Water')], still: true));
    expect(find.bySemanticsLabel(RegExp('Steps 50%, Water 25%')), findsOneWidget);
    handle.dispose();
  });
}
