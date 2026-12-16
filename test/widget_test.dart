import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jump_and_learn/core/widgets/role_loading_screen.dart';

void main() {
  testWidgets('RoleLoadingScreen renders loading indicator', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: RoleLoadingScreen()),
      ),
    );

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });
}