import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/features/products/domain/entities/product_supervisor_audit_entry.dart';
import 'package:barwah_app/features/products/domain/repositories/product_supervisor_audit_repository.dart';
import 'package:barwah_app/features/products/presentation/screens/product_supervisor_audit_screen.dart';
import 'package:barwah_app/l10n/app_localizations.dart';

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await initDependencies();
  });

  Widget localizedApp(Widget home) => MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: home,
      );



  testWidgets('audit history displays persisted supervisory decisions',
      (tester) async {
    await sl<ProductSupervisorAuditRepository>().recordEntry(
      ProductSupervisorAuditEntry(
        id: 'audit-test',
        actionKey: 'product_approved',
        subject: 'ساعة اختبار',
        details: 'PRD-TEST',
        occurredAt: DateTime.utc(2026, 10, 7, 10),
      ),
    );
    await tester.pumpWidget(
      localizedApp(const ProductSupervisorAuditScreen()),
    );
    await tester.pumpAndSettle();

    expect(find.text('اعتماد منتج'), findsWidgets);
    expect(find.text('ساعة اختبار'), findsOneWidget);
    expect(find.text('PRD-TEST'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

