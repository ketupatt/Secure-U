import 'package:flutter_test/flutter_test.dart';
import 'package:secured_u/main.dart';

void main() {
  testWidgets('Missing configuration screen displays correctly',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MissingConfigApp());

    expect(
      find.textContaining('SecuredU is not configured.'),
      findsOneWidget,
    );

    expect(
      find.textContaining('env.json'),
      findsOneWidget,
    );
  });
}