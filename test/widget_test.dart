import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lab2/main.dart';

void main() {
  testWidgets('shows empty state on launch', (tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    expect(find.text('Мои товары'), findsOneWidget);
    expect(find.text('Список товаров пуст'), findsOneWidget);
    expect(find.text('Добавить'), findsOneWidget);
  });
}
