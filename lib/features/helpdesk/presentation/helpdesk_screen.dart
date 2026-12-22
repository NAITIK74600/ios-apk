import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/constants/api_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/services/platform_bridge_service.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../shared/widgets/ambient_background.dart';
import '../../../shared/widgets/edufyi_motion.dart';
import '../../../shared/widgets/edufyi_status_badge.dart';
import '../../../shared/widgets/glass_app_bar.dart';
import '../../../shared/widgets/grouped_surface.dart';
import '../../../shared/widgets/premium_buttons.dart';
import '../../../shared/widgets/premium_feedback_and_tiles.dart';
import '../../../shared/widgets/premium_inputs_and_modals.dart';

class HelpTicketReply {
  const HelpTicketReply({
    required this.senderName,
    required this.message,
    this.attachmentName,
    this.createdAt,
  });

  final String senderName;
  final String message;
  final String? attachmentName;
  final DateTime? createdAt;

  factory HelpTicketReply.fromJson(Map<String, dynamic> json) {
    return HelpTicketReply(
      senderName: (json['senderName'] ?? json['sender'] ?? 'Support').toString(),
      message: (json['message'] ?? json['text'] ?? json['body'] ?? '').toString(),
      attachmentName: json['attachmentName']?.toString(),
      createdAt: (json['createdAt'] ?? json['timestamp']) != null
          ? DateTime.tryParse(
              (json['createdAt'] ?? json['timestamp']).toString(),
            )
          : null,
    );
  }
}

class HelpDeskTicket {
  const HelpDeskTicket({
    required this.id,
    required this.subject,
    required this.description,
    required this.category,
    required this.priority,
    required this.status,
    this.assignedToName,
    this.responses = const <HelpTicketReply>[],
    this.createdAt,
  });

  final String id;
  final String subject;
  final String description;
  final String category;
  final String priority;
  final String status;
  final String? assignedToName;
  final List<HelpTicketReply> responses;
  final DateTime? createdAt;

  factory HelpDeskTicket.fromJson(Map<String, dynamic> json) {
    final rawResp = json['responses'] as List<dynamic>? ?? const <dynamic>[];
    return HelpDeskTicket(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      subject: (json['subject'] ?? 'Support Request').toString(),
      description: (json['description'] ?? '').toString(),
      category: (json['category'] ?? 'IT Support').toString(),
      priority: (json['priority'] ?? 'Medium').toString(),
      status: (json['status'] ?? 'open').toString(),
      assignedToName: json['assignedToName']?.toString(),
      responses: rawResp
          .whereType<Map<String, dynamic>>()
          .map(HelpTicketReply.fromJson)
          .toList(),
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
    );
  }
}

class HelpDeskController extends AsyncNotifier<List<HelpDeskTicket>> {
  Dio get _dio => ref.read(dioClientProvider);

  @override
  Future<List<HelpDeskTicket>> build() => _fetch();

