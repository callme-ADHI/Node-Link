// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:node_link_2/main.dart';

void main() {
  testWidgets('NodeLink app smoke test', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const NodeLinkApp());

    // Wait for splash screen animations to complete
    await tester.pumpAndSettle(const Duration(seconds: 4));

    // Verify that we navigate to login screen
    expect(find.text('NodeLink 2'), findsOneWidget);

    // You can add more specific tests based on your login screen content
    // For example, if your login screen has role selection buttons:
    // expect(find.text('Admin'), findsOneWidget);
    // expect(find.text('Client'), findsOneWidget);
  });

  // Additional test for splash screen
  testWidgets('Splash screen displays correctly', (WidgetTester tester) async {
    await tester.pumpWidget(const NodeLinkApp());

    // Verify splash screen elements are present initially
    expect(find.text('NodeLink 2'), findsOneWidget);
    expect(find.text('Premium LAN Communication'), findsOneWidget);
    expect(find.byIcon(Icons.hub_outlined), findsOneWidget);
  });
}
