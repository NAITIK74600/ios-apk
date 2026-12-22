import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/constants/api_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/services/platform_bridge_service.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../domain/documents_models.dart';

class DocumentsRepository {
  const DocumentsRepository(this._dio);

  final Dio _dio;

  static const Map<String, String> _docKeyLabels = <String, String>{
    'passportPhoto': 'Passport Size Photograph',
    'aadharCard': 'Aadhaar Card (Identity & Address)',
    'panCard': 'PAN Card',
    'tenthMarksheet': '10th / SSC Marksheet',
    'twelfthMarksheet': '12th / HSC Marksheet',
    'degreeCertificate': 'Degree / Graduation Certificate',
    'experienceLetter': 'Relieving / Experience Letter',
    'lastPayslips': 'Last 3 Months Payslips',
    'bankProof': 'Bank Passbook / Cancelled Cheque',
    'verificationDatabaseForm': 'Candidate Database Form',
    'verificationBgvUndertaking': 'BGV Undertaking Form',
    'verificationIrfForm': 'Information Release Form',
  };

  static const List<CatalogDocItem> _fallbackPolicies = <CatalogDocItem>[
    CatalogDocItem(
      key: 'company_policies',
      title: 'Edufyi Tech Company Policies & Code of Conduct',
      downloadUrl: '/company-policies/Edufyi_Company_Policies.pdf',
      fileType: 'PDF',
      sizeLabel: '263 KB',
      category: 'General & Conduct',
    ),
    CatalogDocItem(
      key: 'attendance_policy',
      title: 'Edufyi Attendance & Punctuality Policy',
      downloadUrl: '/company-policies/Edufyi_Attendance_Policy.pdf',
      fileType: 'PDF',
      sizeLabel: '268 KB',
      category: 'HR Policies',
    ),
    CatalogDocItem(
      key: 'sales_policy',
      title: 'Edufyi Sales & Commercial Ethics Policy',
      downloadUrl: '/company-policies/Edufyi_Sales_Policy.pdf',
      fileType: 'PDF',
      sizeLabel: '300 KB',
      category: 'Sales & Business Conduct',
    ),
    CatalogDocItem(
      key: 'zero_tolerance_policy',
      title: 'Edufyi Zero Tolerance Policy',
      downloadUrl: '/company-policies/Edufyi_Zero_Tolerance_Policy.pdf',
      fileType: 'PDF',
      sizeLabel: '266 KB',
      category: 'Company Governance',
    ),
  ];

  static const List<CatalogDocItem> _fallbackCompanyDocs = <CatalogDocItem>[
    CatalogDocItem(
      key: 'mca_copy',
      title: 'MCA Master Registration & Profile',
      downloadUrl: '/company-documents/MCA_Copy.pdf',
      fileType: 'PDF',
      sizeLabel: '138 KB',
      category: 'Corporate Registration',
    ),
    CatalogDocItem(
      key: 'udyam_cert',
      title: 'Udyam MSME Registration Certificate',
      downloadUrl: '/company-documents/Udyam_Registration_Certificate.pdf',
      fileType: 'PDF',
      sizeLabel: '120 KB',
      category: 'Govt. Registration',
    ),
    CatalogDocItem(
      key: 'startup_india',
      title: 'Startup India DPIIT Recognition Certificate',
      downloadUrl: '/company-documents/Startup_India_Certificate.pdf',
      fileType: 'PDF',
      sizeLabel: '368 KB',
      category: 'National Recognition',
    ),
    CatalogDocItem(
      key: 'incorporation_pan',
      title: 'Certificate of Incorporation & Corporate PAN',
      downloadUrl: '/company-documents/Incorporation_and_PAN_Approval.pdf',
      fileType: 'PDF',
      sizeLabel: '72 KB',
      category: 'Statutory Identity',
    ),
    CatalogDocItem(
      key: 'qms_framework',
      title: 'Elythra Edufyi Tech Solutions QMS',
      downloadUrl: '/company-documents/Elythra_Edufyi_QMS.pdf',
      fileType: 'PDF',
      sizeLabel: '226 KB',
      category: 'Company Certification',
    ),
  ];

