import 'dart:async';
import 'package:flutter/material.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/support/data/datasources/support_inbox_api_data_source.dart';
import 'package:barwah_app/features/products/domain/entities/product_supervisor_audit_entry.dart';
import 'package:barwah_app/features/products/domain/repositories/product_supervisor_audit_repository.dart';

enum ProductComplaintsComplaintStatus { newCase, inProgress, waitingCustomer, resolved, archived }

class ProductComplaintsProductComplaint {
  final String id;
  final String customerId;
  final String customerAr;
  final String customerEn;
  final String subjectAr;
  final String subjectEn;
  final String productAr;
  final String productEn;
  final String? latestMessage;
  final DateTime updatedAt;
  final ProductComplaintsComplaintStatus status;

  const ProductComplaintsProductComplaint({
    required this.id,
    required this.customerId,
    required this.customerAr,
    required this.customerEn,
    required this.subjectAr,
    required this.subjectEn,
    required this.productAr,
    required this.productEn,
    required this.status,
    required this.updatedAt,
    this.latestMessage,
  });

  ProductComplaintsProductComplaint copyWith({
    ProductComplaintsComplaintStatus? status,
    DateTime? updatedAt,
    String? latestMessage,
  }) =>
      ProductComplaintsProductComplaint(
        id: id,
        customerId: customerId,
        customerAr: customerAr,
        customerEn: customerEn,
        subjectAr: subjectAr,
        subjectEn: subjectEn,
        productAr: productAr,
        productEn: productEn,
        status: status ?? this.status,
        updatedAt: updatedAt ?? this.updatedAt,
        latestMessage: latestMessage ?? this.latestMessage,
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'customerId': customerId,
        'customerAr': customerAr,
        'customerEn': customerEn,
        'subjectAr': subjectAr,
        'subjectEn': subjectEn,
        'productAr': productAr,
        'productEn': productEn,
        'status': status.name,
        'updatedAt': updatedAt.toIso8601String(),
        'latestMessage': latestMessage,
      };

  factory ProductComplaintsProductComplaint.fromJson(Map<String, dynamic> json) {
    final statusName = json['status'] as String? ?? 'newCase';
    return ProductComplaintsProductComplaint(
      id: json['id'] as String,
      customerId: json['customerId'] as String? ?? json['id'] as String,
      customerAr: json['customerAr'] as String? ?? json['customer'] as String? ?? '',
      customerEn: json['customerEn'] as String? ?? json['customer'] as String? ?? '',
      subjectAr: json['subjectAr'] as String? ?? json['subject'] as String? ?? '',
      subjectEn: json['subjectEn'] as String? ?? json['subject'] as String? ?? '',
      productAr: json['productAr'] as String? ?? json['product'] as String? ?? '',
      productEn: json['productEn'] as String? ?? json['product'] as String? ?? '',
      status: ProductComplaintsComplaintStatus.values.firstWhere(
        (value) => value.name == statusName,
        orElse: () => ProductComplaintsComplaintStatus.newCase,
      ),
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          DateTime.now(),
      latestMessage: json['latestMessage'] as String?,
    );
  }
}

const productComplaintsStorageKey = 'product_supervisor_complaints_v1';

ProductComplaintsProductComplaint productComplaintsFromTicket(SupportInboxTicket t) => ProductComplaintsProductComplaint(
      id: t.id.toString(),
      customerId: t.email.isEmpty ? t.id.toString() : t.email,
      customerAr: t.name,
      customerEn: t.name,
      subjectAr: t.title,
      subjectEn: t.title,
      productAr: t.ticketNumber,
      productEn: t.ticketNumber,
      latestMessage: t.description,
      status: t.isClosed ? ProductComplaintsComplaintStatus.resolved : ProductComplaintsComplaintStatus.newCase,
      updatedAt: t.createdAt,
    );

/// Open complaints that waited more than a day without supervisor action.
const productComplaintsSupervisorSla = Duration(hours: 24);

String productComplaintsCopy(bool isArabic, String ar, String en) => isArabic ? ar : en;

Future<void> productComplaintsRecordAudit(
  ProductComplaintsProductComplaint complaint,
  String actionKey,
  String details,
) => sl<ProductSupervisorAuditRepository>().recordEntry(
      ProductSupervisorAuditEntry(
        id: 'complaint-${complaint.id}-${DateTime.now().microsecondsSinceEpoch}',
        actionKey: actionKey,
        subject: complaint.id,
        details: '${complaint.customerAr}: $details',
        occurredAt: DateTime.now(),
      ),
    );

String productComplaintsStatusLabel(ProductComplaintsComplaintStatus status, bool isArabic) => switch (status) {
      ProductComplaintsComplaintStatus.newCase => productComplaintsCopy(isArabic, 'جديدة', 'New'),
      ProductComplaintsComplaintStatus.inProgress => productComplaintsCopy(isArabic, 'قيد المتابعة', 'In progress'),
      ProductComplaintsComplaintStatus.waitingCustomer => productComplaintsCopy(isArabic, 'بانتظار العميل', 'Waiting for customer'),
      ProductComplaintsComplaintStatus.resolved => productComplaintsCopy(isArabic, 'تم الحل', 'Resolved'),
      ProductComplaintsComplaintStatus.archived => productComplaintsCopy(isArabic, 'الأرشيف', 'Archived'),
    };

Color productComplaintsStatusColor(ProductComplaintsComplaintStatus status) => switch (status) {
      ProductComplaintsComplaintStatus.newCase => AppColors.infoDark,
      ProductComplaintsComplaintStatus.inProgress => AppColors.warningDark,
      ProductComplaintsComplaintStatus.waitingCustomer => AppColors.info,
      ProductComplaintsComplaintStatus.resolved || ProductComplaintsComplaintStatus.archived => AppColors.successDark,
    };
