# Refactor Plan — Berwah management app

Phase 1 (audit) output. No source code was changed to produce this file.
Audit date: 2026-11-28, at commit `017cc43`.

The rule for every change below: **behavior stays identical**. Same widgets on
screen, same API calls, same state transitions, same navigation. If a cleanup
would need a logic change, it is listed under "Needs your decision" instead of
being planned.

---

## 1. Baseline

| Measure | Value |
|---|---|
| Dart files in `lib/` (excluding `generated/`, `l10n/`) | 472 files, ~132,000 lines |
| `flutter analyze` | **186 issues: 0 errors, 6 warnings, 180 infos** |
| Full test suite, run 1 | 229 tests: **141 pass, 88 fail** |
| Full test suite, run 2 | running at the time of writing; see section 8 |

The 88 failing tests already fail before any refactoring. The suite is known to
be flaky (a few tests flip between identical runs), so a regression will only
count when a test fails in **every** run after a change and **no** baseline run.

The 6 warnings are all unused code, so they're safe and quick to fix:

| File | Warning |
|---|---|
| `features/finance/presentation/screens/edit_matrix_screen.dart:7` | unused import `motion.dart` |
| `features/finance/presentation/screens/personal_withdrawal_methods_screen.dart:89` | unused `_inputFrom` |
| `features/head_supervisor/data/datasources/head_supervisor_api_data_source.dart:481` | unused `_date` |
| `features/head_supervisor/presentation/screens/head_supervisor_supervisors_screen.dart:873` | unused local `statusColor` |
| `features/services_supervisor/presentation/screens/services_supervisor_profile_screen.dart:1135` | optional `trailing` never passed |
| `features/services_supervisor/presentation/screens/services_supervisor_wallet_screen.dart:40` | unused field `_balanceLoaded` |

---

## 2. Problems found

### 2.1 Large files

| Size | Files |
|---|---:|
| over 300 lines | 132 |
| over 500 lines | 79 |
| over 1,000 lines | 42 |

By area:

| Area | Files | Lines | >300 | >500 | >1000 |
|---|---:|---:|---:|---:|---:|
| `features/finance` | 85 | 32,758 | 27 | 24 | 16 |
| `features/head_supervisor` | 103 | 20,656 | 22 | 7 | 3 |
| `features/merchants` | 45 | 17,795 | 14 | 13 | 6 |
| `features/products` | 58 | 15,880 | 15 | 10 | 6 |
| `features/services_supervisor` | 19 | 13,397 | 10 | 8 | 7 |
| `features/admin` | 38 | 10,666 | 13 | 8 | 1 |
| `core` | 55 | 9,970 | 14 | 2 | 0 |
| `features/wasalny_supervisor` | 27 | 5,837 | 5 | 4 | 1 |
| `features/messaging` | 12 | 4,337 | 4 | 3 | 2 |
| `app` | 9 | 2,825 | 5 | 0 | 0 |
| `features/auth` | 19 | 2,241 | 3 | 0 | 0 |

The big files take two forms, and each needs a different split:

- **One giant `State` class with `Widget _buildX()` methods.** For example,
  `finance/.../subscriptions_screen.dart` (2,046 lines) is almost entirely one
  2,017-line `_SubscriptionsScreenState`. The project has 234 `_buildX`
  methods in total. To split these, each `_buildX` becomes a widget class
  that takes only the values that method actually reads. This is where the
  parameter count can grow, so section 3.3 covers how to keep it small.
- **A screen plus many private widgets in one file.** For example,
  `services_requests_review_screen.dart` (2,328 lines): a 903-line state class
  plus `_ServiceRequestCard` (334), `_DecisionConfirmationSheet` (273), and
  about 12 smaller widgets. These widgets can move into the feature's
  `presentation/widgets/<screen>/` folder almost unchanged.

The full per-file list is in the appendix.

### 2.2 Arabic comments

- **1,480 comment lines across 290 files.** 1,428 are whole-line comments; 52 sit at the end of a code line.
- 2 files also have Arabic inside `/* */` blocks: `finance/.../commissions_screen.dart` and `head_supervisor/data/datasources/head_supervisor_api_data_source.dart`.
- The most are in `head_supervisor` (330), `core/widgets` (203), `admin` (142), `products` (140), `finance` (122), `merchants` (100) and `app/navigation` (92).
- 5 are in `test/`.

They fall into three kinds, and each is handled differently:

| Kind | Example | Action |
|---|---|---|
| Restates the code | `// زر تسجيل الدخول` above a login button | **Delete** |
| Explains a magic value or non-obvious rule | `int _target = 0; // 0 كل المشرفين، 1 كل الرؤساء، 2 فردي` (admin broadcast); `// "فئة المتاجر" اتشالت لأن السيرفر مش بيستخدمها` | **Rewrite in English**. Deleting it loses information. |
| Documents an API contract or a backend quirk | doc comments on datasources naming the endpoint, the 411-on-empty-body note on logout | **Rewrite in English** |

Arabic inside string literals, `.arb` files, and `lib/l10n/` stays untouched.
The project docs (`ARCHITECTURE.md`, `README.md`) are not Dart files, so they're out of scope.

### 2.3 Widgets with too many constructor parameters

25 widgets take 7 or more fields. The worst ones:

| Fields | Widget | File | Root cause |
|---:|---|---|---|
| 20 | `ServicesRequestDetailsScreen` | `services_supervisor/.../services_request_details_screen.dart:46` | The caller unpacks a request into 11 fields, then adds 6 callbacks |
| 19 | `AdvertisementReviewDetailsScreen` | `merchants/.../advertisement_review_details_screen.dart:57` | Same pattern. **Never opened from the app** (see 2.5) |
| 15 | `SettlementDetailsScreen` | `finance/.../settlement_details_screen.dart:29` | Caller unpacks a settlement row into 12 fields |
| 15 | `HeadSupervisorSupervisorDetailsScreen` | `head_supervisor/.../head_supervisor_supervisor_details_screen.dart:35` | Caller already has a `HeadSupervisorRecord`, unpacks it into 10 fields, plus 4 action callbacks |
| 13 | `_ServiceRequestCard` | `services_requests_review_screen.dart:1476` | Fields of one request, plus callbacks |
| 13 | `_PromotionRequestCard` | `products/.../product_promotions_screen.dart:1062` | Fields of one promotion, plus callbacks |
| 11 | `_AlertCard` | `admin/.../admin_overview_screen.dart:508` | Visual config plus content |
| 10 | `_ProfileCard` | `head_supervisor_supervisor_details_screen.dart:686` | Fields of one supervisor |
| 10 | `_LoginTextField` | `auth/.../login_form_card.dart:292` | Text-field config. This is normal for an input wrapper; see 3.3 |

