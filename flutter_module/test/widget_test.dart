import 'package:flutter_test/flutter_test.dart';
import 'package:scene_flutter_module/app/theme/scene_tokens.dart';
import 'package:scene_flutter_module/main.dart';

void main() {
  testWidgets('Phase 0 SCENE shell renders with expected copy and bg',
      (tester) async {
    await tester.pumpWidget(const SceneApp());

    expect(find.text('SCENE'), findsOneWidget);
    expect(find.text('PHASE 0 · SHELL'), findsOneWidget);
    expect(find.text('Ready for Phase 1 Bridge'), findsOneWidget);
    expect(SceneColors.bg.toARGB32(), 0xFF14100C);
  });
}
