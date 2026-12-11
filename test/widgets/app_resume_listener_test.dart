import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vanne/shared/widgets/app_resume_listener.dart';

/// The listener's one job: fire only on a genuine return from the
/// background, never on a mere focus loss (notification shade, app
/// switcher peek, permission dialog).
void main() {
  testWidgets('fires after a real hide, not after focus loss alone', (
    tester,
  ) async {
    var resumes = 0;
    await tester.pumpWidget(
      AppResumeListener(
        onResume: () => resumes++,
        child: const Directionality(
          textDirection: TextDirection.ltr,
          child: SizedBox.expand(),
        ),
      ),
    );

    void lifecycle(AppLifecycleState state) =>
        tester.binding.handleAppLifecycleStateChanged(state);

    // Focus loss and regain without ever hiding: not a comeback. (Real
    // sequences pass through inactive; the framework asserts this.)
    lifecycle(AppLifecycleState.inactive);
    lifecycle(AppLifecycleState.resumed);
    expect(resumes, 0, reason: 'notification shade must not trigger');

    // A real backgrounding fires exactly once on return.
    lifecycle(AppLifecycleState.inactive);
    lifecycle(AppLifecycleState.hidden);
    lifecycle(AppLifecycleState.inactive);
    lifecycle(AppLifecycleState.resumed);
    expect(resumes, 1);

    // The gate re-arms: a second genuine return fires again.
    lifecycle(AppLifecycleState.inactive);
    lifecycle(AppLifecycleState.hidden);
    lifecycle(AppLifecycleState.inactive);
    lifecycle(AppLifecycleState.resumed);
    expect(resumes, 2);
  });
}
