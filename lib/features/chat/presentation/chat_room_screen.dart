import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_back_button.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/fallback_pop_scope.dart';
import '../../../core/widgets/loading_view.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../listings/presentation/listing_copy.dart';
import '../data/chat_repository.dart';
import '../../listings/data/media_uploader.dart';
import 'chat_providers.dart';
import 'chat_time_format.dart';

class ChatRoomScreen extends ConsumerStatefulWidget {
  const ChatRoomScreen({required this.roomId, super.key});

  final String roomId;

  @override
  ConsumerState<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends ConsumerState<ChatRoomScreen> {
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  List<ChatMessage> _olderMessages = const [];
  ChatCursor? _olderCursor;
  bool _loadingOlder = false;
  bool _hasOlder = true;
  bool _sending = false;
  bool _loadingFailed = false;
  String? _failedText;
  PickedMediaFile? _selectedAttachment;
  UploadedChatAttachment? _uploadedAttachment;
  CancelToken? _attachmentCancelToken;
  double? _attachmentProgress;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _markRead());
  }

  @override
  void didUpdateWidget(covariant ChatRoomScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.roomId == widget.roomId) return;
    _attachmentCancelToken?.cancel('Chat room changed.');
    _attachmentCancelToken = null;
    setState(() {
      _olderMessages = const [];
      _olderCursor = null;
      _loadingOlder = false;
      _hasOlder = true;
      _sending = false;
      _loadingFailed = false;
      _failedText = null;
      _messageController.clear();
      _selectedAttachment = null;
      _uploadedAttachment = null;
      _attachmentProgress = null;
    });
    final roomId = widget.roomId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.roomId != roomId) return;
      if (_scrollController.hasClients) _scrollController.jumpTo(0);
      unawaited(_markRead());
    });
  }

  @override
  void dispose() {
    _attachmentCancelToken?.cancel('Chat screen closed.');
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _markRead() async {
    final roomId = widget.roomId;
    try {
      final user = await ref.read(supabaseAuthStateProvider.future);
      if (user == null || !mounted) return;
      await ref.read(chatRepositoryProvider).markRead(roomId, user.id);
    } on Object {
      if (!mounted || widget.roomId != roomId) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text(ListingCopy.chatReadFailed)));
    }
  }

  Future<void> _loadOlder(ChatMessagePage page) async {
    final roomId = widget.roomId;
    final cursor = _olderCursor ?? page.nextCursor;
    if (cursor == null || !_hasOlder || _loadingOlder || _loadingFailed) return;
    setState(() => _loadingOlder = true);
    try {
      final older = await ref
          .read(chatRepositoryProvider)
          .getOlderMessages(roomId, startAfter: cursor);
      if (!mounted || widget.roomId != roomId) return;
      setState(() {
        _olderMessages = ChatRepository.mergeChatMessages([
          ..._olderMessages,
          ...older.items,
        ]);
        _olderCursor = older.nextCursor ?? cursor;
        _hasOlder = older.nextCursor != null;
        _loadingFailed = false;
      });
    } on Object {
      if (!mounted || widget.roomId != roomId) return;
      setState(() => _loadingFailed = true);
    } finally {
      if (mounted && widget.roomId == roomId) {
        setState(() => _loadingOlder = false);
      }
    }
  }

  Future<void> _send() async {
    final roomId = widget.roomId;
    final uid = ref.read(supabaseAuthStateProvider).asData?.value?.id;
    final text = _messageController.text.trim();
    final attachment = _selectedAttachment;
    if (uid == null || (text.isEmpty && attachment == null) || _sending) return;
    final repository = ref.read(chatRepositoryProvider);
    setState(() {
      _sending = true;
      _failedText = null;
    });
    try {
      if (attachment == null) {
        await repository.sendMessage(roomId: roomId, senderId: uid, text: text);
      } else {
        final cancelToken = _attachmentCancelToken ??= CancelToken();
        final uploaded = await repository.sendAttachmentMessage(
          roomId: roomId,
          senderId: uid,
          file: attachment,
          text: text,
          existingUpload: _uploadedAttachment,
          cancelToken: cancelToken,
          onProgress: (progress) {
            if (mounted && widget.roomId == roomId) {
              setState(() => _attachmentProgress = progress);
            }
          },
        );
        if (!mounted || widget.roomId != roomId) return;
        _uploadedAttachment = uploaded;
      }
      if (!mounted || widget.roomId != roomId) return;
      _messageController.clear();
      setState(() {
        _failedText = null;
        _selectedAttachment = null;
        _uploadedAttachment = null;
        _attachmentProgress = null;
      });
      if (_scrollController.hasClients) {
        await _scrollController.animateTo(
          0,
          duration: AppMotion.pageTransitionDuration,
          curve: Curves.easeOut,
        );
      }
    } on Object catch (error) {
      if (!mounted || widget.roomId != roomId) return;
      setState(() {
        _failedText = text;
        if (error is ChatAttachmentSendException) {
          _uploadedAttachment = error.upload;
        } else if (attachment != null) {
          _uploadedAttachment = null;
        }
      });
      final message = error is AppException
          ? error.message
          : attachment == null
          ? ListingCopy.chatSendFailed
          : ListingCopy.attachmentSendFailed;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted && widget.roomId == roomId) {
        _attachmentCancelToken = null;
        setState(() {
          _sending = false;
          _attachmentProgress = null;
        });
      }
    }
  }

  Future<void> _pickAttachment() async {
    if (_sending) return;
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ChatAttachmentValidator.allowedExtensions,
      );
      if (!mounted || file == null) return;

      final reportedSize = await file.length();
      if (reportedSize > ChatAttachmentValidator.maxBytes) {
        throw const FormatException(ListingCopy.attachmentSizeError);
      }
      final bytes = BytesBuilder(copy: false);
      var totalBytes = 0;
      await for (final chunk in file.readAsByteStream()) {
        totalBytes += chunk.length;
        if (totalBytes > ChatAttachmentValidator.maxBytes) {
          throw const FormatException(ListingCopy.attachmentSizeError);
        }
        bytes.add(chunk);
      }
      if (totalBytes != reportedSize) {
        throw const FormatException(ListingCopy.attachmentReadError);
      }
      final picked = PickedMediaFile(
        name: file.name,
        path: file.path,
        bytes: bytes.takeBytes(),
      );
      ChatAttachmentValidator.format(picked);
      setState(() {
        _selectedAttachment = picked;
        _uploadedAttachment = null;
        _failedText = null;
      });
    } on FormatException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } on PlatformException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text(ListingCopy.attachmentReadError)),
        );
      }
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text(ListingCopy.attachmentReadError)),
        );
      }
    }
  }

  void _removeAttachment() {
    setState(() {
      _selectedAttachment = null;
      _uploadedAttachment = null;
      _failedText = null;
    });
  }

  Future<void> _openAttachment(ChatAttachment attachment) async {
    try {
      final url = await ref
          .read(chatRepositoryProvider)
          .createAttachmentSignedUrl(attachment.storagePath);
      final opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      if (!opened) {
        throw const AppException(ListingCopy.attachmentDownloadFailed);
      }
    } on Object catch (error) {
      if (!mounted) return;
      final message = error is AppException
          ? error.message
          : ListingCopy.attachmentDownloadFailed;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final roomState = ref.watch(chatRoomProvider(widget.roomId));
    final messagesState = ref.watch(chatMessagesProvider(widget.roomId));
    ref.listen(chatMessagesProvider(widget.roomId), (previous, next) {
      final previousMessages = previous?.asData?.value.items;
      final nextMessages = next.asData?.value.items;
      if (previousMessages != null &&
          nextMessages != null &&
          nextMessages.isNotEmpty &&
          previousMessages.first.id != nextMessages.first.id &&
          _scrollController.hasClients &&
          _scrollController.position.pixels < AppLayout.minimumTapTarget * 3) {
        unawaited(
          _scrollController.animateTo(
            0,
            duration: AppMotion.pageTransitionDuration,
            curve: Curves.easeOut,
          ),
        );
      }
      final uid = ref.read(supabaseAuthStateProvider).asData?.value?.id;
      final latest = next.asData?.value.items.firstOrNull;
      if (uid != null &&
          latest != null &&
          latest.senderId != uid &&
          previous?.asData?.value.items.firstOrNull?.id != latest.id) {
        unawaited(_markRead());
      }
    });
    return FallbackPopScope(
      fallbackRoute: '/chat',
      child: roomState.when(
        loading: () => Scaffold(
          appBar: AppBar(
            leading: const AppBackButton(fallbackRoute: '/chat'),
            title: const Text(ListingCopy.chat),
          ),
          body: const LoadingView(),
        ),
        error: (error, stackTrace) => Scaffold(
          appBar: AppBar(
            leading: const AppBackButton(fallbackRoute: '/chat'),
            title: const Text(ListingCopy.chat),
          ),
          body: ErrorView(
            message: ListingCopy.chatRoomError,
            retryLabel: ListingCopy.retry,
            onRetry: () => ref.invalidate(chatRoomProvider(widget.roomId)),
          ),
        ),
        data: (room) {
          final uid = ref.watch(supabaseAuthStateProvider).asData?.value?.id;
          if (uid == null || !room.participants.contains(uid)) {
            return Scaffold(
              appBar: AppBar(
                leading: const AppBackButton(fallbackRoute: '/chat'),
                title: const Text(ListingCopy.chat),
              ),
              body: const Center(child: Text(ListingCopy.chatRoomError)),
            );
          }
          return Scaffold(
            appBar: AppBar(
              leading: const AppBackButton(fallbackRoute: '/chat'),
              title: Text(
                room.listingTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            body: Column(
              children: [
                Expanded(
                  child: messagesState.when(
                    loading: () => const LoadingView(),
                    error: (error, stackTrace) => ErrorView(
                      message: ListingCopy.chatMessagesError,
                      retryLabel: ListingCopy.retry,
                      onRetry: () =>
                          ref.invalidate(chatMessagesProvider(widget.roomId)),
                    ),
                    data: (page) {
                      final messages = ChatRepository.mergeChatMessages([
                        ...page.items,
                        ..._olderMessages,
                      ]);
                      return ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.all(AppSpacing.md),
                        itemCount: messages.length + 1,
                        itemBuilder: (context, index) {
                          if (index == messages.length) {
                            if (_loadingOlder) {
                              return const Padding(
                                padding: EdgeInsets.all(AppSpacing.md),
                                child: Center(
                                  child: CircularProgressIndicator(),
                                ),
                              );
                            }
                            if (_loadingFailed) {
                              return TextButton(
                                onPressed: () => _loadOlder(page),
                                child: const Text(ListingCopy.chatHistoryRetry),
                              );
                            }
                            if (!_hasOlder ||
                                (page.items.length < ChatRepository.pageSize &&
                                    _olderMessages.isEmpty)) {
                              return const SizedBox.shrink();
                            }
                            return TextButton(
                              onPressed: () => _loadOlder(page),
                              child: const Text(
                                ListingCopy.loadEarlierMessages,
                              ),
                            );
                          }
                          final message = messages[index];
                          final showDateSeparator =
                              index == 0 ||
                              !sameChatCalendarDay(
                                messages[index - 1].createdAt,
                                message.createdAt,
                              );
                          return Column(
                            children: [
                              if (showDateSeparator)
                                _ChatDateSeparator(
                                  label: formatChatDateSeparator(
                                    message.createdAt,
                                  ),
                                ),
                              _MessageBubble(
                                message: message,
                                isMine: message.senderId == uid,
                                onOpenAttachment: _openAttachment,
                              ),
                            ],
                          );
                        },
                      );
                    },
                  ),
                ),
                if (_failedText != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                    ),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text(ListingCopy.messageFailedRetry),
                        ),
                        TextButton(
                          onPressed: () {
                            _messageController.text = _failedText!;
                            _send();
                          },
                          child: const Text(ListingCopy.retry),
                        ),
                      ],
                    ),
                  ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_selectedAttachment != null)
                          _PendingAttachment(
                            file: _selectedAttachment!,
                            uploaded: _uploadedAttachment != null,
                            progress: _attachmentProgress,
                            onRemove: _sending ? null : _removeAttachment,
                          ),
                        Row(
                          children: [
                            IconButton(
                              tooltip: ListingCopy.attachFile,
                              onPressed: _sending ? null : _pickAttachment,
                              icon: const Icon(Icons.attach_file),
                            ),
                            Expanded(
                              child: TextField(
                                controller: _messageController,
                                maxLength: 1000,
                                minLines: 1,
                                maxLines: 4,
                                textInputAction: TextInputAction.newline,
                                decoration: const InputDecoration(
                                  hintText: ListingCopy.typeMessage,
                                  counterText: '',
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            IconButton.filled(
                              tooltip: _sending
                                  ? ListingCopy.sendingMessage
                                  : ListingCopy.sendMessage,
                              onPressed: _sending ? null : _send,
                              icon: _sending
                                  ? const SizedBox(
                                      width: AppSpacing.md,
                                      height: AppSpacing.md,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.send),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _PendingAttachment extends StatelessWidget {
  const _PendingAttachment({
    required this.file,
    required this.uploaded,
    required this.progress,
    required this.onRemove,
  });

  final PickedMediaFile file;
  final bool uploaded;
  final double? progress;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: AppSpacing.xs),
    child: ListTile(
      dense: true,
      leading: const Icon(Icons.insert_drive_file_outlined),
      title: Text(file.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${_formatChatFileSize(file.sizeInBytes)}'
            '${uploaded ? ' · ${ListingCopy.attachmentReady}' : ''}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (progress != null)
            LinearProgressIndicator(value: progress!.clamp(0, 1)),
        ],
      ),
      trailing: IconButton(
        tooltip: ListingCopy.removeAttachment,
        onPressed: onRemove,
        icon: const Icon(Icons.close),
      ),
    ),
  );
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.isMine,
    required this.onOpenAttachment,
  });

  final ChatMessage message;
  final bool isMine;
  final ValueChanged<ChatAttachment> onOpenAttachment;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 560),
        margin: const EdgeInsets.only(bottom: AppSpacing.xs),
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          color: isMine ? colors.primaryContainer : colors.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (message.attachment != null)
              _MessageAttachment(
                attachment: message.attachment!,
                onOpen: () => onOpenAttachment(message.attachment!),
              ),
            if (message.text.isNotEmpty)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(message.text),
              ),
            Text(
              isMine
                  ? '${formatChatMessageTime(message.createdAt)} · ${ListingCopy.messageSent}'
                  : formatChatMessageTime(message.createdAt),
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _MessageAttachment extends StatelessWidget {
  const _MessageAttachment({required this.attachment, required this.onOpen});

  final ChatAttachment attachment;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final isImage = attachment.contentType.startsWith('image/');
    final signedUrl = attachment.signedUrl;
    return InkWell(
      onTap: onOpen,
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.xs),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isImage && signedUrl != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.sm),
                child: Image.network(
                  signedUrl,
                  width: 220,
                  height: 150,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => const SizedBox(
                    width: 220,
                    height: 96,
                    child: Center(child: Icon(Icons.broken_image_outlined)),
                  ),
                ),
              )
            else
              const Icon(Icons.insert_drive_file_outlined),
            const SizedBox(height: AppSpacing.xs),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    attachment.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  _formatChatFileSize(attachment.sizeInBytes),
                  style: Theme.of(context).textTheme.labelSmall,
                ),
                IconButton(
                  tooltip: ListingCopy.downloadAttachment,
                  onPressed: onOpen,
                  icon: const Icon(Icons.download_outlined),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

String _formatChatFileSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) {
    return '${(bytes / 1024).toStringAsFixed(1)} KiB';
  }
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MiB';
}

class _ChatDateSeparator extends StatelessWidget {
  const _ChatDateSeparator({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
    child: Center(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
          ),
          child: Text(label, style: Theme.of(context).textTheme.labelSmall),
        ),
      ),
    ),
  );
}