  static const List<CatalogDocItem> _fallbackCompliance = <CatalogDocItem>[
    CatalogDocItem(
      key: 'complianceNda',
      title: 'Employee NDA & Confidentiality Agreement',
      downloadUrl: '/compliance-nda/Elythra_Edufyi_Employee_NDA.pdf',
      fileType: 'PDF',
      sizeLabel: '292 KB',
      category: 'Confidentiality',
    ),
    CatalogDocItem(
      key: 'complianceIpAssignment',
      title: 'IP & Work Product Assignment Agreement',
      downloadUrl: '/compliance-nda/Elythra_Edufyi_IP_Assignment.pdf',
      fileType: 'PDF',
      sizeLabel: '282 KB',
      category: 'IP Protection',
    ),
    CatalogDocItem(
      key: 'complianceCybersecurityAi',
      title: 'IT, Cybersecurity & AI Usage Policy',
      downloadUrl: '/compliance-nda/Elythra_Edufyi_IT_Cybersecurity_Policy.pdf',
      fileType: 'PDF',
      sizeLabel: '294 KB',
      category: 'Cybersecurity & AI',
    ),
  ];

  static const List<CatalogDocItem> _fallbackVerification = <CatalogDocItem>[
    CatalogDocItem(
      key: 'verificationDatabaseForm',
      title: 'Candidate Database Form',
      downloadUrl: '/verification-forms/Edufyi_Database_Form.pdf',
      fileType: 'PDF',
      sizeLabel: '69.5 KB',
      category: 'Verification',
    ),
    CatalogDocItem(
      key: 'verificationBgvUndertaking',
      title: 'BGV Candidate Undertaking',
      downloadUrl: '/verification-forms/Edufyi_BGV_Undertaking.pdf',
      fileType: 'PDF',
      sizeLabel: '93.9 KB',
      category: 'Verification',
    ),
    CatalogDocItem(
      key: 'verificationIrfForm',
      title: 'Information Release Form (IRF)',
      downloadUrl: '/verification-forms/Edufyi_IRF_Form.pdf',
      fileType: 'PDF',
      sizeLabel: '102.9 KB',
      category: 'Verification',
    ),
  ];

  String resolvePublicFileUrl(String downloadUrl) {
    if (downloadUrl.startsWith('http://') ||
        downloadUrl.startsWith('https://')) {
      return downloadUrl;
    }
    final origin = AppConfig.serverOriginFromBaseUrl(_dio.options.baseUrl);
    final normalized =
        downloadUrl.startsWith('/') ? downloadUrl : '/$downloadUrl';
    return '$origin$normalized';
  }

