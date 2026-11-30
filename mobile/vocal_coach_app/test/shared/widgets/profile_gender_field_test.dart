import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vocal_coach_app/shared/models/user_models.dart';
import 'package:vocal_coach_app/shared/widgets/profile_gender_field.dart';

void main() {
  testWidgets('legacy profiles can edit gender using only Male and Female',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ProfileGenderField(
          value: ProfileGender.nonBinary,
          onChanged: (_) {},
        ),
      ),
    ));
    await tester.tap(find.text('Gender (optional)'));
    await tester.pumpAndSettle();
    expect(find.text('Male'), findsOneWidget);
    expect(find.text('Female'), findsOneWidget);
    expect(find.text('Non-binary'), findsNothing);
    expect(find.text('Prefer not to say'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