The other 16 (7–9 fields) are listed in the appendix (A.2).

### 2.4 Presentation code that talks to the network directly

- **33 files under `presentation/`** import `dio` or `ApiConsumer`. They call the API from a screen or widget instead of going through datasource → repository → use case → cubit.
- **3 presentation files declare their own API classes:**
  - `ComplaintLinkActionsApi` in `head_supervisor/.../complaint_link_widgets.dart`
  - `MerchantProductsApi` in `merchants/.../ads_management_screen.dart`
  - `ProviderApplicationsApi` in `services_supervisor/.../provider_applications_screen.dart`
- **75 presentation files** call `sl<...>()` directly.

`ARCHITECTURE.md` already calls this a known transitional state. Moving these
calls behind repositories is real architecture work, and it risks changing
error and loading behavior. It is therefore **not** in the default plan; see
decision D2.

### 2.5 Dead or unreachable code

**Screens never opened from the app.** These 9 screens are referenced nowhere
in `lib/` outside their own file. Together they are about 10,800 lines.

| Screen | File | Lines | Tests use it |
|---|---|---:|:-:|
| `AuditScreen` | `finance/.../audit_screen.dart` | 1,013 | no |
| `FrozenRequestsScreen` | `finance/.../frozen_requests_screen.dart` | 1,044 | yes |
| `MerchantWithdrawalsScreen` | `finance/.../merchant_withdrawals_screen.dart` | 1,450 | yes |
| `SupervisorWithdrawalsScreen` | `finance/.../supervisor_withdrawals_screen.dart` | 1,442 | yes |
| `MerchantFinancialRequestsScreen` | `merchants/.../merchant_financial_requests_screen.dart` | 1,442 | yes |
| `MerchantUpgradeRequestsScreen` | `merchants/.../merchant_upgrade_requests_screen.dart` | 532 | no |
| `MerchantWalletScreen` | `merchants/.../merchant_wallet_screen.dart` | 863 | yes |
| `ProductSupervisorWalletScreen` | `products/.../product_supervisor_wallet_screen.dart` | 1,150 | yes |
| `AdvertisementReviewDetailsScreen` | `merchants/.../advertisement_review_details_screen.dart` | 975 | yes |

Refactoring these makes no sense until it's decided whether they're kept. See decision D1.

**Classes declared but never used.** These are referenced only by their own
declaration (and in a few cases by tests):

- `StaggerWidgets` (`core/widgets/motion.dart`)
- `HeadPermissionLabels` (`admin/domain/entities/head_account.dart`)
- `BiText` (`admin/presentation/utils/admin_text.dart`)
- `HeadSupervisorDecisionActionLabels` (`head_supervisor/.../head_supervisor_request_decision_sheet.dart`)
- `WasalnyComplaintFilter` (`wasalny_supervisor/domain/entities/wasalny_complaint.dart`)
- `RoleAccountCatalog` and `RoleAccount` (`auth/data/datasources/role_account_catalog.dart`). This is a leftover from the removed local login.
- `UnifiedMockDatabase` (`core/network/unified_mock_database.dart`)
- `HeadSupervisorProfile`, `HeadSupervisorWallet`, `HeadSupervisorPayoutResult` (`head_supervisor/domain/entities/head_supervisor_account.dart`). These were replaced by `BossProfile` and `BossWallet`.
- Use cases never registered or called:
  - `GetProductSupervisorAuditEntriesUseCase`
  - `RecordProductSupervisorAuditEntryUseCase`
  - `InspectWasalnyComplaintUseCase`

Each one is checked again before deletion: tests, DI registrations, and
string-based references.

**Dead parameter.** `HeadSupervisorSupervisorDetailsScreen.marketScope` is
always passed `''`. Removing it means confirming the screen only shows it
when non-empty.

### 2.6 Duplicated UI

Fewer exact duplicates than expected. The private widgets that share a name
across files, like `_MetricCard` (5 copies), `_Pill` (4), `_DetailRow` (4),
`_Header` (3) and `_ActionButton` (3), **are not identical**. They use
different sizes, fonts and layouts. For example, the head-supervisor overview
metric card uses a 26pt value on a 36×36 icon tile, while the services
complaints one uses an 18pt value in a fixed 104px-tall card.

Merging those into one widget would change how screens look, so they are
**not** merged. Only byte-identical (or parameter-identical) copies are
consolidated. The plan is to diff each group during its feature's phase and
merge only exact matches.

### 2.7 Smaller structure issues

- **29 lines** with nested ternaries (`a ? b : c ? d : e`). Replace them with `switch` expressions or early returns.
- **7 bare `Builder(` widgets.** Remove each one only when the inner `context` isn't needed (e.g. for `Scaffold.of`).
- **2 presentation files** hold inline mock data lists (`const _serviceRequests = <_ServiceRequest>[...]` in `services_requests_review_screen.dart`). These move next to the feature's other mock data **without changing the values**.
- **Unused `const` (153 infos), `use_build_context_synchronously` (18), and a few minor lints.** The `prefer_const_constructors` fixes are mechanical and safe. The context-across-async ones each need a `mounted` check matching the existing intent, so they're done by hand.

---

## 3. How each kind of change will be done

### 3.1 Comments

For each file: delete the restating comments, rewrite meaningful ones in
English, and leave all code untouched. A comment-only commit can be checked
mechanically: `git diff -w` must show only comment lines changed.

### 3.2 Splitting files

