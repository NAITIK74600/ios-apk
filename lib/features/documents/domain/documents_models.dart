class CatalogDocItem {
  const CatalogDocItem({
    required this.key,
    required this.title,
    required this.downloadUrl,
    required this.fileType,
    required this.sizeLabel,
    required this.category,
    this.badge = '',
    this.description = '',
  });

  final String key;
  final String title;
  final String downloadUrl;
  final String fileType;
  final String sizeLabel;
  final String category;
  final String badge;
  final String description;

  factory CatalogDocItem.fromJson(Map<String, dynamic> json) {
    return CatalogDocItem(
      key: (json['key'] ?? json['id'] ?? '').toString(),
      title: (json['title'] ?? 'Document').toString(),
      downloadUrl: (json['downloadUrl'] ?? json['url'] ?? '').toString(),
      fileType: (json['fileType'] ?? 'PDF').toString(),
      sizeLabel: (json['sizeLabel'] ?? json['size'] ?? '').toString(),
      category: (json['category'] ?? 'General').toString(),
      badge: (json['badge'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
    );
  }
}

class OnboardingDocEntry {
  const OnboardingDocEntry({
    required this.docKey,
    required this.label,
    required this.status,
    this.fileName,
    this.comments,
    this.reuploadRequested = false,
  });

  final String docKey;
  final String label;
  final String status;
  final String? fileName;
  final String? comments;
  final bool reuploadRequested;
}

class DocumentsPageSnapshot {
  const DocumentsPageSnapshot({
    required this.onboardingEntries,
    required this.complianceEntries,
    required this.policyConsents,
    required this.policies,
    required this.companyDocs,
    required this.complianceTemplates,
    required this.verificationTemplates,
    required this.workspaceDocs,
    this.onboardingStatus = 'submitted',
  });

  final List<OnboardingDocEntry> onboardingEntries;
  final Map<String, OnboardingDocEntry> complianceEntries;
  final Map<String, dynamic> policyConsents;
  final List<CatalogDocItem> policies;
  final List<CatalogDocItem> companyDocs;
  final List<CatalogDocItem> complianceTemplates;
  final List<CatalogDocItem> verificationTemplates;
  final List<CatalogDocItem> workspaceDocs;
  final String onboardingStatus;
}
