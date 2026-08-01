import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kosh_vio/core/utils/app_utils.dart';

void main() {
  testWidgets('Top snack bar lays out and shows the message', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => AppUtils.showSnackBar(
                  context,
                  MsgType.error,
                  'Something went wrong. Please try again.',
                ),
                child: const Text('show'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('show'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(tester.takeException(), isNull);
    expect(
      find.text('Something went wrong. Please try again.'),
      findsOneWidget,
    );
  });
}