Target structure for a big screen:

```
features/<feature>/presentation/
├── screens/<screen>.dart              screen + State: lifecycle, cubit wiring, navigation
└── widgets/<screen_snake_case>/
    ├── <section>_section.dart         one file per visual section (header, filters, list, ...)
    ├── <item>_card.dart               list item widgets
    └── <name>_sheet.dart              bottom sheets / dialogs used only by this screen
```

This mirrors what `head_supervisor/presentation/widgets/{wallet,profile,review,complaints,...}`
already does.

Rules:

- **No file moves out of its feature.** Something becomes shared in `core/widgets` only if two features already use an identical copy.
- **State stays where it is.** Controllers, `setState` and cubit calls stay in the screen's `State`. Extracted section widgets receive values and callbacks; they never reach back into the parent state. That keeps the rebuild behavior the same.
- **Private becomes public only when it has to.** A `_Widget` moved to its own file must become public. Classes are named after the screen to avoid collisions (e.g. `SubscriptionsFilterBar`, not `FilterBar`).
- **About 300 lines is a guide, not a target.** A 350-line file with one clear job stays as it is.

### 3.3 Reducing constructor parameters

In order of preference:

1. **Pass the entity the caller already has.** `HeadSupervisorSupervisorDetailsScreen` takes the `HeadSupervisorRecord` instead of 10 fields copied out of it. Same for the service request, settlement and promotion cards. This needs no new classes.
2. **Group the callbacks of one screen into one small actions class**, only when there are 4 or more and they always travel together. For example:

   ```dart
   class SupervisorDetailsActions {
     const SupervisorDetailsActions({
       this.onToggleSuspension,
       this.onEditPermissions,
       this.onMessage,
       this.onRequestDeletion,
     });
     final Future<void> Function()? onToggleSuspension;
     ...
   }
   ```

3. **Leave input and visual wrappers alone** when their fields are genuinely independent settings. `_LoginTextField` and `WalletInputField` mirror `TextFormField`'s own API. Wrapping their settings in a config class would hide what they do. These are reviewed, not forced down.

Where the screen derived display values (initials, colors) from the fields, the
same derivation moves inside the widget, with identical logic.

### 3.4 Verification after every feature

1. Run `flutter analyze`. It must show no new errors or warnings, and the info count must not go up.
2. Run that feature's tests plus `test/app/overflow_test.dart`, at least twice. A new failure only counts as a regression if it fails every time and never failed in the baseline.
3. Check `git diff` for that feature with logic in mind. Every changed line that isn't a comment, import or move gets a second look.
4. Commit once per feature. You've preferred committing phases yourself; say if you want me to commit instead.

---

## 4. Needs your decision before Phase 2

| # | Question | Options | My recommendation |
|---|---|---|---|
| **D1** | The 9 unreachable screens (~10,800 lines, section 2.5) | (a) delete them and their tests · (b) keep them and leave them unrefactored · (c) keep them and refactor them like the rest | **(a)** if they're truly abandoned, otherwise **(b)**. Refactoring code no one can open is the most expensive and least useful work in this plan. |
| **D2** | The 33 presentation files calling the API directly (2.4) | (a) leave them; only split and clean the files · (b) move the calls behind datasource → repository → cubit | **(a)** for this refactor. (b) is real architecture work that touches loading and error behavior; it's better as its own phase per feature, like the API integration phases. |
| **D3** | Scope of the size limit | (a) every file over 300 lines (132 files) · (b) only files over 500 lines (79 files), plus comments and cleanups everywhere | **(b)** first. A 300–500 line file usually has one job already. Splitting it mostly adds imports. |
| **D4** | Dead classes and use cases (2.5) | delete / keep | **Delete**, after a final reference check per class |

---

## 5. Implementation order

Smallest and best-tested areas go first, so the process is proven before the
big, weakly tested `finance` feature.

| Step | Area | Main work | Risk |
|---:|---|---|:-:|
| 0 | Whole project | Fix the 6 analyzer warnings. Delete dead classes (D4). Apply `const` fixes. | Low |
| 1 | `core` + `app` | Comments (about 445 lines). Split `core/icons/app_glyph.dart` (946) and `core/widgets/motion_icon.dart` (536). | Low |
| 2 | `auth` | Comments. `login_form_card.dart` is already split; mostly done. | Low |
| 3 | `wasalny_supervisor` | Split `wasalny_complaints_screen.dart` (1,682) and `wasalny_requests_screen.dart` (948). `_WasalnyAdCard` (9 fields) takes the ad entity. | Medium |
| 4 | `messaging` | Split `ad_owner_chat_screen.dart` (1,340) and `account_conversations_screen.dart` (1,206). `AdOwnerChatScreen` (9 fields). | Medium |
| 5 | `admin` | Split `admin_users_screen.dart` (1,188) and 7 more. `_AlertCard`, `AdminTopBar`, `AdminCollectionView`. | Medium |
| 6 | `head_supervisor` | Comments (330, the most of any feature). Split `head_supervisor_supervisor_details_screen.dart` (1,346), `head_supervisor_supervisors_screen.dart` (1,238) and `head_supervisor_overview_screen.dart` (1,008). `HeadSupervisorSupervisorDetailsScreen` takes `HeadSupervisorRecord`. | Medium |
| 7 | `products` | Split `product_supervisor_profile_screen.dart` (1,783, one state class), `product_promotions_screen.dart` (1,438) and 4 more. `_PromotionRequestCard`. | High |
| 8 | `merchants` | Split `merchant_details_screen.dart` (1,586), `supervised_merchants_screen.dart` (1,569), `merchant_profile_screen.dart` (1,366) and `ads_management_screen.dart` (1,138). | High |
| 9 | `services_supervisor` | 7 files over 1,000 lines, including the largest in the project (`services_requests_review_screen.dart`, 2,328). `ServicesRequestDetailsScreen` (20 fields). | High |
| 10 | `finance` | 16 files over 1,000 lines. `subscriptions_screen.dart` (2,046), `commissions_screen.dart` (1,940, 17 `_build` methods), `finance_dashboard_screen.dart` (1,747), `profile_screen.dart` (1,618). The mock data source (1,712 lines) is only split into files by entity; no values change. | High |
| 11 | Whole project | Phase 3: full analyze, two full test runs, DI and navigation reference check, diff review, final report | — |

