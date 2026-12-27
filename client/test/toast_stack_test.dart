import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pckaiser/widgets/toast_stack.dart';

void main() {
  testWidgets('shows one notice at a time, queues, dedupes, dismisses', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Stack(
            children: [Positioned(left: 8, bottom: 8, child: ToastStack())],
          ),
        ),
      ),
    );
    final ctx = tester.element(find.byType(ToastStack));

    showGameToast(ctx, 'a');
    showGameToast(ctx, 'b');
    await tester.pump();
    expect(find.text('a'), findsOneWidget);
    expect(find.text('b'), findsNothing, reason: 'waits behind "a"');
    expect(find.byType(SnackBar), findsNothing);

    // Same message again: no second entry.
    showGameToast(ctx, 'a');
    showGameToast(ctx, 'b');
    await tester.pump();
    expect(find.text('a'), findsOneWidget);

    // Tap closes the visible one and the next follows.
    await tester.tap(find.text('a'));
    await tester.pump();
    expect(find.text('a'), findsNothing);
    expect(find.text('b'), findsOneWidget);

    // The queue keeps only the newest few.
    for (final m in ['c', 'd', 'e', 'f']) {
      showGameToast(ctx, m);
    }
    await tester.pump(ToastStack.duration);
    expect(find.text('b'), findsNothing);
    expect(find.text('c'), findsNothing, reason: 'dropped from the queue');
    expect(find.text('d'), findsOneWidget);

    await tester.pump(ToastStack.duration);
    await tester.pump(ToastStack.duration);
    await tester.pump(ToastStack.duration);
    expect(find.text('f'), findsNothing);
  });
}
