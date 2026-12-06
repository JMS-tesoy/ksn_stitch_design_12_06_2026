import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ksn_stitch_design_12_06_2026/data/mock_data.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/auth/auth_screens.dart';

void main() {
  GoRouter makeRouter() => GoRouter(
    initialLocation: '/splash',
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
      GoRoute(
        path: '/onboarding/browse',
        builder: (_, _) => const Scaffold(body: Text('Onboarding')),
      ),
    ],
  );

  testWidgets('splash opens onboarding after five seconds', (tester) async {
    final router = makeRouter();
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));

    expect(find.text('Find your place in Negros.'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 4999));
    expect(find.text('Onboarding'), findsNothing);
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Onboarding'), findsOneWidget);
  });

  testWidgets('logo and text reveal in sequence', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SplashScreen()));
    final logoFade = find
        .ancestor(of: find.byType(Image), matching: find.byType(FadeTransition))
        .first;
    final logoScale = find
        .ancestor(
          of: find.byType(Image),
          matching: find.byType(ScaleTransition),
        )
        .first;
    final textFade = find
        .ancestor(
          of: find.text('Find your place in Negros.'),
          matching: find.byType(FadeTransition),
        )
        .first;

    double opacity(Finder finder) =>
        tester.widget<FadeTransition>(finder).opacity.value;
    expect(opacity(logoFade), 0);
    expect(opacity(textFade), 0);
    expect(tester.widget<ScaleTransition>(logoScale).scale.value, lessThan(1));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(opacity(logoFade), greaterThan(opacity(textFade)));
    expect(opacity(textFade), greaterThan(0));
    await tester.pump(const Duration(milliseconds: 300));
    expect(opacity(logoFade), 1);
    expect(opacity(textFade), lessThan(1));
    await tester.pump(const Duration(milliseconds: 300));
    expect(opacity(textFade), 1);
    expect(tester.widget<ScaleTransition>(logoScale).scale.value, 1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('reduced motion shows the branding immediately', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: SplashScreen(),
        ),
      ),
    );
    final logoFade = find
        .ancestor(of: find.byType(Image), matching: find.byType(FadeTransition))
        .first;
    final textFade = find
        .ancestor(
          of: find.text('Find your place in Negros.'),
          matching: find.byType(FadeTransition),
        )
        .first;
    expect(tester.widget<FadeTransition>(logoFade).opacity.value, 1);
    expect(tester.widget<FadeTransition>(textFade).opacity.value, 1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('logo lettering fits without light image corners', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final image = (await tester.runAsync(() async {
      final asset = await rootBundle.load(Assets.logo);
      final codec = await ui.instantiateImageCodec(asset.buffer.asUint8List());
      final frame = await codec.getNextFrame();
      codec.dispose();
      return frame.image;
    }))!;
    addTearDown(image.dispose);
    final bytes = (await tester.runAsync(
      () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
    ))!;
    int? lastGoldRow;
    for (var y = (image.height * .7).ceil(); y < image.height; y++) {
      for (var x = 0; x < image.width; x++) {
        final offset = (y * image.width + x) * 4;
        final red = bytes.getUint8(offset);
        final green = bytes.getUint8(offset + 1);
        final blue = bytes.getUint8(offset + 2);
        if (red > 150 && green > 100 && red > green + 15 && green > blue + 20) {
          lastGoldRow = y;
        }
      }
    }
    expect(lastGoldRow, isNotNull, reason: 'KSN lettering should be visible');

    await tester.pumpWidget(const MaterialApp(home: SplashScreen()));
    await tester.pumpAndSettle();
    final imageFinder = find.byType(Image);
    final logo = find
        .ancestor(of: imageFinder, matching: find.byType(ScaleTransition))
        .first;
    final clip = find
        .ancestor(
          of: imageFinder,
          matching: find.byWidgetPredicate(
            (widget) => widget is ClipRect || widget is ClipRRect,
          ),
        )
        .first;
    final imageRect = tester.getRect(imageFinder);
    final clipRect = tester.getRect(clip);
    final clipWidget = tester.widget(clip);
    final roundedClip = clipWidget is ClipRRect
        ? clipWidget.borderRadius.resolve(TextDirection.ltr).toRRect(clipRect)
        : RRect.fromRectAndRadius(clipRect, Radius.zero);
    final textBottom =
        imageRect.top + imageRect.height * (lastGoldRow! + 1) / image.height;
    expect(textBottom, lessThanOrEqualTo(clipRect.bottom));
    expect(tester.getRect(logo).bottom - textBottom, greaterThanOrEqualTo(5));

    var lightCornerPixels = 0;
    for (var y = 0; y < image.height; y++) {
      final dy = imageRect.top + imageRect.height * (y + .5) / image.height;
      if (dy > clipRect.top + 18 && dy < clipRect.bottom - 18) continue;
      for (var x = 0; x < image.width; x++) {
        final dx = imageRect.left + imageRect.width * (x + .5) / image.width;
        if (dx > clipRect.left + 18 && dx < clipRect.right - 18) continue;
        if (!roundedClip.contains(Offset(dx, dy))) continue;
        final offset = (y * image.width + x) * 4;
        final red = bytes.getUint8(offset);
        final green = bytes.getUint8(offset + 1);
        final blue = bytes.getUint8(offset + 2);
        if (red > 150 &&
            green > 150 &&
            blue > 150 &&
            (red - green).abs() < 35 &&
            (green - blue).abs() < 35) {
          lightCornerPixels++;
        }
      }
    }
    expect(lightCornerPixels, 0);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Get started is accessible and opens onboarding immediately', (
    tester,
  ) async {
    final router = makeRouter();
    addTearDown(router.dispose);
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));

    final button = find.widgetWithText(TextButton, 'Get started');
    expect(button, findsOneWidget);
    expect(
      tester.getSemantics(button),
      matchesSemantics(
        isButton: true,
        isEnabled: true,
        hasEnabledState: true,
        isFocusable: true,
        hasFocusAction: true,
        hasTapAction: true,
        label: 'Get started',
        textDirection: TextDirection.ltr,
      ),
    );
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('Onboarding'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    expect(find.text('Onboarding'), findsOneWidget);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('splash fits a small screen with enlarged text', (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(1.5)),
          child: SplashScreen(),
        ),
      ),
    );

    expect(find.text('Kogihan Sa Negros'), findsOneWidget);
    final button = find.widgetWithText(TextButton, 'Get started');
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    expect(tester.getRect(button).bottom, lessThanOrEqualTo(480));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('branding is centered above the footer', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: SplashScreen()));

    final branding = find
        .ancestor(of: find.byType(Image), matching: find.byType(Column))
        .first;
    final brandingRect = tester.getRect(branding);
    final buttonRect = tester.getRect(
      find.widgetWithText(TextButton, 'Get started'),
    );
    expect(brandingRect.center.dx, closeTo(195, 0.1));
    expect(buttonRect.center.dx, closeTo(195, 0.1));
    expect(
      brandingRect.center.dy,
      closeTo((32 + buttonRect.top - 24) / 2, 0.1),
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
