import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:barwah_app/app/navigation/product_supervisor_tabs_shell.dart';
import 'package:barwah_app/app/navigation/wasalny_supervisor_tabs_shell.dart';
import 'package:barwah_app/core/di/injection_container.dart' as di;
import 'package:barwah_app/core/localization/app_locale_controller.dart';
import 'package:barwah_app/core/theme/app_theme.dart';
import 'package:barwah_app/features/finance/presentation/widgets/finance_navigation.dart';
import 'package:barwah_app/l10n/app_localizations.dart';

import '../support/auth_test_support.dart';

/// The shared top bar must fit narrow phones with large text, with the section
/// switcher (products supervisors own two sections) and the review tab actions.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await di.initDependencies();
  });

  final shells = <String, Widget Function()>{
    'ads': () => ProductSupervisorTabsShell(onLogout: () {}, onSwitchSection: () {}),
    'used': () => WasalnySupervisorTabsShell(onLogout: () {}, onSwitchSection: () {}),
  };

  for (final shell in shells.entries) {
    for (final language in ['ar', 'en']) {
      for (final width in [320.0, 360.0, 411.0]) {
        for (final scale in [1.0, 1.3]) {
          testWidgets('${shell.key} $language ${width.toInt()} x$scale', (tester) async {
            await AppLocaleController.instance.setLocale(language);
            tester.view.physicalSize = Size(width, 800);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.reset);

            final errors = <String>[];
            final old = FlutterError.onError;
            FlutterError.onError = (d) => errors.add(d.toString());
            await tester.pumpWidget(BlocProvider(
              create: (_) => buildAuthCubit(),
              child: MaterialApp(
                theme: AppTheme.lightTheme,
                locale: Locale(language),
                supportedLocales: AppLocalizations.supportedLocales,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
                  child: child!,
                ),
                home: shell.value(),
              ),
            ));
            await tester.pump(const Duration(milliseconds: 700));
            FlutterError.onError = old;

            final bar = find.byType(FinancePageAppBar);
            expect(
              errors.where((e) => e.contains('finance_navigation.dart') && e.contains('overflowed')).map(
                  (e) => RegExp(r'overflowed by .*').firstMatch(e)!.group(0)),
              isEmpty,
            );
            final title = find.descendant(of: bar, matching: find.byType(Text)).first;
            expect(tester.getSize(title).width, greaterThan(50));
            if (width == 360 && scale == 1.3) {
              await tester.tap(find.descendant(
                  of: bar, matching: find.byWidgetPredicate((w) => w is PopupMenuButton)));
              await tester.pump();
              await tester.pump(const Duration(milliseconds: 400));
              await tester.tap(find.text(language == 'ar' ? 'English' : 'العربية').last);
              await tester.pump(const Duration(milliseconds: 400));
              expect(AppLocaleController.instance.isArabic, language != 'ar');
            }
            await tester.pumpWidget(const SizedBox());
            await tester.pump(const Duration(seconds: 2));
          });
        }
      }
    }
  }
}
