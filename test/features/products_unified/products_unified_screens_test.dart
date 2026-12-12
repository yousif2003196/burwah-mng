import 'dart:io';
import 'dart:ui' as ui;

import 'package:barwah_app/app/navigation/products_tabs_shell.dart';
import 'package:barwah_app/core/auth/supervisor_scope.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/theme/app_theme.dart';
import 'package:barwah_app/features/auth/domain/entities/app_section.dart';
import 'package:barwah_app/features/auth/domain/entities/user_role.dart';
import 'package:barwah_app/features/products_unified/data/products_models.dart';
import 'package:barwah_app/features/products_unified/data/products_unified_api.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/account_tab.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/ad_details_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/ads_review_tab.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/archive_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/audit_log_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/change_password_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/complaint_details_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/complaints_tab.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/escalations_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/permissions_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/products_chats_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/products_notifications_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/promotion_details_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/promotions_tab.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/purchase_details_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/purchases_tab.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/reports_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/wallet_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/products_ui.dart';
import 'package:barwah_app/features/supervisor_wallet/data/supervisor_wallet_api.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'products_fake_server.dart';

/// PRODUCTS_SHOTS=<folder> بيحفظ صورة لكل شاشة (اختياري، للمعاينة).
final _shots = Platform.environment['PRODUCTS_SHOTS'];

Future<void> _loadFont(String family, List<String> paths) async {
  final loader = FontLoader(family);
  for (final path in paths) {
    final file = File(path);
    if (file.existsSync()) loader.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
  }
  await loader.load();
}