**Why the later steps are high risk:** these files keep a lot of interlinked
state (filters, selection, sheets) in one `State` class. Extracting sections
means threading values and callbacks through correctly. A wrong callback
compiles fine but changes behavior. Their tests also already fail heavily in
the baseline (for example, 8 failures in `supervised_merchants_screen_test`
and 6 in `services_requests_review_screen_test`), so the tests can't fully
catch mistakes there. Those steps rely more on careful diff review.

**Expected scale:** roughly 79 files split (with D3 = b), about 250–350 new
widget files, and about 1,480 comment lines removed or rewritten. Steps 7–10
are each a large change set and should be reviewed as separate commits.

---

## 6. Things that will not change

- API endpoints, request bodies, response parsing, the token and refresh flow.
- Cubit states and transitions, DI registrations (only their imports may change).
- Navigation targets and route arguments, except where an entity replaces the fields copied out of it.
- Validation rules, calculations, mock data values, colors, sizes, paddings and text.
- `pubspec.yaml` and dependency versions. No new packages.
- Localization keys and all user-facing strings, including Arabic ones in code.

---

## 7. Known limits of this audit

- The parameter count only sees `this.x` fields in widget constructors. Plain named parameters (`String x`) aren't counted, so a few widgets may be missing from 2.3.
- "Unused" was decided by searching identifiers in `lib/` and `test/`. Code reached only through reflection or a string (none was found) would be missed. Each deletion is re-checked.
- Duplicated UI under different names (same layout, different class name) wasn't searched for systematically. It's checked file by file during each step.

---

## 8. Test baseline detail

Run 1 failures by test file (88 total):

| Failures | Test file |
|---:|---|
| 11 | `test/app/overflow_test.dart` |
| 8 | `test/features/merchants/supervised_merchants_screen_test.dart` |
| 7 | `test/features/products/product_ads_review_screen_test.dart` |
| 7 | `test/features/merchants/merchants_screen_test.dart` |
| 6 | `test/features/services_supervisor/services_requests_review_screen_test.dart` |
| 5 | `test/features/services_supervisor/services_complaints_screen_test.dart` |
| 4 | `test/features/services_supervisor/services_supervisor_profile_screen_test.dart` |
| 4 | `test/features/finance/frozen_requests_widget_test.dart` |
| 4 | `test/features/finance/expense_request_data_source_test.dart` |
| 3 | `test/features/wasalny_supervisor/wasalny_complaints_api_data_source_test.dart` |
| 3 | `test/features/products/product_supervisor_profile_screen_test.dart` |
| 3 | `test/features/products/product_reports_screen_test.dart` |
| 3 | `test/features/products/product_promotions_screen_test.dart` |
| 3 | `test/features/finance/bank_reconciliation_widget_test.dart` |
| 2 | `test/features/products/product_supervisor_wallet_screen_test.dart` |
| 2 | `test/features/products/product_supervisor_tools_test.dart` |
| 2 | `test/features/merchants/merchant_profile_preferences_test.dart` |
| 2 | `test/features/finance/expense_request_widget_test.dart` |
| 1 each | `merchants_di_test`, `merchant_workflows_test`, `merchant_wallet_screen_test`, `merchant_financial_requests_screen_test`, `finance_instruction_test`, `bank_account_edit_request_widget_test`, `managed_account_suspension_test`, `no_hardcoded_colors_test`, `app_launch_splash_test` |

Run 2 is compared against run 1 before Phase 2 starts. Tests that differ
between the two runs are marked flaky and ignored for regression checks.

---

## Appendix A.1 — Every file over 300 lines

Risk: **High** means over 1,000 lines, **Medium** 500–1,000, **Low** 300–500.
"Tests reference it" means the file's first public class is named in a test.

#### `lib/core`

| Lines | File | Largest class (lines) | `_build*` methods | Arabic comments | Tests reference it | Risk |
|---:|---|---|---:|---:|:-:|:-:|
| 946 | `core/icons/app_glyph.dart` | `_Pens (751)` | 0 | 16 | no | Medium |
| 536 | `core/widgets/motion_icon.dart` | `_MotionIconState (427)` | 0 | 39 | yes | Medium |
| 473 | `core/theme/app_theme_switcher.dart` | `_MenuItem (141)` | 0 | 0 | no | Low |
| 468 | `core/di/injection_container.dart` | `top-level code` | 0 | 14 | no | Low |
| 459 | `core/widgets/motion.dart` | `_CountTextBodyState (118)` | 0 | 25 | no | Low |
| 459 | `core/widgets/app_launch_splash.dart` | `_AppLaunchSplashState (181)` | 0 | 20 | yes | Low |
| 455 | `core/widgets/full_data_view.dart` | `_FullDataScreenState (109)` | 0 | 2 | no | Low |
| 438 | `core/theme/app_palette.dart` | `AppPalette (431)` | 0 | 0 | yes | Low |
| 389 | `core/widgets/rolling_app_bar.dart` | `_RollingAppBarState (194)` | 1 | 19 | no | Low |
| 330 | `core/payments/payment_method_store.dart` | `PaymentMethodStore (261)` | 0 | 0 | yes | Low |
| 329 | `core/theme/app_colors.dart` | `AppColorSet (202)` | 0 | 13 | yes | Low |
| 312 | `core/widgets/pinwheel_mark.dart` | `_PinwheelSim (104)` | 0 | 12 | no | Low |
| 303 | `core/network/api_endpoints.dart` | `ApiEndpoints (299)` | 0 | 31 | no | Low |
| 302 | `core/widgets/scroll_fx.dart` | `_RenderScrollFx (243)` | 0 | 36 | no | Low |

#### `lib/app`

