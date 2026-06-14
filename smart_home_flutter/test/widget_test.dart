import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smart_home_flutter/main.dart';

void main() {
  testWidgets('Smart home visualizer starts', (WidgetTester tester) async {
    await tester.pumpWidget(const SmartHomeApp());

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });
}