void main() {
  late FakeProductsServer server;

  setUpAll(() async {
    if (_shots == null) return;
    for (final family in ['Cairo', 'Roboto']) {
      await _loadFont(family, ['C:/Windows/Fonts/segoeui.ttf', 'C:/Windows/Fonts/segoeuib.ttf']);
    }
    final icons = Platform.environment['MATERIAL_ICONS'];
    if (icons != null) await _loadFont('MaterialIcons', [icons]);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({'x': 1});
    server = FakeProductsServer();
    final consumer = ApiConsumer(baseUrl: 'http://localhost', dio: Dio()..interceptors.add(server));
    sl.registerSingleton<ApiConsumer>(consumer, instanceName: 'berwah');
    sl.registerSingleton(OpsApi(consumer));
    sl.registerSingleton(ProductsUnifiedApi(sl<OpsApi>()));
    sl.registerSingleton(SupervisorWalletApi(sl<OpsApi>()));
    SupervisorScope.current.value = SupervisorScope.fromJson(const {
      'governorateId': 1,
      'governorate': 'القاهرة',
      'managerId': 4,
      'managerName': 'مدير تجريبي اسمه طويل شوية',
      'managerRole': 'trafficManager',
      'allCities': false,
      'cities': [
        {'id': 1, 'name': 'مدينة نصر'},
        {'id': 2, 'name': 'التجمع الخامس'},
      ],
    });
  });

  tearDown(() async {
    SupervisorScope.clear();
    AppColors.apply(Brightness.light);
    await sl.reset();
  });

  final boundary = GlobalKey();

  // الأيقونات المتحركة مش بتقف، فـ pumpAndSettle مينفعش هنا.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> pump(
    WidgetTester tester,
    Widget page, {
    double width = 360,
    double scale = 1,
    Brightness brightness = Brightness.light,
  }) async {
    tester.view
      ..physicalSize = Size(width * 2, 780 * 2)
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    AppColors.apply(brightness);
    await tester.pumpWidget(MaterialApp(
      key: UniqueKey(),
      locale: const Locale('ar'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      theme: AppTheme.of(brightness),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
        child: RepaintBoundary(key: boundary, child: ColoredBox(color: AppColors.background, child: child)),
      ),
      home: page,
    ));
    await settle(tester);
  }

  Future<void> shot(WidgetTester tester, String name) async {
    final folder = _shots;
    if (folder == null) return;
    await tester.runAsync(() async {
      final render = boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await render.toImage(pixelRatio: 1.5);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$folder/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  }

  final request = sampleAdPromotion;
  final screens = <String, Widget Function()>{
    'details': () => const AdDetailsScreen(adId: 101),
    'archive': () => const ArchiveScreen(),
    'promotion_details': () => PromotionDetailsScreen(request: request),
    'vip_deletions': () => const ProductsPage(title: 'الترويج', body: PromotionsTab(initialDeletions: true)),
    'purchase': () => const PurchaseDetailsScreen(requestId: 7),
    'complaint': () => const ComplaintDetailsScreen(type: 'ticket', id: 5),
    'reports': () => const ReportsScreen(),
    'audit': () => const AuditLogScreen(),
    'escalations': () => const ProductsEscalationsScreen(),
    'permissions': () => const PermissionsScreen(),
    'password': () => ChangePasswordScreen(onLogout: () {}),
    'wallet': () => const WalletScreen(),
    'chats': () => const ProductsChatsScreen(),
    'notifications': () => const ProductsNotificationsScreen(),
  };

  const tabs = [
    ('المراجعة', AdsReviewTab),
    ('الترويج', PromotionsTab),
    ('طلبات الشراء', PurchasesTab),
    ('الشكاوى', ComplaintsTab),
    ('الحساب', AccountTab),
  ];
  const layouts = [
    (360.0, 1.0, Brightness.light),
    (360.0, 1.3, Brightness.dark),
    (390.0, 1.0, Brightness.dark),
    (390.0, 1.3, Brightness.light),
  ];

  for (final (width, scale, brightness) in layouts) {
    final layout = '${width.toInt()}_x${scale}_${brightness.name}';

    for (var i = 0; i < tabs.length; i++) {
      final (label, type) = tabs[i];
      testWidgets('tab $label fits $layout', (tester) async {
        await pump(tester, ProductsTabsShell(onLogout: () {}), width: width, scale: scale, brightness: brightness);
        if (i > 0) {
          await tester.tap(find.text(label).last);
          await settle(tester);
        }
        final tab = find.byType(type);
        expect(tab, findsOneWidget);
        expect(find.text('إعادة المحاولة'), findsNothing);
        expect(tester.takeException(), isNull);
        await shot(tester, '${layout}_tab$i');
        for (var step = 1; step <= 2; step++) {
          await tester.drag(tab, const Offset(0, -500));
          await settle(tester);
          expect(tester.takeException(), isNull);
          await shot(tester, '${layout}_tab${i}_scrolled$step');
        }
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      });
    }

    for (final screen in screens.entries) {
      testWidgets('${screen.key} fits $layout', (tester) async {
        await pump(tester, screen.value(), width: width, scale: scale, brightness: brightness);
        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(find.text('إعادة المحاولة'), findsNothing);
        expect(tester.takeException(), isNull);
        await shot(tester, '${layout}_${screen.key}');
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -700), warnIfMissed: false);
        await tester.pump(const Duration(seconds: 1));
        expect(tester.takeException(), isNull);
        await shot(tester, '${layout}_${screen.key}_scrolled');
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      });
    }
  }

  testWidgets('rejecting an ad sends the chosen reason with the note', (tester) async {
    await pump(tester, const AdDetailsScreen(adId: 101), scale: 1.3);
    await tester.tap(find.text('رفض').last);
    await settle(tester);
    expect(tester.takeException(), isNull);
    await shot(tester, 'decision_sheet');

    // من غير سبب الزرار مقفول.
    await tester.ensureVisible(find.text('تأكيد الرفض'));
    await tester.tap(find.text('تأكيد الرفض'));
    await tester.pump();
    expect(server.posts, isEmpty);

    await tester.ensureVisible(find.text('السعر غير منطقي'));
    await tester.tap(find.text('السعر غير منطقي'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).last, 'راجع السوق');
    await settle(tester);
    await tester.ensureVisible(find.text('تأكيد الرفض'));
    await tester.tap(find.text('تأكيد الرفض'));
    await settle(tester);
    expect(server.posts.single.$1, endsWith('api/ProductsSupervisor/ads/101/decision'));
    expect(server.posts.single.$2, {'action': 'reject', 'reason': 'السعر غير منطقي - راجع السوق'});
    expect(tester.takeException(), isNull);
  });

  testWidgets('the used filter is sent to the server', (tester) async {
    await pump(tester, ProductsTabsShell(onLogout: () {}));
    await tester.tap(find.text('مستعمل').first);
    await tester.pump(const Duration(milliseconds: 300));
    final last = server.gets.lastWhere((g) => g.path.endsWith('ProductsSupervisor/ads'));
    expect(last.queryParameters['condition'], 'used');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('notifications open the same screens for both roles', (tester) async {
    await pump(tester, const SizedBox());
    final context = tester.element(find.byType(SizedBox).last);
    Widget? target(String type, [int? id]) =>
        productsNoticeTarget(context, ProductsNotice(title: '', type: type, refId: id));
    expect(target('ad_review', 1), isA<AdDetailsScreen>());
    expect(target('tm_redirected.used', 1), isA<AdDetailsScreen>());
    expect(target('wasalny_request_new', 1), isA<PurchaseDetailsScreen>());
    expect(target('used_complaint', 1), isA<ComplaintDetailsScreen>());
    expect((target('auction_mismatch', 1)! as ComplaintDetailsScreen).type, 'auction');
    expect(target('escalation_reply'), isA<ProductsEscalationsScreen>());
    expect(target('head_broadcast'), isNull);
  });

  test('both roles open the unified section, the admin keeps the old ones', () {
    expect(AppSection.allowedFor(UserRole.productSupervisor), [AppSection.productsUnified]);
    expect(AppSection.allowedFor(UserRole.wasalnySupervisor), [AppSection.productsUnified]);
    expect(AppSection.allowedFor(UserRole.admin), containsAll([AppSection.adsReview, AppSection.usedGoods]));
    expect(AppSection.allowedFor(UserRole.admin), isNot(contains(AppSection.productsUnified)));
  });

  test('phone and password rules', () {
    expect(whatsAppNumber('0100 000 0000'), '201000000000');
    expect(whatsAppNumber('+201000000000'), '201000000000');
    expect(isStrongPassword('Short1@'), isFalse);
    expect(isStrongPassword('LongEnough'), isFalse);
  });
}