| Lines | File | Largest class (lines) | `_build*` methods | Arabic comments | Tests reference it | Risk |
|---:|---|---|---:|---:|:-:|:-:|
| 405 | `app/navigation/wasalny_supervisor_tabs_shell.dart` | `_WasalnySupervisorTabsShellState (290)` | 1 | 13 | no | Low |
| 359 | `app/app.dart` | `_BarwahAppState (211)` | 2 | 13 | yes | Low |
| 332 | `app/navigation/admin_tabs_shell.dart` | `_AdminTabsShellState (286)` | 0 | 14 | no | Low |
| 328 | `app/navigation/services_supervisor_tabs_shell.dart` | `_ServicesSupervisorTabsShellState (248)` | 0 | 12 | yes | Low |
| 304 | `app/navigation/product_supervisor_tabs_shell.dart` | `_ProductSupervisorTabsShellState (263)` | 0 | 12 | yes | Low |

#### `lib/features/auth`

| Lines | File | Largest class (lines) | `_build*` methods | Arabic comments | Tests reference it | Risk |
|---:|---|---|---:|---:|:-:|:-:|
| 418 | `features/auth/presentation/widgets/login_form_card.dart` | `_LoginFormCardState (128)` | 0 | 9 | no | Low |
| 371 | `features/auth/presentation/screens/forgot_password_screen.dart` | `_ForgotPasswordScreenState (261)` | 0 | 0 | no | Low |
| 356 | `features/auth/presentation/widgets/login_animations.dart` | `_LoginBackdropPainter (217)` | 0 | 0 | no | Low |

#### `lib/features/wasalny_supervisor`

| Lines | File | Largest class (lines) | `_build*` methods | Arabic comments | Tests reference it | Risk |
|---:|---|---|---:|---:|:-:|:-:|
| 1682 | `features/wasalny_supervisor/presentation/screens/wasalny_complaints_screen.dart` | `_WasalnyComplaintDetailsScreen (381)` | 1 | 7 | no | High |
| 948 | `features/wasalny_supervisor/presentation/screens/wasalny_requests_screen.dart` | `_WasalnyRequestDetailsScreenState (341)` | 0 | 10 | no | Medium |
| 868 | `features/wasalny_supervisor/presentation/screens/wasalny_ad_details_screen.dart` | `WasalnyAdDetailsScreen (379)` | 0 | 1 | no | Medium |
| 850 | `features/wasalny_supervisor/presentation/screens/wasalny_ads_review_screen.dart` | `_WasalnyAdsReviewScreenState (296)` | 0 | 2 | no | Medium |
| 320 | `features/wasalny_supervisor/presentation/screens/wasalny_reports_screen.dart` | `_WasalnyReportsScreenState (246)` | 0 | 4 | no | Low |

#### `lib/features/messaging`

| Lines | File | Largest class (lines) | `_build*` methods | Arabic comments | Tests reference it | Risk |
|---:|---|---|---:|---:|:-:|:-:|
| 1340 | `features/messaging/presentation/screens/ad_owner_chat_screen.dart` | `_AdOwnerChatScreenState (1209)` | 0 | 10 | no | High |
| 1206 | `features/messaging/presentation/screens/account_conversations_screen.dart` | `_AccountConversationsScreenState (752)` | 0 | 10 | no | High |
| 512 | `features/messaging/presentation/widgets/chat_media.dart` | `_ChatMediaPreviewScreenState (174)` | 0 | 0 | no | Medium |
| 313 | `features/messaging/presentation/screens/server_notifications_screen.dart` | `_ServerNotificationsScreenState (242)` | 0 | 4 | no | Low |

#### `lib/features/admin`

| Lines | File | Largest class (lines) | `_build*` methods | Arabic comments | Tests reference it | Risk |
|---:|---|---|---:|---:|:-:|:-:|
| 1188 | `features/admin/presentation/screens/admin/admin_users_screen.dart` | `_AdminUsersScreenState (934)` | 0 | 1 | no | High |
| 927 | `features/admin/presentation/screens/admin/admin_finance_screen.dart` | `_AdminFinanceScreenState (900)` | 0 | 5 | no | Medium |
| 655 | `features/admin/presentation/widgets/admin_widgets.dart` | `AdminFilterBar (140)` | 0 | 6 | no | Medium |
| 648 | `features/admin/presentation/screens/puse/puse_tools_screens.dart` | `_PuseMarketingScreenState (202)` | 0 | 5 | no | Medium |
| 616 | `features/admin/data/datasources/admin_request_store.dart` | `AdminRequestStore (592)` | 0 | 23 | yes | Medium |
| 596 | `features/admin/presentation/widgets/admin_request_widgets.dart` | `AdminRequestCard (503)` | 0 | 3 | no | Medium |
| 593 | `features/admin/presentation/screens/admin/admin_overview_screen.dart` | `_AdminOverviewScreenState (335)` | 0 | 2 | no | Medium |
| 564 | `features/admin/presentation/widgets/admin_extra_widgets.dart` | `AdminTopBar (156)` | 0 | 6 | no | Medium |
| 397 | `features/admin/presentation/screens/admin/admin_audit_screen.dart` | `_AdminAuditScreenState (345)` | 0 | 3 | no | Low |
| 383 | `features/admin/presentation/screens/admin/admin_account_settings_screen.dart` | `_AdminAccountSettingsScreenState (363)` | 0 | 3 | no | Low |
| 359 | `features/admin/presentation/screens/admin/admin_subscriptions_screen.dart` | `_AdminSubscriptionsScreenState (340)` | 0 | 1 | no | Low |
| 344 | `features/admin/presentation/widgets/admin_head_form_sheet.dart` | `_AdminHeadFormSheetState (313)` | 0 | 6 | no | Low |
| 305 | `features/admin/presentation/screens/puse/puse_catalog_screen.dart` | `_PuseCatalogScreenState (287)` | 0 | 4 | no | Low |

#### `lib/features/head_supervisor`

