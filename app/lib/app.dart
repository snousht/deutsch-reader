import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/data/learner_store.dart';
import 'core/theme/theme.dart';
import 'features/home/home_shell.dart';
import 'features/onboarding/onboarding_screen.dart';

class DongpoApp extends StatelessWidget {
  const DongpoApp({super.key});

  @override
  Widget build(BuildContext context) {
    final onboarded = context.select<LearnerStore, bool>((s) => s.onboarded);
    return MaterialApp(
      title: 'Deutsch',
      debugShowCheckedModeBanner: false,
      theme: DongpoTheme.light(),
      darkTheme: DongpoTheme.dark(),
      home: onboarded ? const HomeShell() : const OnboardingScreen(),
    );
  }
}
