import 'package:barwah_app/core/auth/review_timer.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:barwah_app/core/widgets/full_data_view.dart';
import 'package:barwah_app/features/services_supervisor/data/datasources/services_request_api_data_source.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/app_snack_bar.dart';
import 'package:barwah_app/features/services_supervisor/data/datasources/service_provider_catalog.dart';
import 'package:barwah_app/features/services_supervisor/domain/entities/service_provider.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/request_details/request_details_parts.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/request_details/request_details_request_header.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/request_details/request_details_service_work_card.dart';

class ServicesRequestDetailsScreen extends StatefulWidget {
  final String reference;
  final String service;
  final String provider;
  final String description;
  final String location;
  final String requestedAt;
  final String phone;
  final String price;
  final String diagnosticFee;
  final String workFee;
  final List<String> photoUrls;
  final ServiceProvider? assignedProvider;
  final Future<bool> Function(ServiceProvider) onAssign;
  final IconData icon;
  final String initialCategory;
  final Future<bool> Function() onConfirm;

  /// When connected to the server: sends the clarification request to the
  /// requester.
  final Future<bool> Function(String message)? onRequestInfo;

  /// When connected to the server: the real categories and saving the category.
  final Future<List<ServicesCategoryOption>> Function()? loadCategoryOptions;
  final Future<bool> Function(int subCategoryId)? onSaveCategory;

  /// When connected to the server: the "all data" path (request + customer +
  /// service provider).
  final String? fullDataPath;

  const ServicesRequestDetailsScreen({
    this.fullDataPath,
    super.key,
    required this.reference,
    required this.service,
    required this.provider,
    required this.description,
    required this.location,
    required this.requestedAt,
    required this.phone,
    required this.price,
    required this.diagnosticFee,
    required this.workFee,
    this.photoUrls = const [],
    this.assignedProvider,
    required this.onAssign,
    required this.icon,
    required this.initialCategory,
    required this.onConfirm,
    this.onRequestInfo,
    this.loadCategoryOptions,
    this.onSaveCategory,
  });

  @override
  State<ServicesRequestDetailsScreen> createState() =>
      _ServicesRequestDetailsScreenState();
}

