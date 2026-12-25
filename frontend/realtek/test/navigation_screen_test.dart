import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:realtek/ui/main/navigation_screen.dart';
import 'package:realtek/data/providers/badge_provider.dart';

class FakeBadgeNotifier extends BadgeNotifier {
  @override
  BadgeCounts build() => const BadgeCounts(leads: 0, watchlist: 0);

  @override
  Future<void> clearLeads() async {}
  @override
  Future<void> clearWatchlist() async {}
  @override
  Future<void> refresh() async {}
}

void main() {
  Widget buildTestableWidget({int initialIndex = 0, List<Widget>? screens}) {
    return ProviderScope(
      overrides: [
        badgeProvider.overrideWith(() => FakeBadgeNotifier()),
      ],
      child: MaterialApp(
        home: NavigationScreen(
          initialIndex: initialIndex,
          screens: screens ?? [
            const Text('Card 0'),
            const Text('Card 1'),
            const Text('Card 2'),
            const Text('Card 3'),
            const Text('Card 4'),
          ],
        ),
      ),
    );
  }

  testWidgets('NavigationScreen switches tabs and shows current screen', (WidgetTester tester) async {
    await tester.pumpWidget(buildTestableWidget());
    await tester.pumpAndSettle();

    expect(find.text('Card 0'), findsOneWidget);
    expect(find.text('Card 1'), findsNothing);

    // Tap on the second nav item (index 1: My Listings)
    await tester.tap(find.text('My Listings'));
    await tester.pumpAndSettle();

    expect(find.text('Card 0'), findsNothing);
    expect(find.text('Card 1'), findsOneWidget);
  });

  testWidgets('Pressing back on a tab other than Home redirects to Home', (WidgetTester tester) async {
    await tester.pumpWidget(buildTestableWidget(initialIndex: 1));
    await tester.pumpAndSettle();

    expect(find.text('Card 1'), findsOneWidget);

    // Simulate system back button
    final dynamic widgetsAppState = tester.state(find.byType(WidgetsApp));
    final bool handled = await widgetsAppState.didPopRoute();

    // The pop should be handled (intercepted), returning true in the didPopRoute context
    // and setting index back to 0.
    expect(handled, isTrue);
    await tester.pumpAndSettle();

    expect(find.text('Card 0'), findsOneWidget);
    expect(find.text('Card 1'), findsNothing);
  });

  testWidgets('Pressing back on Home tab exits/pops the screen', (WidgetTester tester) async {
    await tester.pumpWidget(buildTestableWidget(initialIndex: 0));
    await tester.pumpAndSettle();

    expect(find.text('Card 0'), findsOneWidget);

    // Simulate system back button
    final dynamic widgetsAppState = tester.state(find.byType(WidgetsApp));
    final bool handled = await widgetsAppState.didPopRoute();

    // Since we are on Home tab (index 0), it should allow the pop.
    // In didPopRoute, returning false means the pop was allowed to go to the system.
    expect(handled, isFalse);
  });
}
