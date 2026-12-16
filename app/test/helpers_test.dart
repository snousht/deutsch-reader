// Checks the shared helpers in test/helpers/ themselves.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/helpers.dart';

void main() {
  testWidgets('pumpScreen applies the phone size, text scale and prefs', (tester) async {
    late double scaled;
    late Size size;
    final learner = await pumpScreen(
      tester,
      Builder(builder: (context) {
        scaled = MediaQuery.textScalerOf(context).scale(10);
        size = MediaQuery.sizeOf(context);
        return const Text('hello');
      }),
      prefs: {'onboarded': true, 'level': 2},
      textScale: largeText,
      size: phoneSmall,
    );
    expect(find.text('hello'), findsOneWidget);
    expect(scaled, 20);
    expect(size, phoneSmall);
    expect(learner.onboarded, isTrue);
  });

  testWidgets('tapVisible scrolls to a button built below the fold', (tester) async {
    var taps = 0;
    await pumpScreen(
      tester,
      Scaffold(
        body: SingleChildScrollView(
          child: Column(children: [
            const SizedBox(height: 2000),
            ElevatedButton(onPressed: () => taps++, child: const Text('far down')),
          ]),
        ),
      ),
    );
    expect(find.text('far down').hitTestable(), findsNothing);
    await tapVisible(tester, find.text('far down'));
    expect(taps, 1);
  });

  testWidgets('tapVisible scrolls a lazy list until the item is built', (tester) async {
    var tapped = -1;
    await pumpScreen(
      tester,
      Scaffold(
        body: ListView.builder(
          itemCount: 100,
          itemBuilder: (_, i) => ListTile(title: Text('item $i'), onTap: () => tapped = i),
        ),
      ),
    );
    expect(find.text('item 60'), findsNothing);
    await tapVisible(tester, find.text('item 60'));
    expect(tapped, 60);
  });

  testWidgets('expectNoOverflow passes for a layout that wraps at large text', (tester) async {
    await pumpScreen(
      tester,
      const Scaffold(body: Text('Ein langer Satz, der bei großer Schrift umbrechen muss. A long sentence that must wrap.')),
      textScale: largeText,
      size: phoneSmall,
    );
    expectNoOverflow(tester);
  });

  testWidgets('expectNoOverflow catches a Row that overflows at large text', (tester) async {
    await pumpScreen(
      tester,
      const Scaffold(body: Row(children: [Text('Diese Zeile kann nicht umbrechen · This row cannot wrap at all')])),
      textScale: largeText,
      size: phoneSmall,
    );
    expect(() => expectNoOverflow(tester), throwsA(anything));
  });
}
