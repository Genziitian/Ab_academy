import 'package:flutter_test/flutter_test.dart';
import 'package:study_app/data/api.dart';
import 'package:study_app/main.dart';

void main() {
  testWidgets('builds without a backend and explains the config', (tester) async {
    await tester.pumpWidget(const StudyApp());
    expect(find.textContaining('app_config.json'), findsOneWidget);
  });

  test('Play account id is a fixed 64-char hash, never the raw user id', () {
    const id = '0f8fad5b-d9cb-469f-a165-70867728950e';
    final hash = Api.accountHash(id);
    expect(hash, hasLength(64));
    expect(hash, isNot(contains(id)));
    expect(Api.accountHash(id), hash);
  });
}