class _ServicesRequestDetailsScreenState
    extends State<ServicesRequestDetailsScreen> {
  final _additionalInfoController = TextEditingController();
  RequestDetailsServiceCategory? _selectedCategory;
  ServiceProvider? _selectedProvider;
  bool _requiresPhotos = false;
  bool _isEvening = true;
  List<ServicesCategoryOption> _categoryOptions = const [];
  int? _selectedOptionId;

  @override
  void initState() {
    super.initState();
    _selectedCategory = RequestDetailsServiceCategory.values.byName(widget.initialCategory);
    _selectedProvider = widget.assignedProvider;
    ReviewTimer.open('service', widget.reference);
    _loadCategoryOptions();
  }

  Future<void> _loadCategoryOptions() async {
    final load = widget.loadCategoryOptions;
    if (load == null) return;
    try {
      final options = await load();
      if (!mounted) return;
      setState(() {
        _categoryOptions = options;
        final current = options.where((o) => o.isCurrent);
        _selectedOptionId = current.isNotEmpty ? current.first.id : null;
      });
    } catch (error) {
      debugPrint('Category options load failed: $error');
    }
  }

  @override
  void dispose() {
    _additionalInfoController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isArabic = l10n.localeName.startsWith('ar');

    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: AppColors.scaffold,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.ink,
          elevation: 0,
          centerTitle: true,
          title: Text(
            l10n.servicesDetailsTitle,
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
          leading: IconButton(
            tooltip: l10n.servicesBackToRequests,
            onPressed: () => Navigator.of(context).maybePop(),
            icon: MotionIcon(
              isArabic ? Icons.arrow_forward : Icons.arrow_back,
              color: AppColors.ink,
            ),
          ),
          actions: [
            Padding(
              padding: EdgeInsetsDirectional.only(end: 14),
              child: CircleAvatar(
                radius: 16,
                backgroundColor: AppColors.primaryDark,
                child:
                    MotionIcon(Icons.person_outline, color: Colors.white, size: 18),
              ),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 92),
          children: [
            if (widget.fullDataPath != null) ...[
              FullDataScreen.button(
                context,
                kind: FullDataKind.service,
                path: widget.fullDataPath!,
                label: 'عرض كل البيانات (الخدمة والعميل ومقدّم الخدمة)',
              ),
              const SizedBox(height: 14),
            ],
            ScrollFx(child: RequestDetailsRequestHeader(l10n: l10n, isArabic: isArabic, requestedAt: widget.requestedAt, reference: widget.reference, provider: widget.provider, service: widget.service, icon: widget.icon, openContact: _openContact, phone: widget.phone)),
            const SizedBox(height: 14),
            ScrollFx(child: RequestDetailsCostCard(l10n: l10n, price: widget.price, diagnosticFee: widget.diagnosticFee, workFee: widget.workFee)),
            const SizedBox(height: 14),
            ScrollFx(child: RequestDetailsServiceWorkCard(l10n: l10n, description: widget.description, location: widget.location, photoUrls: widget.photoUrls)),
            const SizedBox(height: 14),
            ScrollFx(child: _additionalInfoCard(l10n)),
            const SizedBox(height: 14),
            ScrollFx(child: _classificationCard(l10n)),
            const SizedBox(height: 14),
            ScrollFx(child: _assignmentCard(l10n, isArabic)),
          ],
        ),
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.fromLTRB(18, 8, 18, 12),
          child: SizedBox(
            height: 50,
            child: FilledButton.icon(
              onPressed: _confirmRequest,
              icon: const MotionIcon(Icons.person_add_alt_1_outlined, size: 19),
              label: Text(
                l10n.servicesPublishConfirm,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primaryDark,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 2,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _assignmentCard(AppLocalizations l10n, bool isArabic) {
    final matchingProviders = serviceProviders.where((provider) {
      final category = switch (provider.category) {
        ServiceProviderCategory.maintenance => RequestDetailsServiceCategory.maintenance,
        ServiceProviderCategory.electrical => RequestDetailsServiceCategory.electrical,
        ServiceProviderCategory.moving => RequestDetailsServiceCategory.moving,
        ServiceProviderCategory.plumbing => null,
      };
      return category == _selectedCategory && provider.available;
    }).toList();

    return RequestDetailsDetailCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RequestDetailsSectionTitle(
            icon: Icons.person_add_alt_1_outlined,
            title: l10n.servicesRequestAssignmentTitle,
          ),
          const SizedBox(height: 5),
          Text(
            l10n.servicesRequestAssignmentDescription,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<ServiceProvider>(
            initialValue: matchingProviders.contains(_selectedProvider)
                ? _selectedProvider
                : null,
            isExpanded: true,
            decoration: requestDetailsFieldDecoration(),
            hint: Text(l10n.servicesRequestChooseProvider),
            items: [
              for (final provider in matchingProviders)
                DropdownMenuItem(
                  value: provider,
                  child: Text(
                    isArabic ? provider.nameAr : provider.nameEn,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (provider) =>
                setState(() => _selectedProvider = provider),
          ),
          if (matchingProviders.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                l10n.servicesRequestNoMatchingProviders,
                style: TextStyle(color: AppColors.danger, fontSize: 11),
              ),
            ),
          if (_selectedProvider != null) ...[
            const SizedBox(height: 9),
            Text(
              isArabic ? _selectedProvider!.cityAr : _selectedProvider!.cityEn,
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 11,
              ),
            ),
          ],
          const SizedBox(height: 9),
          SizedBox(
            height: 44,
            child: FilledButton.icon(
              onPressed: _selectedProvider == null
                  ? null
                  : () async {
                      final assigned = await widget.onAssign(_selectedProvider!);
                      if (!context.mounted || !assigned) return;
                      AppSnackBar.showSuccess(
                        context,
                        l10n.servicesRequestAssigned(
                          isArabic
                              ? _selectedProvider!.nameAr
                              : _selectedProvider!.nameEn,
                        ),
                      );
                    },
              icon: const MotionIcon(Icons.assignment_turned_in_outlined, size: 18),
              label: Text(l10n.servicesRequestAssignProvider),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primaryDark,
                foregroundColor: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _additionalInfoCard(AppLocalizations l10n) {
    return RequestDetailsDetailCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RequestDetailsSectionTitle(
            icon: Icons.bookmark_added_outlined,
            title: l10n.servicesRequestMoreInfoTitle,
          ),
          const SizedBox(height: 8),
          Text(
            l10n.servicesRequestMoreInfoDescription,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _additionalInfoController,
            minLines: 2,
            maxLines: 3,
            decoration: InputDecoration(
              hintText: l10n.servicesRequestMoreInfoHint,
              filled: true,
              fillColor: AppColors.surfaceLight,
              hintStyle: TextStyle(
                color: AppColors.textMuted,
                fontSize: 12,
              ),
              border: OutlineInputBorder(
                borderSide: BorderSide.none,
                borderRadius: BorderRadius.circular(12),
              ),
              enabledBorder: OutlineInputBorder(
                borderSide: BorderSide.none,
                borderRadius: BorderRadius.circular(12),
              ),
              focusedBorder: OutlineInputBorder(
                borderSide: BorderSide(color: AppColors.info),
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Checkbox(
                value: _requiresPhotos,
                onChanged: (value) =>
                    setState(() => _requiresPhotos = value ?? false),
                visualDensity: VisualDensity.compact,
                activeColor: AppColors.ink,
              ),
              Expanded(
                child: Text(
                  l10n.servicesRequireExtraPhotos,
                  style: const TextStyle(fontSize: 11),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: _sendInfoRequest,
                icon: const MotionIcon(Icons.send_outlined, size: 15),
                label: Text(l10n.servicesSendInfoRequest),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.infoLight,
                  foregroundColor: AppColors.ink,
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  textStyle: const TextStyle(fontSize: 10),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _classificationCard(AppLocalizations l10n) {
    return RequestDetailsDetailCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RequestDetailsSectionTitle(
            icon: Icons.tune,
            title: l10n.servicesEditClassification,
            trailing: RequestDetailsPill(
              label: l10n.servicesCurrentClassification,
              background: AppColors.surfaceLight,
              foreground: AppColors.infoDark,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            l10n.servicesApprovedClassification,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 6),
          if (_categoryOptions.isNotEmpty) ...[
            DropdownButtonFormField<int>(
              initialValue: _selectedOptionId,
              isExpanded: true,
              decoration: requestDetailsFieldDecoration(),
              items: [
                for (final option in _categoryOptions)
                  DropdownMenuItem(value: option.id, child: Text(option.name)),
              ],
              onChanged: (value) => setState(() => _selectedOptionId = value),
            ),
            const SizedBox(height: 10),
          ],
          if (_categoryOptions.isEmpty)
          DropdownButtonFormField<RequestDetailsServiceCategory>(
            initialValue: _selectedCategory,
            isExpanded: true,
            decoration: requestDetailsFieldDecoration(),
            items: [
              DropdownMenuItem(
                value: RequestDetailsServiceCategory.maintenance,
                child: Text(l10n.servicesFilterMaintenance),
              ),
              DropdownMenuItem(
                value: RequestDetailsServiceCategory.electrical,
                child: Text(l10n.servicesFilterElectrical),
              ),
              DropdownMenuItem(
                value: RequestDetailsServiceCategory.moving,
                child: Text(l10n.servicesFilterMoving),
              ),
            ],
            onChanged: (value) => setState(() => _selectedCategory = value),
          ),
          const SizedBox(height: 10),
          Text(
            l10n.servicesExecutionPeriod,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: RequestDetailsPeriodButton(
                  selected: !_isEvening,
                  label: l10n.servicesDayPeriod,
                  onTap: () => setState(() => _isEvening = false),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: RequestDetailsPeriodButton(
                  selected: _isEvening,
                  label: l10n.servicesEveningPeriod,
                  onTap: () => setState(() => _isEvening = true),
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          SizedBox(
            height: 42,
            child: FilledButton.icon(
              onPressed: _saveClassification,
              icon: const MotionIcon(Icons.sync, size: 17),
              label: Text(l10n.servicesSaveClassification),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.surfaceHighlight,
                foregroundColor: AppColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openContact(Uri uri, AppLocalizations l10n) async {
    final opened = await launchUrl(uri);
    if (opened || !mounted) return;
    AppSnackBar.showError(context, l10n.servicesContactUnavailable);
  }

  Future<void> _sendInfoRequest() async {
    final l10n = AppLocalizations.of(context)!;
    final message = _additionalInfoController.text.trim();
    if (message.isEmpty) {
      AppSnackBar.showError(context, l10n.servicesInfoRequestRequired);
      return;
    }
    final send = widget.onRequestInfo;
    if (send != null) {
      final sent = await send(message);
      if (!mounted) return;
      if (!sent) {
        AppSnackBar.showError(context, 'تعذر إرسال طلب التوضيح، حاول مرة أخرى.');
        return;
      }
    }
    AppSnackBar.showSuccess(context, l10n.servicesInfoRequestSent);
    _additionalInfoController.clear();
  }

  Future<void> _saveClassification() async {
    final l10n = AppLocalizations.of(context)!;
    final save = widget.onSaveCategory;
    if (save != null && _selectedOptionId != null) {
      final ok = await save(_selectedOptionId!);
      if (!mounted) return;
      if (!ok) {
        AppSnackBar.showError(context, 'تعذر حفظ التصنيف، حاول مرة أخرى.');
        return;
      }
      AppSnackBar.showSuccess(context, l10n.servicesClassificationSaved);
      return;
    }
    if (_selectedCategory == null) return;
    AppSnackBar.showSuccess(context, l10n.servicesClassificationSaved);
  }

  Future<void> _confirmRequest() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppLocalizations.of(context)!.servicesPublishConfirm),
        content: Text(AppLocalizations.of(context)!.servicesApproveMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(AppLocalizations.of(context)!.logoutCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(AppLocalizations.of(context)!.servicesPublishConfirm),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final resolved = await widget.onConfirm();
    if (resolved && mounted) Navigator.of(context).pop();
  }
}
