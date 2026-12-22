import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/constants/api_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../shared/widgets/ambient_background.dart';
import '../../../shared/widgets/edufyi_status_badge.dart';
import '../../../shared/widgets/glass_app_bar.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/premium_feedback_and_tiles.dart';

class AnnouncementItem {
  const AnnouncementItem({
    required this.id,
    required this.title,
    required this.content,
    required this.category,
    required this.priority,
    required this.targetAudience,
    required this.pinned,
    required this.likes,
    required this.liked,
    this.createdAt,
  });

  final String id;
  final String title;
  final String content;
  final String category;
  final String priority;
  final String targetAudience;
  final bool pinned;
  final int likes;
  final bool liked;
  final DateTime? createdAt;

  AnnouncementItem copyWith({int? likes, bool? liked}) {
    return AnnouncementItem(
      id: id,
      title: title,
      content: content,
      category: category,
      priority: priority,
      targetAudience: targetAudience,
      pinned: pinned,
      likes: likes ?? this.likes,
      liked: liked ?? this.liked,
      createdAt: createdAt,
    );
  }

  factory AnnouncementItem.fromJson(Map<String, dynamic> json) {
    return AnnouncementItem(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      title: (json['title'] ?? 'Announcement').toString(),
      content: (json['content'] ?? '').toString(),
      category: (json['category'] ?? 'General').toString(),
      priority: (json['priority'] ?? 'Normal').toString(),
      targetAudience: (json['targetAudience'] ?? 'All Employees').toString(),
      pinned: json['pinned'] == true,
      likes: json['likes'] is num ? (json['likes'] as num).toInt() : 0,
      liked: json['liked'] == true,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
    );
  }
}

class AnnouncementsController extends AsyncNotifier<List<AnnouncementItem>> {
  Dio get _dio => ref.read(dioClientProvider);

  @override
  Future<List<AnnouncementItem>> build() => _fetch();

  Future<List<AnnouncementItem>> _fetch() async {
    try {
      final response =
          await _dio.get<dynamic>(ApiConstants.workspaceAnnouncements);
      final list = ApiResponseParser.extractDataList(response.data);
      final parsed = list.map(AnnouncementItem.fromJson).toList();
      parsed.sort((AnnouncementItem a, AnnouncementItem b) {
        if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
        final at = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bt = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bt.compareTo(at);
      });
      return parsed;
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<void> refresh() async {
    state = const AsyncLoading<List<AnnouncementItem>>();
    state = await AsyncValue.guard(_fetch);
  }

  Future<void> toggleLike(AnnouncementItem item) async {
    final targetLiked = !item.liked;
    try {
      await _dio.patch<dynamic>(
        ApiConstants.workspaceAnnouncementById(item.id),
        data: <String, dynamic>{'liked': targetLiked},
      );
      final cur = state.valueOrNull;
      if (cur == null) return;
      state = AsyncData<List<AnnouncementItem>>(
        cur.map((AnnouncementItem e) {
          if (e.id != item.id) return e;
          final nextLikes = (e.likes + (targetLiked ? 1 : -1)).clamp(0, 999999);
          return e.copyWith(liked: targetLiked, likes: nextLikes);
        }).toList(),
      );
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }
}

final announcementsControllerProvider =
    AsyncNotifierProvider<AnnouncementsController, List<AnnouncementItem>>(
  AnnouncementsController.new,
);

class AnnouncementsScreen extends ConsumerWidget {
  const AnnouncementsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = EdufyiThemeTokens.of(context);
    final asyncItems = ref.watch(announcementsControllerProvider);

    return EdufyiAmbientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: const GlassAppBar(
          eyebrow: 'Company updates and notices',
          title: 'Announcements',
        ),
        body: asyncItems.when(
          loading: () => const LoadingShimmer(itemCount: 4),
          error: (Object e, StackTrace _) => ErrorState(
            message: e.toString(),
            onRetry: () =>
                ref.read(announcementsControllerProvider.notifier).refresh(),
          ),
          data: (List<AnnouncementItem> items) {
            if (items.isEmpty) {
              return EmptyState(
                icon: Icons.campaign_outlined,
                title: 'No announcements',
                message:
                    'Company notices and leadership updates will appear here.',
                actionLabel: 'Refresh',
                onAction: () =>
                    ref.read(announcementsControllerProvider.notifier).refresh(),
              );
            }

            return RefreshIndicator(
              color: tokens.accent,
              onRefresh: () =>
                  ref.read(announcementsControllerProvider.notifier).refresh(),
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (BuildContext context, int index) {
                  final item = items[index];
                  final priorityTone = switch (item.priority) {
                    'Urgent' => BadgeTone.danger,
                    'High' => BadgeTone.warning,
                    _ => BadgeTone.info,
                  };
                  return StaggeredEntrance(
                    index: index,
                    child: GlassCard(
                      borderColor: item.pinned
                          ? tokens.accent.withValues(alpha: 0.45)
                          : null,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              if (item.pinned)
                                Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: Icon(
                                    Icons.push_pin_rounded,
                                    size: 16,
                                    color: tokens.accent,
                                  ),
                                ),
                              Expanded(
                                child: Text(
                                  item.title,
                                  style: Theme.of(context).textTheme.titleMedium,
                                ),
                              ),
                              const SizedBox(width: 8),
                              EdufyiStatusBadge(
                                label: item.priority,
                                tone: priorityTone,
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            item.content,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(
                                  color: tokens.textSecondary,
                                  height: 1.48,
                                ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: <Widget>[
                              EdufyiStatusBadge(
                                label: item.category,
                                tone: BadgeTone.neutral,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${item.targetAudience} · ${DateTimeUtils.formatRelativeTimestamp(item.createdAt)}',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(color: tokens.textMuted),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              InkWell(
                                borderRadius: BorderRadius.circular(999),
                                onTap: () => ref
                                    .read(
                                      announcementsControllerProvider.notifier,
                                    )
                                    .toggleLike(item),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: item.liked
                                        ? AppColors.danger
                                            .withValues(alpha: 0.14)
                                        : tokens.surfaceSunken,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      Icon(
                                        item.liked
                                            ? Icons.favorite_rounded
                                            : Icons.favorite_border_rounded,
                                        size: 15,
                                        color: item.liked
                                            ? AppColors.danger
                                            : tokens.textMuted,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        '${item.likes}',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                              color: item.liked
                                                  ? AppColors.danger
                                                  : tokens.textSecondary,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}