| Lines | File | Largest class (lines) | `_build*` methods | Arabic comments | Tests reference it | Risk |
|---:|---|---|---:|---:|:-:|:-:|
| 1346 | `features/head_supervisor/presentation/screens/head_supervisor_supervisor_details_screen.dart` | `_HeadSupervisorSupervisorDetailsScreenState (616)` | 0 | 18 | no | High |
| 1238 | `features/head_supervisor/presentation/screens/head_supervisor_supervisors_screen.dart` | `_HeadSupervisorSupervisorsScreenState (684)` | 0 | 8 | no | High |
| 1008 | `features/head_supervisor/presentation/screens/head_supervisor_overview_screen.dart` | `_HeadSupervisorOverviewScreenState (285)` | 1 | 4 | no | High |
| 696 | `features/head_supervisor/presentation/widgets/profile/profile_cards.dart` | `ProfileCard (86)` | 0 | 2 | no | Medium |
| 576 | `features/head_supervisor/presentation/screens/head_supervisor_market_branches_screen.dart` | `_BranchFormSheetState (242)` | 0 | 3 | no | Medium |
| 539 | `features/head_supervisor/presentation/widgets/complaints/complaint_link_widgets.dart` | `_CompensationSheetState (132)` | 0 | 8 | no | Medium |
| 533 | `features/head_supervisor/presentation/widgets/wallet/wallet_cards.dart` | `WalletAmountCard (86)` | 0 | 3 | no | Medium |
| 500 | `features/head_supervisor/presentation/screens/head_supervisor_merchant_assignment_screen.dart` | `_HeadSupervisorMerchantAssignmentScreenState (463)` | 0 | 5 | no | Low |
| 496 | `features/head_supervisor/data/datasources/head_supervisor_api_data_source.dart` | `HeadSupervisorApiDataSource (482)` | 0 | 30 | no | Low |
| 482 | `features/head_supervisor/presentation/screens/head_supervisor_radius_settings_screen.dart` | `_HeadSupervisorRadiusSettingsScreenState (311)` | 0 | 8 | no | Low |
| 433 | `features/head_supervisor/presentation/screens/head_supervisor_profile_screen.dart` | `_ProfileBodyState (341)` | 0 | 6 | no | Low |
| 415 | `features/head_supervisor/presentation/widgets/head_merchant_case_sheet.dart` | `_HeadMerchantCaseSheetState (276)` | 0 | 3 | no | Low |
| 414 | `features/head_supervisor/presentation/screens/head_supervisor_merchant_commission_screen.dart` | `_HeadSupervisorMerchantCommissionScreenState (378)` | 0 | 3 | no | Low |
| 407 | `features/head_supervisor/presentation/widgets/review/review_cards.dart` | `ReviewSupervisorDecisionCard (105)` | 0 | 2 | no | Low |
| 376 | `features/head_supervisor/presentation/widgets/complaints/unban_investigation_sheet.dart` | `_UnbanInvestigationSheetState (237)` | 0 | 3 | no | Low |
| 364 | `features/head_supervisor/presentation/widgets/head_supervisor_escalations_panel.dart` | `_HeadSupervisorEscalationsPanelState (213)` | 0 | 6 | no | Low |
| 356 | `features/head_supervisor/presentation/widgets/head_supervisor_broadcast_sheet.dart` | `_HeadSupervisorBroadcastSheetState (306)` | 0 | 2 | no | Low |
| 346 | `features/head_supervisor/presentation/widgets/head_supervisor_edit_permissions_sheet.dart` | `_HeadSupervisorEditPermissionsSheetState (126)` | 0 | 1 | no | Low |
| 342 | `features/head_supervisor/presentation/widgets/head_supervisor_add_supervisor_sheet.dart` | `_HeadSupervisorAddSupervisorSheetState (131)` | 0 | 4 | no | Low |
| 332 | `features/head_supervisor/presentation/screens/head_supervisor_request_review_screen.dart` | `_HeadSupervisorRequestReviewScreenState (304)` | 0 | 3 | no | Low |
| 330 | `features/head_supervisor/presentation/widgets/complaints/summon_supervisor_sheet.dart` | `_SummonSupervisorSheetState (247)` | 0 | 3 | no | Low |
| 319 | `features/head_supervisor/presentation/screens/head_supervisor_wallet_screen.dart` | `_WalletBodyState (234)` | 0 | 4 | no | Low |

#### `lib/features/products`

| Lines | File | Largest class (lines) | `_build*` methods | Arabic comments | Tests reference it | Risk |
|---:|---|---|---:|---:|:-:|:-:|
| 1783 | `features/products/presentation/screens/product_supervisor_profile_screen.dart` | `_ProductSupervisorProfileScreenState (1718)` | 10 | 9 | yes | High |
| 1438 | `features/products/presentation/screens/product_promotions_screen.dart` | `_ProductPromotionsScreenState (912)` | 3 | 12 | yes | High |
| 1212 | `features/products/presentation/screens/product_ads_review_screen.dart` | `_ProductAdsReviewScreenState (1189)` | 5 | 5 | yes | High |
| 1168 | `features/products/presentation/screens/product_ad_full_details_screen.dart` | `_ProductAdFullDetailsScreenState (1133)` | 0 | 0 | yes | High |
| 1159 | `features/products/presentation/screens/product_reports_screen.dart` | `_ProductReportsScreenState (1097)` | 13 | 6 | yes | High |
| 1150 | `features/products/presentation/screens/product_supervisor_wallet_screen.dart` | `_ProductSupervisorWalletScreenState (677)` | 1 | 2 | yes | High |
| 804 | `features/products/presentation/screens/product_review_details_screen.dart` | `_ProductReviewDetailsScreenState (762)` | 0 | 3 | yes | Medium |
| 717 | `features/products/presentation/screens/product_supervisor_complaints_screen.dart` | `_ProductSupervisorComplaintsScreenState (598)` | 0 | 1 | no | Medium |
| 652 | `features/products/presentation/screens/vip_banners_screen.dart` | `_BannerFormState (327)` | 0 | 2 | no | Medium |
| 540 | `features/products/presentation/widgets/product_review_dialogs.dart` | `_SuspensionActionSheetState (378)` | 0 | 0 | no | Medium |
| 416 | `features/products/data/datasources/product_review_api_data_source.dart` | `ProductReviewApiDataSource (378)` | 0 | 13 | no | Low |
| 359 | `features/products/presentation/screens/auction_mismatch_reports_screen.dart` | `_AuctionMismatchReportsScreenState (305)` | 0 | 4 | no | Low |
| 322 | `features/products/presentation/controllers/product_review_cubit.dart` | `ProductReviewCubit (298)` | 0 | 11 | yes | Low |
| 309 | `features/products/data/datasources/product_escalation_store.dart` | `ProductEscalationStore (181)` | 0 | 2 | no | Low |
| 301 | `features/products/data/datasources/product_review_mock_data_source.dart` | `ProductReviewMockDataSource (297)` | 0 | 0 | yes | Low |

