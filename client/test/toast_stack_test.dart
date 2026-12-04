import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pckaiser/widgets/toast_stack.dart';

void main() {
  testWidgets('stacks notices, dedupes, caps and auto-dismisses', (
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
    expect(find.text('b'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);

    // Same message again: still one entry.
    showGameToast(ctx, 'a');
    await tester.pump();
    expect(find.text('a'), findsOneWidget);

    // Oldest drops once more than maxVisible are shown.
    for (final m in ['c', 'd', 'e']) {
      showGameToast(ctx, m);
    }
    await tester.pump();
    expect(find.text('b'), findsNothing);
    expect(find.text('e'), findsOneWidget);

    // Tap closes one.
    await tester.tap(find.text('e'));
    await tester.pump();
    expect(find.text('e'), findsNothing);

    await tester.pump(ToastStack.duration);
    expect(find.text('a'), findsNothing);
    expect(find.text('d'), findsNothing);
  });
}