  Future<List<HelpDeskTicket>> _fetch() async {
    try {
      final res = await _dio.get<dynamic>(ApiConstants.workspaceTickets);
      return ApiResponseParser.extractDataList(res.data)
          .map(HelpDeskTicket.fromJson)
          .toList();
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<void> refresh() async {
    state = const AsyncLoading<List<HelpDeskTicket>>();
    state = await AsyncValue.guard(_fetch);
  }

  Future<void> createTicket({
    required String subject,
    required String description,
    required String category,
    required String priority,
    PickedFileData? attachment,
  }) async {
    try {
      await _dio.post<dynamic>(
        ApiConstants.workspaceTickets,
        data: <String, dynamic>{
          'subject': subject,
          'description': description,
          'category': category,
          'priority': priority,
          if (attachment != null) ...<String, dynamic>{
            'attachmentUrl': attachment.dataUrl,
            'attachmentName': attachment.fileName,
            'attachmentType': attachment.mimeType,
            'attachmentSize': attachment.formattedSize,
          },
        },
      );
      await refresh();
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<void> replyTicket({
    required String id,
    required String responseText,
    String? status,
    PickedFileData? attachment,
  }) async {
    try {
      await _dio.patch<dynamic>(
        ApiConstants.workspaceTicketById(id),
        data: <String, dynamic>{
          if (responseText.isNotEmpty) 'response': responseText,
          if (status != null) 'status': status,
          if (attachment != null) ...<String, dynamic>{
            'attachmentUrl': attachment.dataUrl,
            'attachmentName': attachment.fileName,
            'attachmentType': attachment.mimeType,
            'attachmentSize': attachment.formattedSize,
          },
        },
      );
      await refresh();
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }
}

final helpDeskControllerProvider =
    AsyncNotifierProvider<HelpDeskController, List<HelpDeskTicket>>(
  HelpDeskController.new,
);

class HelpDeskScreen extends ConsumerStatefulWidget {
  const HelpDeskScreen({super.key});

  @override
  ConsumerState<HelpDeskScreen> createState() => _HelpDeskScreenState();
}

class _HelpDeskScreenState extends ConsumerState<HelpDeskScreen> {
  Future<void> _openNewTicketSheet() async {
    final subjectCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    var category = 'IT Support';
    var priority = 'Medium';
    PickedFileData? pickedFile;
    var busy = false;

    await showGlassBottomSheet<void>(
      context: context,
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheetState) {
            return GlassBottomSheet(
              title: 'Raise Support Ticket',
              subtitle: 'Route requests to IT, HR, Payroll, or Facilities.',
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  PremiumDropdown<String>(
                    value: category,
                    label: 'Category',
                    prefixIcon: Icons.category_outlined,
                    items: const <DropdownMenuItem<String>>[
                      DropdownMenuItem(
                        value: 'IT Support',
                        child: Text('IT Support'),
                      ),
                      DropdownMenuItem(
                        value: 'HR & Policy',
                        child: Text('HR & Policy'),
                      ),
                      DropdownMenuItem(
                        value: 'Payroll & Finance',
                        child: Text('Payroll & Finance'),
                      ),
                      DropdownMenuItem(
                        value: 'Workplace & Facilities',
                        child: Text('Workplace & Facilities'),
                      ),
                    ],
                    onChanged: (String? v) {
                      if (v != null) setSheetState(() => category = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  PremiumDropdown<String>(
                    value: priority,
                    label: 'Priority',
                    prefixIcon: Icons.flag_outlined,
                    items: const <DropdownMenuItem<String>>[
                      DropdownMenuItem(value: 'Low', child: Text('Low')),
                      DropdownMenuItem(value: 'Medium', child: Text('Medium')),
                      DropdownMenuItem(value: 'High', child: Text('High')),
                      DropdownMenuItem(value: 'Urgent', child: Text('Urgent')),
                    ],
                    onChanged: (String? v) {
                      if (v != null) setSheetState(() => priority = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  PremiumInput(
                    controller: subjectCtrl,
                    label: 'Subject',
                  ),
                  const SizedBox(height: 12),
                  PremiumInput(
                    controller: descCtrl,
                    maxLines: 3,
                    label: 'Description',
                  ),
                  const SizedBox(height: 12),
                  PremiumButton(
                    label: pickedFile != null
                        ? '${pickedFile!.fileName} (${pickedFile!.formattedSize})'
                        : 'Attach Screenshot or File (Optional)',
                    icon: Icons.attach_file_rounded,
                    variant: PremiumButtonVariant.secondary,
                    height: 42,
                    onPressed: () async {
                      final picked = await ref
                          .read(platformBridgeProvider)
                          .pickFile(maxBytes: 10 * 1024 * 1024);
                      if (picked != null) {
                        setSheetState(() => pickedFile = picked);
                      }
                    },
                  ),
                  const SizedBox(height: 16),
                  GradientButton(
                    label: 'Submit Ticket',
                    isLoading: busy,
                    onPressed: () async {
                      if (subjectCtrl.text.trim().isEmpty ||
                          descCtrl.text.trim().isEmpty) {
                        return;
                      }
                      setSheetState(() => busy = true);
                      try {
                        await ref
                            .read(helpDeskControllerProvider.notifier)
                            .createTicket(
                              subject: subjectCtrl.text.trim(),
                              description: descCtrl.text.trim(),
                              category: category,
                              priority: priority,
                              attachment: pickedFile,
                            );
                        if (context.mounted) {
                          Navigator.of(context).pop();
                          await showSuccessConfirmationOverlay(
                            context,
                            title: 'Support Ticket Created',
                            subtitle:
                                'Your ticket has been routed to the Help Desk team.',
                          );
                        }
                      } on AppException catch (e) {
                        setSheetState(() => busy = false);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              backgroundColor: AppColors.danger,
                              content: Text(e.message),
                            ),
                          );
                        }
                      }
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _openTicketThread(HelpDeskTicket ticket) {
    final replyCtrl = TextEditingController();
    PickedFileData? pickedFile;
    var busy = false;

    showGlassBottomSheet<void>(
      context: context,
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheetState) {
            final tokens = EdufyiThemeTokens.of(context);
            return GlassBottomSheet(
              title: ticket.subject,
              subtitle:
                  '${ticket.category} · ${ticket.priority}${ticket.assignedToName != null ? ' · Assigned: ${ticket.assignedToName}' : ''}',
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.65,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Align(
                      alignment: Alignment.centerLeft,
                      child: EdufyiStatusBadge(
                        label: ticket.status.replaceAll('_', ' '),
                        tone: ticket.status == 'resolved' ||
                                ticket.status == 'closed'
                            ? BadgeTone.success
                            : BadgeTone.warning,
                      ),
                    ),
                    Divider(height: 20, color: tokens.subtleBorder),
                    Flexible(
                      child: ListView(
                        shrinkWrap: true,
                        children: ticket.responses.isEmpty
                            ? <Widget>[Text(ticket.description)]
                            : ticket.responses
                                .map(
                                  (HelpTicketReply r) => Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: tokens.surfaceSunken,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: tokens.subtleBorder,
                                        ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Text(
                                            '${r.senderName} · ${DateTimeUtils.formatRelativeTimestamp(r.createdAt)}',
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                  color: tokens.textMuted,
                                                ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(r.message),
                                          if (r.attachmentName != null)
                                            Padding(
                                              padding:
                                                  const EdgeInsets.only(top: 4),
                                              child: Text(
                                                'Attachment: ${r.attachmentName}',
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .bodySmall
                                                    ?.copyWith(
                                                      color: tokens.accent,
                                                    ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                )
                                .toList(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: <Widget>[
                        IconButton(
                          onPressed: busy
                              ? null
                              : () async {
                                  final f = await ref
                                      .read(platformBridgeProvider)
                                      .pickFile(maxBytes: 10 * 1024 * 1024);
                                  if (f != null) {
                                    setSheetState(() => pickedFile = f);
                                  }
                                },
                          icon: Icon(
                            Icons.attach_file_rounded,
                            color: pickedFile != null
                                ? tokens.accent
                                : tokens.textMuted,
                          ),
                        ),
                        Expanded(
                          child: PremiumInput(
                            controller: replyCtrl,
                            label: 'Reply',
                            hint: 'Write a message...',
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filled(
                          style: IconButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: busy
                              ? null
                              : () async {
                                  final txt = replyCtrl.text.trim();
                                  if (txt.isEmpty && pickedFile == null) return;
                                  setSheetState(() => busy = true);
                                  try {
                                    await ref
                                        .read(
                                          helpDeskControllerProvider.notifier,
                                        )
                                        .replyTicket(
                                          id: ticket.id,
                                          responseText: txt,
                                          attachment: pickedFile,
                                        );
                                    if (context.mounted) {
                                      Navigator.of(context).pop();
                                    }
                                  } on AppException catch (e) {
                                    setSheetState(() => busy = false);
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          backgroundColor: AppColors.danger,
                                          content: Text(e.message),
                                        ),
                                      );
                                    }
                                  }
                                },
                          icon: const Icon(Icons.send_rounded),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = EdufyiThemeTokens.of(context);
    final asyncTickets = ref.watch(helpDeskControllerProvider);

    return EdufyiAmbientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: const GlassAppBar(
          eyebrow: 'IT, HR and workplace support',
          title: 'Help Desk',
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _openNewTicketSheet,
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          icon: const Icon(Icons.add_rounded),
          label: const Text('New Ticket'),
        ),
        body: asyncTickets.when(
          loading: () => const LoadingShimmer(itemCount: 4),
          error: (Object e, StackTrace _) => ErrorState(
            message: e.toString(),
            onRetry: () =>
                ref.read(helpDeskControllerProvider.notifier).refresh(),
          ),
          data: (List<HelpDeskTicket> tickets) {
            if (tickets.isEmpty) {
              return EmptyState(
                icon: Icons.support_agent_outlined,
                title: 'No support tickets',
                message: 'Raise IT, HR, Payroll, or Facilities tickets anytime.',
                actionLabel: 'Create Ticket',
                onAction: _openNewTicketSheet,
              );
            }

            final openCount = tickets
                .where((HelpDeskTicket t) =>
                    t.status != 'resolved' && t.status != 'closed')
                .length;
            final progressCount = tickets
                .where((HelpDeskTicket t) => t.status == 'in_progress')
                .length;
            final resolvedCount = tickets
                .where((HelpDeskTicket t) =>
                    t.status == 'resolved' || t.status == 'closed')
                .length;

            return RefreshIndicator(
              color: tokens.accent,
              onRefresh: () =>
                  ref.read(helpDeskControllerProvider.notifier).refresh(),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                children: <Widget>[
                  KpiMetricStrip(
                    items: <KpiMetricItem>[
                      KpiMetricItem(label: 'Open', value: '$openCount'),
                      KpiMetricItem(
                        label: 'In progress',
                        value: '$progressCount',
                        valueColor: AppColors.info,
                      ),
                      KpiMetricItem(
                        label: 'Resolved',
                        value: '$resolvedCount',
                        valueColor: AppColors.success,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  GroupedSurface(
                    children: tickets.map((HelpDeskTicket t) {
                      final statusTone = t.status == 'resolved' ||
                              t.status == 'closed'
                          ? BadgeTone.success
                          : t.status == 'in_progress'
                              ? BadgeTone.info
                              : BadgeTone.warning;
                      return GroupedListRow(
                        title: t.subject,
                        subtitle:
                            '${t.category} · ${t.priority} · ${t.responses.length} reply',
                        trailing: EdufyiStatusBadge(
                          label: t.status.replaceAll('_', ' '),
                          tone: statusTone,
                        ),
                        onTap: () => _openTicketThread(t),
                      );
                    }).toList(),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