#### `lib/features/merchants`

| Lines | File | Largest class (lines) | `_build*` methods | Arabic comments | Tests reference it | Risk |
|---:|---|---|---:|---:|:-:|:-:|
| 1586 | `features/merchants/presentation/screens/merchant_details_screen.dart` | `_MerchantDetailsScreenState (1081)` | 9 | 8 | yes | High |
| 1569 | `features/merchants/presentation/screens/supervised_merchants_screen.dart` | `_SupervisedMerchantsContentState (1532)` | 14 | 3 | yes | High |
| 1442 | `features/merchants/presentation/screens/merchant_financial_requests_screen.dart` | `_MerchantFinancialRequestsScreenState (1260)` | 5 | 0 | yes | High |
| 1366 | `features/merchants/presentation/screens/merchant_profile_screen.dart` | `_MerchantProfileScreenState (1253)` | 7 | 1 | yes | High |
| 1156 | `features/merchants/data/datasources/merchants_mock_data_source.dart` | `MerchantsMockDataSource (1145)` | 0 | 18 | yes | High |
| 1138 | `features/merchants/presentation/screens/ads_management_screen.dart` | `_MerchantProductDetailsScreenState (249)` | 0 | 11 | no | High |
| 975 | `features/merchants/presentation/screens/advertisement_review_details_screen.dart` | `_AdvertisementReviewDetailsScreenState (639)` | 0 | 0 | no | Medium |
| 863 | `features/merchants/presentation/screens/merchant_wallet_screen.dart` | `_MerchantWalletScreenState (840)` | 8 | 0 | yes | Medium |
| 701 | `features/merchants/presentation/screens/merchant_escalations_screen.dart` | `_MerchantEscalationsScreenState (264)` | 0 | 0 | no | Medium |
| 647 | `features/merchants/presentation/screens/merchants_dashboard_screen.dart` | `_MerchantsDashboardScreenState (600)` | 0 | 5 | yes | Medium |
| 637 | `features/merchants/presentation/screens/merchant_server_escalations_screen.dart` | `_MerchantEscalationSheetState (219)` | 0 | 12 | no | Medium |
| 576 | `features/merchants/presentation/screens/merchant_supervisor_account_screen.dart` | `_MerchantSupervisorAccountScreenState (548)` | 0 | 1 | no | Medium |
| 532 | `features/merchants/presentation/screens/merchant_upgrade_requests_screen.dart` | `_MerchantUpgradeRequestsScreenState (503)` | 0 | 0 | no | Medium |
| 414 | `features/merchants/presentation/widgets/merchant_card.dart` | `MerchantCard (406)` | 1 | 0 | no | Low |

#### `lib/features/services_supervisor`

| Lines | File | Largest class (lines) | `_build*` methods | Arabic comments | Tests reference it | Risk |
|---:|---|---|---:|---:|:-:|:-:|
| 2328 | `features/services_supervisor/presentation/screens/services_requests_review_screen.dart` | `_ServicesRequestsReviewScreenState (903)` | 5 | 1 | yes | High |
| 1846 | `features/services_supervisor/presentation/screens/services_complaints_screen.dart` | `_ServicesComplaintsScreenState (748)` | 5 | 4 | yes | High |
| 1822 | `features/services_supervisor/presentation/screens/services_providers_screen.dart` | `_ProviderProfileScreenState (515)` | 10 | 5 | no | High |
| 1296 | `features/services_supervisor/presentation/screens/services_supervisor_wallet_screen.dart` | `_ServicesSupervisorWalletScreenState (827)` | 4 | 2 | yes | High |
| 1202 | `features/services_supervisor/presentation/screens/services_supervisor_profile_screen.dart` | `_ServicesSupervisorProfileScreenState (852)` | 7 | 9 | yes | High |
| 1185 | `features/services_supervisor/presentation/screens/provider_applications_screen.dart` | `_ApplicationCard (213)` | 0 | 12 | no | High |
| 1061 | `features/services_supervisor/presentation/screens/services_request_details_screen.dart` | `_ServicesRequestDetailsScreenState (810)` | 0 | 3 | no | High |
| 614 | `features/services_supervisor/presentation/screens/services_supervisor_account_screen.dart` | `_ServicesSupervisorAccountScreenState (438)` | 2 | 0 | yes | Medium |
| 453 | `features/services_supervisor/data/datasources/services_escalation_store.dart` | `ServicesEscalationStore (322)` | 0 | 3 | no | Low |
| 400 | `features/services_supervisor/presentation/screens/services_reports_screen.dart` | `_ServicesReportsScreenState (266)` | 0 | 2 | yes | Low |

#### `lib/features/finance`

