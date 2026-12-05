import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/presentation/widgets/common/candy_bottom_nav_bar.dart';
import 'package:roy_casual_kit/presentation/widgets/common/candy_dropdown.dart';
import 'package:roy_casual_kit/presentation/widgets/common/onboarding_carousel.dart';
import 'package:roy_casual_kit/presentation/widgets/common/stat_bar.dart';

import '../../support/golden_matrix.dart';
import 'golden_test_support.dart';

/// Linux baselines for the bottom nav bar, stat bar, dropdown and carousel.
/// Every value is fixed; motion is not part of the picture (the lag strip is
/// at rest and the carousel sits on a page).
void main() {
  final previous = installGoldenTolerance(
    'batch_g_ui_widgets_golden_test.dart',
  );
  tearDownAll(() => goldenFileComparator = previous);

  Future<void> golden(
    WidgetTester tester,
    String name,
    Widget Function() build, {
    Size size = const Size(390, 520),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await runGoldenMatrix(
      tester,
      (_) => build(),
      goldenBaseName: name,
      guidelines: const [],
    );
  }

  testWidgets('CandyBottomNavBar', (tester) async {
    await golden(
      tester,
      'candybottomnavbar_states',
      () => Align(
        alignment: Alignment.bottomCenter,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final current in [0, 2])
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: CandyBottomNavBar(
                  currentIndex: current,
                  onChanged: (_) {},
                  items: [
                    CandyBottomNavItem(
                      icon: Icons.home_outlined,
                      selectedIcon: Icons.home,
                      label: 'Home',
                    ),
                    CandyBottomNavItem(
                      icon: Icons.storefront_outlined,
                      selectedIcon: Icons.storefront,
                      label: 'Shop',
                      badgeCount: 3,
                    ),
                    CandyBottomNavItem(
                      icon: Icons.flag_outlined,
                      selectedIcon: Icons.flag,
                      label: 'Quests',
                      badgeCount: 120,
                    ),
                    CandyBottomNavItem(
                      icon: Icons.person_outline,
                      selectedIcon: Icons.person,
                      label: 'Me',
                    ),
                  ],
                ),
              ),
            CandyBottomNavBar(
              currentIndex: 1,
              onChanged: null,
              items: [
                CandyBottomNavItem(icon: Icons.home, label: 'Home'),
                CandyBottomNavItem(icon: Icons.star, label: 'Stars'),
                CandyBottomNavItem(icon: Icons.person, label: 'Me'),
              ],
            ),
          ],
        ),
      ),
    );
  });

  testWidgets('StatBar', (tester) async {
    await golden(
      tester,
      'statbar_states',
      () => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final v in [100.0, 65.0, 20.0, 0.0])
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: StatBar(value: v, max: 100, label: 'HP'),
              ),
            StatBar(
              value: 1234,
              max: 5000,
              label: 'Experience',
              color: Colors.deepPurple,
            ),
            const SizedBox(height: 16),
            StatBar(value: 3, max: 10, showValue: false),
          ],
        ),
      ),
    );
  });

  testWidgets('CandyDropdown', (tester) async {
    await golden(
      tester,
      'candydropdown_states',
      () => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CandyDropdown<String>(
              label: 'Language',
              value: 'en',
              items: [
                CandyDropdownItem(value: 'en', label: 'English'),
                CandyDropdownItem(value: 'vi', label: 'Tiếng Việt'),
              ],
              onChanged: (_) {},
            ),
            const SizedBox(height: 16),
            CandyDropdown<String>(
              label: 'Country',
              placeholder: 'Choose a country',
              value: null,
              items: [CandyDropdownItem(value: 'vn', label: 'Vietnam')],
              onChanged: (_) {},
            ),
            const SizedBox(height: 16),
            CandyDropdown<String>(
              label: 'Disabled',
              value: 'a',
              enabled: false,
              items: [CandyDropdownItem(value: 'a', label: 'Option A')],
              onChanged: (_) {},
            ),
            const SizedBox(height: 16),
            CandyDropdown<String>(
              label: 'Empty',
              placeholder: 'Nothing to pick',
              value: null,
              items: const [],
              onChanged: (_) {},
            ),
          ],
        ),
      ),
    );
  });

  testWidgets('OnboardingCarousel', (tester) async {
    await golden(
      tester,
      'onboardingcarousel_pages',
      () => OnboardingCarousel(
        onFinished: () {},
        background: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Colors.cyan.withValues(alpha: 0.25),
                Colors.purple.withValues(alpha: 0.25),
              ],
            ),
          ),
        ),
        pages: [
          for (final t in [
            'Match tiles to score',
            'Use boosters wisely',
            'Come back daily',
          ])
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.star, size: 72),
                  const SizedBox(height: 16),
                  Text(t, style: const TextStyle(fontSize: 22)),
                ],
              ),
            ),
        ],
      ),
      size: const Size(390, 640),
    );
  });
}
