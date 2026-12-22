import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/services/platform_bridge_service.dart';
import '../../../shared/widgets/ambient_background.dart';
import '../../../shared/widgets/edufyi_status_badge.dart';
import '../../../shared/widgets/glass_app_bar.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/grouped_surface.dart';
import '../../../shared/widgets/premium_buttons.dart';
import '../../../shared/widgets/premium_feedback_and_tiles.dart';
import '../../../shared/widgets/section_header.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../data/documents_repository.dart';
import '../domain/documents_models.dart';

class DocumentsScreen extends ConsumerStatefulWidget {
  const DocumentsScreen({super.key});

  @override
  ConsumerState<DocumentsScreen> createState() => _DocumentsScreenState();
}

class _DocumentsScreenState extends ConsumerState<DocumentsScreen> {
  bool _busy = false;

  Future<void> _uploadOnboardingDoc(String docKey) async {
    final user = ref.read(authControllerProvider).user;
    if (user == null) return;
    final bridge = ref.read(platformBridgeProvider);
    final picked = await bridge.pickFile(
      imagesOnly: false,
      maxBytes: 12 * 1024 * 1024,
    );
    if (picked == null) return;

    setState(() => _busy = true);
    try {
      await ref.read(documentsRepositoryProvider).uploadOnboardingDocument(
            employeeRecordId: user.id.isNotEmpty ? user.id : user.employeeId,
            docKey: docKey,
            file: picked,
          );
      ref.invalidate(documentsSnapshotProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${picked.fileName} uploaded.')),
        );
      }
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: AppColors.danger, content: Text(e.message)),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _uploadComplianceDoc(String key) async {
    final bridge = ref.read(platformBridgeProvider);
    final picked = await bridge.pickFile(
      imagesOnly: false,
      maxBytes: 12 * 1024 * 1024,
    );
    if (picked == null) return;

    setState(() => _busy = true);
    try {
      await ref.read(documentsRepositoryProvider).uploadSignedComplianceDoc(
            key: key,
            file: picked,
          );
      ref.invalidate(documentsSnapshotProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Signed ${picked.fileName} uploaded.')),
        );
      }
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: AppColors.danger, content: Text(e.message)),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _consentPolicy(
    CatalogDocItem item,
    Map<String, dynamic> existingConsents,
  ) async {
    final user = ref.read(authControllerProvider).user;
    if (user == null) return;
    setState(() => _busy = true);
    try {
      await ref.read(documentsRepositoryProvider).consentToPolicy(
            policyKey: item.key,
            policyTitle: item.title,
            policyFileName: item.title,
            employeeId: user.employeeId,
            employeeName: user.displayName,
            existingConsents: existingConsents,
          );
      ref.invalidate(documentsSnapshotProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Consent recorded for ${item.title}.')),
        );
      }
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: AppColors.danger, content: Text(e.message)),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openCatalogDoc(CatalogDocItem doc) async {
    final url =
        ref.read(documentsRepositoryProvider).resolvePublicFileUrl(doc.downloadUrl);
    await ref.read(platformBridgeProvider).openExternalUrl(url);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = EdufyiThemeTokens.of(context);
    final asyncDocs = ref.watch(documentsSnapshotProvider);

    return EdufyiAmbientBackground(
      child: DefaultTabController(
        length: 3,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: GlassAppBar(
            eyebrow: 'COMPLIANCE & VAULT',
            title: 'Documents & Policies',
            bottom: TabBar(
              labelColor: tokens.accent,
              unselectedLabelColor: tokens.textMuted,
              indicatorColor: tokens.accent,
              indicatorWeight: 2.5,
              dividerColor: tokens.subtleBorder,
              tabs: const <Tab>[
                Tab(text: 'Onboarding'),
                Tab(text: 'Policies & NDA'),
                Tab(text: 'Company Docs'),
              ],
            ),
          ),
          body: asyncDocs.when(
            loading: () => const LoadingShimmer(itemCount: 4),
            error: (Object e, StackTrace _) => ErrorState(
              message: e.toString(),
              onRetry: () => ref.invalidate(documentsSnapshotProvider),
            ),
            data: (DocumentsPageSnapshot snap) {
              return Stack(
                children: <Widget>[
                  TabBarView(
                    children: <Widget>[
                      _buildOnboardingTab(context, snap),
                      _buildPoliciesAndNdaTab(context, snap),
                      _buildCompanyDocsTab(context, snap),
                    ],
                  ),
                  if (_busy)
                    const Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: LinearProgressIndicator(minHeight: 3),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildOnboardingTab(
    BuildContext context,
    DocumentsPageSnapshot snap,
  ) {
    final tokens = EdufyiThemeTokens.of(context);
    final verifiedCount = snap.onboardingEntries
        .where((OnboardingDocEntry e) => e.status == 'verified')
        .length;
    final totalCount = snap.onboardingEntries.length;
    final progress = totalCount > 0 ? verifiedCount / totalCount : 0.0;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: <Widget>[
        if (totalCount > 0) ...<Widget>[
          StaggeredEntrance(
            index: 0,
            child: GlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Text(
                        'Verification Progress',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const Spacer(),
                      EdufyiStatusBadge(
                        label: '$verifiedCount / $totalCount Verified',
                        tone: verifiedCount == totalCount
                            ? BadgeTone.success
                            : BadgeTone.info,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  AnimatedProgressIndicator(value: progress),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
        const SectionHeader(title: 'Employee Verification Documents'),
        ...snap.onboardingEntries.map((OnboardingDocEntry e) {
          final isVerified = e.status == 'verified';
          final isRejected = e.status == 'rejected' ||
              e.reuploadRequested ||
              e.status == 'reupload_requested';
          final tone = isVerified
              ? BadgeTone.success
              : isRejected
                  ? BadgeTone.danger
                  : e.status == 'submitted'
                      ? BadgeTone.info
                      : BadgeTone.warning;
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GlassCard(
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(e.label, style: Theme.of(context).textTheme.titleSmall),
                        const SizedBox(height: 4),
                        Text(
                          e.fileName ?? 'No file uploaded',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: tokens.textMuted),
                        ),
                        if (e.comments != null && e.comments!.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              e.comments!,
                              style: const TextStyle(
                                color: AppColors.danger,
                                fontSize: 12,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      EdufyiStatusBadge(
                        label: e.status.replaceAll('_', ' '),
                        tone: tone,
                      ),
                      if (!isVerified)
                        TextButton(
                          onPressed:
                              _busy ? null : () => _uploadOnboardingDoc(e.docKey),
                          child: Text(
                            e.fileName == null ? 'Upload' : 'Re-upload',
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
        const SizedBox(height: 16),
        const SectionHeader(title: 'Verification templates'),
        if (snap.verificationTemplates.isNotEmpty)
          GroupedSurface(
            children: snap.verificationTemplates
                .map(
                  (CatalogDocItem doc) => GroupedListRow(
                    title: doc.title,
                    subtitle: '${doc.fileType} · ${doc.sizeLabel}',
                    leading: Icon(
                      Icons.download_outlined,
                      size: 20,
                      color: tokens.accent,
                    ),
                    trailing: Icon(
                      Icons.open_in_new_rounded,
                      size: 18,
                      color: tokens.textMuted,
                    ),
                    onTap: () => _openCatalogDoc(doc),
                  ),
                )
                .toList(),
          ),
      ],
    );
  }

  Widget _buildPoliciesAndNdaTab(
    BuildContext context,
    DocumentsPageSnapshot snap,
  ) {
    final tokens = EdufyiThemeTokens.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: <Widget>[
        const SectionHeader(title: 'Company Policies & Digital Consent'),
        ...snap.policies.map((CatalogDocItem p) {
          final consent = snap.policyConsents[p.key];
          final consented =
              consent is Map<String, dynamic> && consent['consented'] == true;
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          p.title,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                      EdufyiStatusBadge(
                        label: consented ? 'Consented' : 'Pending Consent',
                        tone: consented ? BadgeTone.success : BadgeTone.warning,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${p.category} · ${p.fileType} (${p.sizeLabel})',
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: tokens.textMuted),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: PremiumButton(
                          label: 'Read PDF',
                          icon: Icons.open_in_new_rounded,
                          variant: PremiumButtonVariant.secondary,
                          height: 40,
                          onPressed: () => _openCatalogDoc(p),
                        ),
                      ),
                      if (!consented) ...<Widget>[
                        const SizedBox(width: 10),
                        Expanded(
                          child: GradientButton(
                            label: 'I Agree',
                            height: 40,
                            onPressed: _busy
                                ? null
                                : () => _consentPolicy(p, snap.policyConsents),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
        const SizedBox(height: 16),
        const SectionHeader(title: 'Compliance & Signed NDA'),
        ...snap.complianceTemplates.map((CatalogDocItem t) {
          final uploaded = snap.complianceEntries[t.key];
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          t.title,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                      EdufyiStatusBadge(
                        label: uploaded?.status ?? 'pending',
                        tone: uploaded?.status == 'verified'
                            ? BadgeTone.success
                            : uploaded != null
                                ? BadgeTone.info
                                : BadgeTone.warning,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    uploaded?.fileName ?? 'Download template, sign, and upload',
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: tokens.textMuted),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: PremiumButton(
                          label: 'Template',
                          icon: Icons.download_outlined,
                          variant: PremiumButtonVariant.secondary,
                          height: 40,
                          onPressed: () => _openCatalogDoc(t),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: GradientButton(
                          label: 'Upload Signed',
                          icon: Icons.upload_file_outlined,
                          height: 40,
                          onPressed:
                              _busy ? null : () => _uploadComplianceDoc(t.key),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildCompanyDocsTab(
    BuildContext context,
    DocumentsPageSnapshot snap,
  ) {
    final tokens = EdufyiThemeTokens.of(context);
    final allDocs = <CatalogDocItem>[...snap.companyDocs, ...snap.workspaceDocs];
    if (allDocs.isEmpty) {
      return const EmptyState(
        icon: Icons.description_outlined,
        title: 'No company documents',
        message: 'Company manuals and handbooks appear here.',
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: <Widget>[
        GroupedSurface(
          children: allDocs
              .map(
                (CatalogDocItem doc) => GroupedListRow(
                  title: doc.title,
                  subtitle: '${doc.category} · ${doc.fileType} ${doc.sizeLabel}',
                  leading: Icon(
                    Icons.description_outlined,
                    size: 20,
                    color: tokens.accent,
                  ),
                  trailing: Icon(
                    Icons.open_in_new_rounded,
                    size: 18,
                    color: tokens.textMuted,
                  ),
                  onTap: () => _openCatalogDoc(doc),
                ),
              )
              .toList(),
        ),
      ],
    );
  }
}