| Lines | File | Largest class (lines) | `_build*` methods | Arabic comments | Tests reference it | Risk |
|---:|---|---|---:|---:|:-:|:-:|
| 2046 | `features/finance/presentation/screens/subscriptions_screen.dart` | `_SubscriptionsScreenState (2017)` | 8 | 4 | yes | High |
| 1940 | `features/finance/presentation/screens/commissions_screen.dart` | `_CommissionsDashboardState (932)` | 17 | 1 | no | High |
| 1747 | `features/finance/presentation/screens/finance_dashboard_screen.dart` | `_FinanceDashboardScreenState (1706)` | 4 | 12 | no | High |
| 1712 | `features/finance/data/datasources/finance_mock_data_source.dart` | `FinanceMockDataSource (1692)` | 0 | 5 | yes | High |
| 1618 | `features/finance/presentation/screens/profile_screen.dart` | `_ProfileScreenState (1363)` | 3 | 0 | yes | High |
| 1450 | `features/finance/presentation/screens/merchant_withdrawals_screen.dart` | `_MerchantWithdrawalsScreenState (1416)` | 4 | 2 | yes | High |
| 1442 | `features/finance/presentation/screens/supervisor_withdrawals_screen.dart` | `_SupervisorWithdrawalsScreenState (1407)` | 4 | 2 | yes | High |
| 1404 | `features/finance/presentation/screens/bank_reconciliation_screen.dart` | `_BankReconciliationScreenState (1367)` | 13 | 4 | yes | High |
| 1388 | `features/finance/presentation/screens/expenses_management_screen.dart` | `_ExpensesManagementScreenState (1330)` | 6 | 2 | yes | High |
| 1276 | `features/finance/presentation/screens/bank_accounts_screen.dart` | `_BankAccountsScreenContentState (1022)` | 7 | 13 | yes | High |
| 1248 | `features/finance/presentation/screens/withdrawal_requests_screen.dart` | `_WithdrawalRequestsScreenState (1205)` | 1 | 2 | no | High |
| 1244 | `features/finance/presentation/screens/department_wallet_screen.dart` | `_DepartmentWalletScreenState (1219)` | 2 | 0 | yes | High |
| 1220 | `features/finance/presentation/screens/edit_matrix_screen.dart` | `_EditMatrixScreenState (1198)` | 1 | 0 | yes | High |
| 1102 | `features/finance/presentation/screens/settlements_screen.dart` | `_SettlementsScreenState (1019)` | 11 | 0 | no | High |
| 1044 | `features/finance/presentation/screens/frozen_requests_screen.dart` | `_FrozenRequestsScreenState (1017)` | 3 | 1 | yes | High |
| 1013 | `features/finance/presentation/screens/audit_screen.dart` | `_AuditScreenState (726)` | 9 | 0 | no | High |
| 749 | `features/finance/data/repositories/finance_repository_impl.dart` | `FinanceRepositoryImpl (731)` | 0 | 1 | yes | Medium |
| 702 | `features/finance/presentation/screens/transaction_history_screen.dart` | `_TransactionHistoryScreenState (674)` | 3 | 0 | yes | Medium |
| 696 | `features/finance/presentation/screens/financial_activity_log_screen.dart` | `_FinancialActivityLogScreenState (659)` | 0 | 2 | no | Medium |
| 692 | `features/finance/presentation/screens/settlement_details_screen.dart` | `_SettlementDetailsScreenState (640)` | 7 | 0 | no | Medium |
| 661 | `features/finance/presentation/widgets/finance_navigation.dart` | `FinanceBottomNavigationBar (182)` | 0 | 7 | yes | Medium |
| 657 | `features/finance/presentation/screens/personal_withdrawal_methods_screen.dart` | `_PersonalWithdrawalMethodsScreenState (634)` | 1 | 2 | no | Medium |
| 574 | `features/finance/presentation/widgets/new_settlement_bottom_sheet.dart` | `_NewSettlementBottomSheetState (314)` | 0 | 0 | no | Medium |
| 513 | `features/finance/presentation/widgets/withdraw_bottom_sheet.dart` | `_WithdrawBottomSheetState (490)` | 8 | 0 | no | Medium |
| 484 | `features/finance/presentation/screens/finance_admin_desk_screen.dart` | `_FinanceAdminDeskScreenState (459)` | 2 | 3 | no | Low |
| 400 | `features/finance/presentation/widgets/finance_dialogs.dart` | `FinanceDialogs (392)` | 0 | 5 | no | Low |
| 358 | `features/finance/presentation/widgets/withdrawal_request_details_sheet.dart` | `_WithdrawalRequestDetailsSheet (269)` | 0 | 1 | no | Low |

## Appendix A.2 — Widgets with 7–9 constructor fields

| Fields | Widget | Location |
|---:|---|---|
| 9 | `_WasalnyAdCard` | `features/wasalny_supervisor/presentation/screens/wasalny_ads_review_screen.dart:447` |
| 9 | `_LabeledInput` | `features/finance/presentation/widgets/new_settlement_bottom_sheet.dart:469` |
| 9 | `HeadSupervisorEditPermissionsSheet` | `features/head_supervisor/presentation/widgets/head_supervisor_edit_permissions_sheet.dart:84` |
| 9 | `AdOwnerChatScreen` | `features/messaging/presentation/screens/ad_owner_chat_screen.dart:46` |
| 8 | `_SupervisorActionsCard` | `features/head_supervisor/presentation/screens/head_supervisor_supervisor_details_screen.dart:1064` |
| 8 | `_ActionButton` | `features/head_supervisor/presentation/screens/head_supervisor_supervisors_screen.dart:1146` |
| 8 | `WalletInputField` | `features/head_supervisor/presentation/widgets/wallet/wallet_cards.dart:237` |
| 8 | `FinancePageAppBar` | `features/finance/presentation/widgets/finance_navigation.dart:30` |
| 8 | `AdminTopBar` | `features/admin/presentation/widgets/admin_extra_widgets.dart:359` |
| 8 | `AdminCollectionView` | `features/admin/presentation/widgets/admin_collection_view.dart:60` |
| 7 | `_SupervisorCard` | `features/head_supervisor/presentation/screens/head_supervisor_supervisors_screen.dart:861` |
| 7 | `_PartyContact` | `features/wasalny_supervisor/presentation/screens/wasalny_complaints_screen.dart:1619` |
| 7 | `_NoteSheet` | `features/head_supervisor/presentation/widgets/complaints/complaint_link_widgets.dart:451` |
| 7 | `ReviewSupervisorDecisionCard` | `features/head_supervisor/presentation/widgets/review/review_cards.dart:69` |
| 7 | `MerchantSearchFilterBar` | `features/merchants/presentation/widgets/merchant_search_filter_bar.dart:17` |
| 7 | `LoginScreen` | `features/auth/presentation/screens/login_screen.dart:31` |
