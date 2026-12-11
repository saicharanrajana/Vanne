import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vanne/app/router/shell_navigation.dart';
import 'package:vanne/app/theme/app_theme.dart';

/// The shell toolbar's resting place must depend on the system bar inset
/// alone, never on the keyboard. A toolbar rebuilt while the IME is up
/// (underneath the Search route, as the keyboard closes on return) used to
/// keep the keyboard-aware zero bottom inset and sit one inset too low for
/// the rest of the session.
void main() {
  testWidgets('keyboard insets do not move the shell toolbar', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    tester.view.viewPadding = const FakeViewPadding(bottom: 24);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(brightness: Brightness.light),
        home: Align(
          alignment: Alignment.bottomCenter,
          child: ShellNavigationToolbar(
            activeIndex: 0,
            onDestinationSelected: (_) {},
          ),
        ),
      ),
    );
    await tester.pump();

    final discover = find.byKey(const ValueKey('nav-discover'));
    double toolbarBottom() => tester.getRect(discover).bottom;
    final resting = toolbarBottom();
    expect(
      tester.view.physicalSize.height - resting,
      closeTo(
        24 +
            ShellNavigationToolbar.screenOffset +
            ShellNavigationToolbar.fabDrop +
            (ShellNavigationToolbar.barExtent -
                    ShellNavigationToolbar.contentExtent) /
                2,
        0.5,
      ),
      reason: 'resting bar clears the system inset exactly once',
    );

    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pump();
    expect(
      toolbarBottom(),
      closeTo(resting, 0.5),
      reason: 'a showing keyboard must not move the bar',
    );

    tester.view.viewInsets = const FakeViewPadding(bottom: 0);
    await tester.pump();
    expect(
      toolbarBottom(),
      closeTo(resting, 0.5),
      reason: 'the keyboard closing must not move the bar either',
    );
  });
}
