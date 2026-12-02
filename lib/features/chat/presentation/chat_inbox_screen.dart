import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_back_button.dart';
import '../../../core/widgets/empty_view.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/fallback_pop_scope.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/app_network_image.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../listings/presentation/listing_copy.dart';
import 'chat_providers.dart';
import 'chat_time_format.dart';

class ChatInboxScreen extends ConsumerStatefulWidget {
  const ChatInboxScreen({super.key});

  @override
  ConsumerState<ChatInboxScreen> createState() => _ChatInboxScreenState();
}

class _ChatInboxScreenState extends ConsumerState<ChatInboxScreen> {
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_loadWhenNearEnd);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_loadWhenNearEnd)
      ..dispose();
    super.dispose();
  }

  void _loadWhenNearEnd() {
    if (!_scrollController.hasClients ||
        _scrollController.position.extentAfter >
            AppLayout.minimumTapTarget * 4) {
      return;
    }
    final inbox = ref.read(chatInboxProvider).asData?.value;
    if (inbox?.hasMore == true && inbox?.isLoadingMore == false) {
      unawaited(ref.read(chatInboxProvider.notifier).loadMore());
    }
  }

  @override
  Widget build(BuildContext context) {
    final inbox = ref.watch(chatInboxProvider);
    final uid = ref.watch(supabaseAuthStateProvider).asData?.value?.id;
    return FallbackPopScope(
      fallbackRoute: '/',
      child: Scaffold(
        appBar: AppBar(
          leading: const AppBackButton(fallbackRoute: '/'),
          title: const Text(ListingCopy.inbox),
        ),
        body: inbox.when(
          loading: () => const LoadingView(),
          error: (error, stackTrace) => ErrorView(
            message: ListingCopy.chatInboxError,
            retryLabel: ListingCopy.retry,
            onRetry: () => ref.invalidate(chatInboxProvider),
          ),
          data: (page) {
            if (page.items.isEmpty || uid == null) {
              return const EmptyView(
                title: ListingCopy.noChatsTitle,
                message: ListingCopy.noChatsMessage,
              );
            }
            final hasFooter =
                page.hasMore ||
                page.isLoadingMore ||
                page.loadMoreError != null;
            return ListView.separated(
              controller: _scrollController,
              padding: const EdgeInsets.all(AppSpacing.md),
              itemCount: page.items.length + (hasFooter ? 1 : 0),
              separatorBuilder: (context, index) =>
                  const SizedBox(height: AppSpacing.xs),
              itemBuilder: (context, index) {
                if (index == page.items.length) {
                  if (page.isLoadingMore) {
                    return const Padding(
                      padding: EdgeInsets.all(AppSpacing.md),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (page.loadMoreError != null) {
                    return Column(
                      children: [
                        Text(ListingCopy.chatInboxPageError),
                        TextButton(
                          onPressed: () =>
                              ref.read(chatInboxProvider.notifier).loadMore(),
                          child: const Text(ListingCopy.retry),
                        ),
                      ],
                    );
                  }
                  return TextButton(
                    onPressed: () =>
                        ref.read(chatInboxProvider.notifier).loadMore(),
                    child: const Text(ListingCopy.loadMoreConversations),
                  );
                }

                final room = page.items[index];
                final unread = room.unreadFor(uid);
                return Card(
                  child: ListTile(
                    onTap: () => context.go('/chat/${room.id}'),
                    leading: SizedBox(
                      width: AppLayout.listingThumbnailSize,
                      height: AppLayout.listingThumbnailSize,
                      child: AppNetworkImage(
                        imageUrl: room.listingThumb,
                        semanticLabel: room.listingTitle,
                      ),
                    ),
                    title: Text(
                      room.listingTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      room.lastMessage.isEmpty
                          ? ListingCopy.startConversation
                          : room.lastMessage,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          formatChatActivity(room.lastMessageAt),
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                        if (unread > 0) ...[
                          const SizedBox(height: AppSpacing.xs),
                          CircleAvatar(
                            radius: AppSpacing.sm,
                            child: Text('$unread'),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
