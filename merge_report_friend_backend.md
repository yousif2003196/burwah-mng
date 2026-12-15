# تقرير دمج باك اند صاحبك في الباك اند بتاعنا

- **بتاعنا (اللي اتعدل):** `E:\شغل\backend\Browah` (فرع `security-fixes`، من غير commit ولا تغيير فروع)
- **بتاع صاحبك (للقراية بس، ما اتلمسش):** `E:\عقودات الشركة\Browah`
- **النسخة الاحتياطية:** `E:\شغل\backend\Browah_backup_before_merge_20261215_025215\`
- **التاريخ:** 2026-12-15

## 1. الأساس المستخدم في المقارنة

- النسختين على نفس الـ commit (`9be257e EditUsedAdmin`)، والاتنين فيهم نفس التعديلات غير المتسجلة تقريبًا (~570 ملف). يعني صاحبك أخد **نسخة من الشجرة بتاعتنا يوم 14-12 حوالي الساعة 5–8 الصبح** وكمّل عليها. فالـ HEAD مش هو الأساس الصح.
- حدّدت مين غيّر إيه بتواريخ تعديل الملفات + لقطة `.claude_tmp/backend.tgz` (14-12 الساعة 09:34):
  - التعديلات اللي عملها صاحبك كلها في ملفات تاريخها من **14-12 الساعة 17:36** لحد **15-12 الساعة 01:48**.
  - ملفاتنا المقابلة ليها ما اتعدلتش بعد ما هو أخد النسخة (اتأكدت إنها زي اللقطة بالظبط)، فأخدت نسخته منها كاملة.
  - الملفات اللي نسخته فيها أقدم (تاريخها قبل ما ياخد النسخة) هي تعديلات **إحنا** اللي عملناها بعد كده، فسبتها زي ما هي.
- ملف الـ snapshot بتاع EF الوحيد اللي اتعدل من الناحيتين، وعملت فيه دمج 3-way على أساس لقطة `backend.tgz` (الـ snapshot فيها بتاريخ 11-12، يعني نفس اللي كان عنده لما أخد النسخة).

## 2. التعديلات اللي عملها صاحبك (واتطبقت كلها)

| الملف | اللي اتغير |
|---|---|
| `Berwah.DAL/Repository/Repository.cs` | تنظيف للـ repository العام؛ `GetAllAsync`/`CountAsync`/`AnyAsync` بقوا `AsNoTracking`، وفيه nullable annotations |
| `Repository/AdPlaceScope.cs` | تنسيق بس (وشال تعليق) |
| `Repository/AdminRepository.cs` | فلترة رؤساء الإشراف بقت case-insensitive؛ `GetOrCreateAppControlSettingAsync` بقى جوه transaction عشان ما يتعملش صفين |
| `Repository/BossOfSupervisorRepository.cs` | `AsNoTracking` في الإحصائيات؛ حدود لفرق التوقيت وحجم الصفحة (`take`)؛ البحث بالرقم بقى مقارنة int؛ متوسط وقت المراجعة بيتحسب في SQL؛ `RevokeSessionsAsync` جوه transaction |
| `Repository/CategoryRepository.cs` | حدود للصفحة وحجمها (أقصى 100)؛ `Include(Specifications)` بدل query لكل إعلان (حل مشكلة N+1)؛ ترتيب ثابت لإعلانات الأدمن |
| `Repository/FinancialSupervisorRepository.cs` | transactions حوالين قرارات الاشتراكات/التسويات/العمليات المجمدة/التحقق من الحساب البنكي/سحب أرباح المالك؛ قص الملاحظات لـ 400 حرف والبحث لـ 100؛ عدّ طلبات الاشتراك بقى في SQL؛ الـ ReferenceCode بتاع سحب الأرباح بقى فيه رقم الشخص اللي عمل العملية |
| `Repository/HomeRepository.cs` | حد أقصى للعدد؛ استبعاد التجار المحذوفين؛ تحقق من المدخلات وقصها؛ تنسيق |
| `Repository/IRepository/ISupervisorForMerchantRepository.cs` | parameter اختياري جديد `int? supervisorId` في 5 methods (عشان يحصر النتايج في نطاق المشرف) |
| `Repository/SupervisorForMerchantRepository.cs` | تطبيق الحصر ده (المشرف يشوف تجّاره/معاملاتهم بس) |
| `Repository/MerchantRepository.cs` | استبعاد التجار المجمدين/المحذوفين والمناديب المحذوفين؛ تحميل منتجات المنيو في query واحدة؛ حماية من null |
| `Repository/NotificationRepository.cs` | حد للصفحة (1–100)؛ حماية من null |
| `Repository/PaymentRepository.cs` | `AsNoTracking` في استعلامات المحفظة |
| `Repository/PaymobRepository.cs` | تحقق من المدخلات + توحيد `kind` (trim/lowercase) + transaction في `RecordReversalAsync` |
| `Repository/ProductRepository.cs` | قص البحث؛ حد 100 نتيجة؛ حد للعدد |
| `Repository/SupervisorForAdRepository.cs`، `SupervisorForSRRepository.cs`، `SupervisorUsedRepository.cs`، `SupporterRepository.cs` | نفس النوع: `AsNoTracking`، حدود للصفحات، تحقق من المدخلات وقصها |
| `Migrations/20261214153647_EditAdminApp.cs` (+Designer) | **migration جديد**: بيضيف أعمدة `SupervisorAddRequests` (AllowShared, CityIds, Email, ExtraAreas, FullName, GovernorateId, PasswordHash, Permissions, Phone)، وأعمدة الكوبون/الخصم في `Orders`، و`CustodyDeposits` (DepositorKind, Note, ReceiptUrls)، وجدول `Coupons` |
| `Migrations/20261214234607_editforsql.cs` (+Designer) | **migration فاضي** (Up/Down فاضيين)؛ معمول عشان يزامن الـ snapshot بس |
| `Migrations/ApplicationDbContextModelSnapshot.cs` | اتعمله regenerate كامل (فيه الكوبونات وطلبات إضافة المشرفين وأعمدة التصعيد وإعدادات التطبيق... إلخ) |
| `GoGreen/Properties/PublishProfiles/site91308-WebDeploy2.pubxml.user` | سجل النشر بس، وبيقول إنه **نشر على السيرفر يوم 14-12 الساعة 18:00 ويوم 15-12 الساعة 01:48** |

**صاحبك ما غيّرش** أي ملف في Models أو DTO أو Controllers أو Services أو `Program.cs` أو `appsettings*.json`. وما ضافش أي إعدادات جديدة.

## 3. اللي اتدمج تلقائي

- **اتاخدت نسخة صاحبك (19 ملف):** الـ 18 ملف repository اللي فوق + `pubxml.user`.
- **اتنسخوا كملفات جديدة (4):** `20261214153647_EditAdminApp.cs/.Designer.cs`، `20261214234607_editforsql.cs/.Designer.cs`.
- **دمج 3-way من غير تعارض (ملف واحد):** `ApplicationDbContextModelSnapshot.cs` = نسخة صاحبك + العمود بتاعنا `Tickets.AttachmentUrls` (من migration التذاكر بتاعنا). اتأكدت إن الأعمدة اللي كانت شكلها "اتشالت" اتنقلت مكانها بس (ترتيب أبجدي) وما ضاعتش.
- **اتسابوا بنسختنا (تعديلاتنا بعد ما هو أخد النسخة، وهو ما عدّلش فيهم):** `SupporterService`، `GeneralMarketStores`، `ApplicationDbContext`، DTOs التذاكر، `Ticket`، `AdminPlatformController`، `AdminUsersController`، `AirportTripsController`، `BossOfSupervisorController`، `CourierReviewController`، `FinanceControlsController`، `MerchantLocationChangeController`، `NotificationController`، `OrderController`، `ProviderApplicationController`، `ScopeRequestsController`، `SupporterController`، كل partials بتاعة `TrafficManagerController`، `WasalnySupervisorController`، `Program.cs`، `BossOperationsService`، `SupervisorAccounts`، وكل الملفات الجديدة بتاعتنا (AdminPin، GeneralMarketCategories، AdminAccountController، AdminPromotedNotificationsController، SocialLinks، migrations التذاكر/الـ PIN/التصنيفات، sql/*).
- `appsettings*.json` نفسها بالظبط في النسختين، فما اتلمستش.

## 4. تعارضات حقيقية مستنية قرار

**مفيش تعارض في الكود**، ما فيش ملف اتعدل من الناحيتين غير الـ snapshot، ودمجه طلع نضيف. بس فيه نقط محتاجة قرار أو مراجعة:

1. **migration `EditAdminApp` ممكن تعمل أعمدة مكررة.** كل اللي بتضيفه موجود أصلًا في سكريبتات SQL بتاعتنا (`sql/coupons_free_delivery.sql`، `sql/courier_custody_deposits.sql`، `sql/supervisor_add_request_details.sql`). لو السكريبتات دي اتشغلت على الداتابيز وصاحبك **ما سجّلش** `20261214153647_EditAdminApp` في `__EFMigrationsHistory`، يبقى `dotnet ef database update` هيقع بـ duplicate column. (الـ migration الفاضي `editforsql` بيلمّح إنه طبّقها على الداتابيز.) **قبل أي `database update` اسأله أو بُص في `__EFMigrationsHistory`.**
2. **الـ `Down()` في `EditAdminApp` مش متطابق مع الـ `Up()`.** الـ Down بيمسح أعمدة `SupervisorEscalations.Admin*/Assigned*` وأعمدة `AppControlSettings.*/…SectionEnabled/Management*`، والـ Up ما ضافهمش (هو شالهم من الـ Up بإيده). لو حد عمل rollback للـ migration ده، هيمسح أعمدة بتاعة `AdminEscalationsReassign` و`sql/app_control_settings.sql`. سبته زي ما هو، ومحتاج تصليح (يتشالوا من الـ Down).
3. **ترتيب الـ migrations:** `EditAdminApp (14-12 15:36)` ← بتاعنا `AdminPinCredentials (18:00)` ← `GeneralMarketCategories (20:00)` ← بتاعه `editforsql (23:46)` ← بتاعنا `TicketAttachments (15-12 01:00)`. مفيش IDs مكررة ولا أعمدة متداخلة بينهم. الـ migrations الـ 3 بتاعتنا (من غير Designer) لسه مش في الـ snapshot، والوضع ده كان كده قبل الدمج.
4. **حاجات تتراجع في سلوك الكود (مش تعارض، بس خلي بالك):**
   - `Repository.GetAllAsync` بقى `AsNoTracking`. أي كود بياخد entities منه ويعدّل فيها ويعمل `SaveChanges` التعديل مش هيتحفظ. فيه استخدام واحد بس دلوقتي (`AdvertisementService.GetAllFeedAsync`، للقراية بس)، فمفيش مشكلة حاليًا.
   - transactions جديدة في `FinancialSupervisorRepository` و`PaymobRepository` و`AdminRepository.GetOrCreateAppControlSettingAsync` و`BossOfSupervisorRepository.RevokeSessionsAsync`. لو حاجة نادتهم من جوه transaction شغالة على نفس الـ DbContext هيرمي خطأ. ما لقيتش حالة كده دلوقتي (`PaymobService` بينادي `RecordReversalAsync` من بره الـ transaction بتاعه)، ومفيش `EnableRetryOnFailure`.
   - صاحبك شال تعليقات عربي كتير من ملفات الـ repository.
   - صاحبك نشر نسخته على السيرفر، فالسيرفر شغال دلوقتي من غير تعديلاتنا بتاعة 14-12 بعد الضهر و15-12.

## 5. نتيجة البيلد

`dotnet build GoGreen.sln` (SDK 9.0.100 حسب global.json): **1 error، 301 warning.**

```
GoGreen/Controllers/GeneralMarketCategoriesController.cs(210,32): error CS1061:
'Product' does not contain a definition for 'IsDeleted'
```

- الخطأ ده **مش من الدمج**: الملف ده بتاعنا لوحدنا وما اتلمسش، و`Product.cs` ما اتلمسش (فيه `IsActive` بس، مفيش `IsDeleted`)، فالخطأ كان موجود قبل الدمج. مشاريع `Berwah.Models` و`Berwah.DAL` (فيه كل ملفات صاحبك) و`Berwah.BL` اتبنوا من غير أخطاء.
- الحل المحتمل: `!p.IsDeleted` ← `p.IsActive`، أو إن المنتجات المتوقفة تتحسب. ما غيرتوش لأنه مش من الدمج والقرار ليك.

## 6. التراجع

- النسخة الاحتياطية: `E:\شغل\backend\Browah_backup_before_merge_20261215_025215\` فيها نسختنا الأصلية من الـ 20 ملف اللي اتغيروا (بنفس المسارات). عشان ترجعهم انسخهم فوق المشروع.
- الـ 4 ملفات migration الجديدة مكتوبين في `NEW_FILES_ADDED_BY_MERGE.txt` جوه النسخة الاحتياطية. امسحهم عشان تتراجع.
- ما عملتش أي commit ولا stash ولا checkout، وما عدلتش أي حاجة في فولدر صاحبك.