  Future<DocumentsPageSnapshot> loadAll() async {
    try {
      final onboardingRes =
          await _dio.get<dynamic>(ApiConstants.employeeMeOnboarding);
      final onboardingData = ApiResponseParser.extractDataMap(onboardingRes.data);

      var policies = _fallbackPolicies;
      var companyDocs = _fallbackCompanyDocs;
      var complianceTemplates = _fallbackCompliance;
      var verificationTemplates = _fallbackVerification;
      try {
        final catRes =
            await _dio.get<dynamic>(ApiConstants.mobileDocumentsCatalog);
        final catMap = ApiResponseParser.extractDataMap(catRes.data);
        List<CatalogDocItem> parseList(String key, List<CatalogDocItem> fb) {
          final raw = catMap[key];
          if (raw is List<dynamic> && raw.isNotEmpty) {
            return raw
                .whereType<Map<String, dynamic>>()
                .map(CatalogDocItem.fromJson)
                .toList();
          }
          return fb;
        }

        policies = parseList('policies', _fallbackPolicies);
        companyDocs = parseList('companyDocuments', _fallbackCompanyDocs);
        complianceTemplates =
            parseList('complianceTemplates', _fallbackCompliance);
        verificationTemplates =
            parseList('verificationTemplates', _fallbackVerification);
      } catch (_) {}

      var workspaceDocs = const <CatalogDocItem>[];
      try {
        final wsRes = await _dio.get<dynamic>(ApiConstants.workspaceDocuments);
        workspaceDocs = ApiResponseParser.extractDataList(wsRes.data)
            .map(CatalogDocItem.fromJson)
            .toList();
      } catch (_) {}

      final rawOnboarding = onboardingData['onboardingDocs']
              as Map<String, dynamic>? ??
          const <String, dynamic>{};
      final rawCompliance = onboardingData['complianceDocs']
              as Map<String, dynamic>? ??
          const <String, dynamic>{};
      final consents = onboardingData['policyConsents']
              as Map<String, dynamic>? ??
          const <String, dynamic>{};

      final allKeys = <String>{
        ..._docKeyLabels.keys,
        ...rawOnboarding.keys,
      };
      final entries = allKeys.map((String k) {
        final doc = rawOnboarding[k];
        if (doc is Map<String, dynamic>) {
          return OnboardingDocEntry(
            docKey: k,
            label: _docKeyLabels[k] ?? k,
            status: (doc['status'] ?? (doc['url'] != null ? 'submitted' : 'pending'))
                .toString(),
            fileName: doc['fileName']?.toString(),
            comments: (doc['rejectionReason'] ?? doc['comments'])?.toString(),
            reuploadRequested: doc['reuploadRequested'] == true,
          );
        }
        return OnboardingDocEntry(
          docKey: k,
          label: _docKeyLabels[k] ?? k,
          status: 'pending',
        );
      }).toList();

      final complianceMap = <String, OnboardingDocEntry>{};
      rawCompliance.forEach((String k, dynamic doc) {
        if (doc is Map<String, dynamic>) {
          complianceMap[k] = OnboardingDocEntry(
            docKey: k,
            label: k,
            status: (doc['status'] ?? (doc['url'] != null ? 'submitted' : 'pending'))
                .toString(),
            fileName: doc['fileName']?.toString(),
            comments: doc['comments']?.toString(),
          );
        }
      });

      return DocumentsPageSnapshot(
        onboardingEntries: entries,
        complianceEntries: complianceMap,
        policyConsents: consents,
        policies: policies,
        companyDocs: companyDocs,
        complianceTemplates: complianceTemplates,
        verificationTemplates: verificationTemplates,
        workspaceDocs: workspaceDocs,
      );
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<void> uploadOnboardingDocument({
    required String employeeRecordId,
    required String docKey,
    required PickedFileData file,
  }) async {
    try {
      await _dio.post<dynamic>(
        ApiConstants.employeeDocUpload(employeeRecordId, docKey),
        data: <String, dynamic>{
          'url': file.dataUrl,
          'fileName': file.fileName,
          'size': file.formattedSize,
        },
      );
    } on DioException catch (e) {
      if (e.response?.statusCode == 403 || e.response?.statusCode == 404) {
        // Fallback via PATCH /employees/me/onboarding if allowed as draft/update
        await _dio.patch<dynamic>(
          ApiConstants.employeeMeOnboarding,
          data: <String, dynamic>{
            'onboardingDocs': <String, dynamic>{
              docKey: <String, dynamic>{
                'url': file.dataUrl,
                'fileName': file.fileName,
                'size': file.formattedSize,
                'status': 'submitted',
                'uploadedAt': DateTime.now().toUtc().toIso8601String(),
              },
            },
          },
        );
        return;
      }
      throw AppException.fromDioException(e);
    }
  }

  Future<void> uploadSignedComplianceDoc({
    required String key,
    required PickedFileData file,
  }) async {
    try {
      await _dio.patch<dynamic>(
        ApiConstants.employeeMeOnboarding,
        data: <String, dynamic>{
          'complianceDocs': <String, dynamic>{
            key: <String, dynamic>{
              'url': file.dataUrl,
              'fileName': file.fileName,
              'size': file.formattedSize,
              'status': 'submitted',
              'uploadedAt': DateTime.now().toUtc().toIso8601String(),
            },
          },
        },
      );
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<void> consentToPolicy({
    required String policyKey,
    required String policyTitle,
    required String policyFileName,
    required String employeeId,
    required String employeeName,
    required Map<String, dynamic> existingConsents,
  }) async {
    final now = DateTime.now();
    final updated = Map<String, dynamic>.from(existingConsents);
    updated[policyKey] = <String, dynamic>{
      'consented': true,
      'consentedAt': now.toUtc().toIso8601String(),
      'consentedDateFormatted':
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}',
      'consentedBy': employeeName,
      'employeeId': employeeId,
      'policyTitle': policyTitle,
      'policyFileName': policyFileName,
    };

    try {
      await _dio.patch<dynamic>(
        ApiConstants.employeeMeOnboarding,
        data: <String, dynamic>{'policyConsents': updated},
      );
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<void> requestRevision(String reason) async {
    try {
      await _dio.post<dynamic>(
        ApiConstants.employeeMeRequestRevision,
        data: <String, dynamic>{'reason': reason},
      );
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }
}

final documentsRepositoryProvider = Provider<DocumentsRepository>((Ref ref) {
  return DocumentsRepository(ref.watch(dioClientProvider));
});

final documentsSnapshotProvider = FutureProvider<DocumentsPageSnapshot>((Ref ref) {
  ref.watch(authControllerProvider.select((s) => s.user?.id));
  return ref.read(documentsRepositoryProvider).loadAll();
});
