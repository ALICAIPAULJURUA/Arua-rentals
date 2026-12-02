import 'dart:async';
import 'dart:developer' as developer;

import 'package:dio/dio.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/app_exception.dart';
import '../../listings/data/media_uploader.dart';
import '../../listings/data/listing.dart';

class ChatCursor {
  const ChatCursor({required this.createdAt, required this.id});

  final DateTime createdAt;
  final String id;
}

class ChatRoomCursor {
  const ChatRoomCursor({required this.lastMessageAt, required this.id});

  final DateTime? lastMessageAt;
  final String id;
}

class ChatRoomsPage {
  const ChatRoomsPage({required this.items, required this.nextCursor});

  final List<ChatRoom> items;
  final ChatRoomCursor? nextCursor;
}

class ChatRoom {
  const ChatRoom({
    required this.id,
    required this.participants,
    required this.listingId,
    required this.listingTitle,
    required this.listingThumb,
    required this.lastMessage,
    required this.lastMessageAt,
    required this.unreadCount,
    required this.createdAt,
  });

  final String id;
  final List<String> participants;
  final String listingId;
  final String listingTitle;
  final String listingThumb;
  final String lastMessage;
  final DateTime? lastMessageAt;
  final Map<String, int> unreadCount;
  final DateTime createdAt;

  int unreadFor(String uid) => unreadCount[uid] ?? 0;

  String otherParticipant(String uid) =>
      participants.firstWhere((participant) => participant != uid);
}

class ChatRoomChange {
  ChatRoomChange.updated(ChatRoom value)
    : roomId = value.id,
      room = value,
      deleted = false;

  const ChatRoomChange.deleted(this.roomId) : room = null, deleted = true;

  final String roomId;
  final ChatRoom? room;
  final bool deleted;
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.text,
    required this.createdAt,
    this.attachment,
  });

  final String id;
  final String senderId;
  final String text;
  final DateTime createdAt;
  final ChatAttachment? attachment;
}

class ChatAttachment {
  const ChatAttachment({
    required this.storagePath,
    required this.name,
    required this.contentType,
    required this.sizeInBytes,
    this.signedUrl,
  });

  final String storagePath;
  final String name;
  final String contentType;
  final int sizeInBytes;
  final String? signedUrl;

  ChatAttachment withSignedUrl(String? value) => ChatAttachment(
    storagePath: storagePath,
    name: name,
    contentType: contentType,
    sizeInBytes: sizeInBytes,
    signedUrl: value,
  );
}

class ChatAttachmentSendException extends AppException {
  const ChatAttachmentSendException(
    super.message, {
    required this.upload,
    super.code,
  });

  final UploadedChatAttachment upload;
}

class ChatMessagePage {
  const ChatMessagePage({required this.items, required this.nextCursor});

  final List<ChatMessage> items;
  final ChatCursor? nextCursor;
}

class ChatRepository {
  static const pageSize = 30;
  static const inboxPageSize = 20;
  static const unreadRoomLimit = 50;
  static const _roomSelection = '''
    id, listing_id, participant_one, participant_two,
    last_message, last_message_at, unread_count, created_at
  ''';
  static const _messageSelection = '''
    id, sender_id, message, message_type, created_at,
    attachment_path, attachment_name, attachment_content_type,
    attachment_size_bytes
  ''';
  static final _uuidPattern = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-8][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$',
  );

  ChatRepository({SupabaseClient? client, MediaUploader? mediaUploader})
    : _clientOverride = client,
      _mediaUploaderOverride = mediaUploader;

  final SupabaseClient? _clientOverride;
  final MediaUploader? _mediaUploaderOverride;
  late final SupabaseClient _client =
      _clientOverride ?? Supabase.instance.client;
  late final MediaUploader _mediaUploader =
      _mediaUploaderOverride ?? SupabaseMediaUploader(client: _client);

  Future<String> openRoom({
    required String currentUid,
    required Listing listing,
  }) async {
    _requireUser(currentUid);
    _requireUuid(listing.id, 'listing');
    if (currentUid == listing.ownerId) {
      throw const AppException('You cannot chat with yourself.');
    }
    try {
      final result = await _client.rpc(
        'open_chat_room',
        params: {'p_listing_id': listing.id},
      );
      if (result is! String || !_uuidPattern.hasMatch(result)) {
        throw const AppException('The chat room could not be opened.');
      }
      return result;
    } on PostgrestException catch (error) {
      throw _mapDatabaseError(error, 'open this chat');
    }
  }

  Future<ChatRoom> getRoom(String roomId) async {
    _requireUser();
    _requireUuid(roomId, 'chat');
    try {
      final row = await _client
          .from('chat_rooms')
          .select('$_roomSelection, listings(title, thumbnail_url)')
          .eq('id', roomId)
          .maybeSingle();
      if (row == null) {
        throw const AppException('This chat no longer exists.');
      }
      return _roomFromRow(row);
    } on PostgrestException catch (error) {
      throw _mapDatabaseError(error, 'load this chat');
    }
  }

  Future<ChatRoomsPage> getRoomsPage(
    String uid, {
    ChatRoomCursor? startAfter,
    int limit = inboxPageSize,
  }) async {
    _requireUser(uid);
    _requirePageLimit(limit);
    if (startAfter != null) _requireUuid(startAfter.id, 'chat');
    try {
      var query = _client
          .from('chat_rooms')
          .select('$_roomSelection, listings(title, thumbnail_url)');
      if (startAfter == null) {
        query = query.or('participant_one.eq.$uid,participant_two.eq.$uid');
      } else if (startAfter.lastMessageAt == null) {
        query = query.or(
          'and('
          'or(participant_one.eq.$uid,participant_two.eq.$uid),'
          'last_message_at.is.null,'
          'id.lt.${startAfter.id}'
          ')',
        );
      } else {
        final timestamp = startAfter.lastMessageAt!.toUtc().toIso8601String();
        query = query.or(
          'and('
          'or(participant_one.eq.$uid,participant_two.eq.$uid),'
          'or(last_message_at.lt.$timestamp,'
          'and(last_message_at.eq.$timestamp,id.lt.${startAfter.id}),'
          'last_message_at.is.null)'
          ')',
        );
      }
      final rows = await query
          .order('last_message_at', ascending: false, nullsFirst: false)
          .order('id', ascending: false)
          .limit(limit + 1);
      final pageRows = rows.take(limit).toList(growable: false);
      final items = pageRows.map(_roomFromRow).toList(growable: false);
      final hasMore = rows.length > limit;
      return ChatRoomsPage(
        items: items,
        nextCursor: hasMore
            ? ChatRoomCursor(
                lastMessageAt: items.last.lastMessageAt,
                id: items.last.id,
              )
            : null,
      );
    } on PostgrestException catch (error) {
      throw _mapDatabaseError(error, 'load conversations');
    }
  }

  Stream<ChatRoomChange> watchRoomChanges(String uid) {
    _requireUser(uid);
    late final StreamController<PostgresChangePayload> controller;
    var cancelled = false;
    final channel = _client.channel(
      'chat-rooms-$uid-${DateTime.now().microsecondsSinceEpoch}',
    );

    void addChange(PostgresChangePayload payload) {
      if (!cancelled && !controller.isClosed) controller.add(payload);
    }

    for (final participantColumn in ['participant_one', 'participant_two']) {
      for (final event in [
        PostgresChangeEvent.insert,
        PostgresChangeEvent.update,
      ]) {
        channel.onPostgresChanges(
          event: event,
          schema: 'public',
          table: 'chat_rooms',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: participantColumn,
            value: uid,
          ),
          callback: addChange,
        );
      }
    }

    controller = StreamController<PostgresChangePayload>(
      onListen: () {
        channel.subscribe((status, error) {
          if (!cancelled &&
              (status == RealtimeSubscribeStatus.channelError ||
                  status == RealtimeSubscribeStatus.timedOut ||
                  status == RealtimeSubscribeStatus.closed)) {
            controller.addError(
              error ?? const AppException('Chat updates are unavailable.'),
            );
          }
        });
      },
      onCancel: () async {
        cancelled = true;
        await _client.removeChannel(channel);
      },
    );

    return controller.stream.asyncMap((payload) async {
      final isDelete = payload.eventType == PostgresChangeEvent.delete;
      final row = isDelete ? payload.oldRecord : payload.newRecord;
      final roomId = row['id'];
      if (roomId is! String) {
        throw const AppException('A chat update contains invalid data.');
      }
      if (isDelete) return ChatRoomChange.deleted(roomId);
      final listingDetails = await _loadListingDetails([row]);
      return ChatRoomChange.updated(
        _roomFromRow(row, listingDetails: listingDetails),
      );
    });
  }

  Stream<ChatMessagePage> watchRecentMessages(
    String roomId, {
    int limit = pageSize,
  }) {
    _requireUser();
    _requireUuid(roomId, 'chat');
    _requirePageLimit(limit);
    return _client
        .from('chat_messages')
        .stream(primaryKey: const ['id'])
        .eq('room_id', roomId)
        .order('created_at', ascending: false)
        .order('id', ascending: false)
        .limit(limit)
        .asyncMap((rows) => _messagePageWithSignedAttachments(rows, limit));
  }

  Future<ChatMessagePage> getOlderMessages(
    String roomId, {
    required ChatCursor startAfter,
    int limit = pageSize,
  }) async {
    _requireUser();
    _requireUuid(roomId, 'chat');
    _requireUuid(startAfter.id, 'message');
    _requirePageLimit(limit);
    try {
      final timestamp = startAfter.createdAt.toUtc().toIso8601String();
      final rows = await _client
          .from('chat_messages')
          .select(_messageSelection)
          .eq('room_id', roomId)
          .or(
            'created_at.lt.$timestamp,'
            'and(created_at.eq.$timestamp,id.lt.${startAfter.id})',
          )
          .order('created_at', ascending: false)
          .order('id', ascending: false)
          .limit(limit);
      return await _messagePageWithSignedAttachments(rows, limit);
    } on PostgrestException catch (error) {
      throw _mapDatabaseError(error, 'load earlier messages');
    }
  }

  Future<void> markRead(String roomId, String uid) async {
    _requireUser(uid);
    _requireUuid(roomId, 'chat');
    try {
      await _client.rpc('mark_chat_read', params: {'p_room_id': roomId});
    } on PostgrestException catch (error) {
      throw _mapDatabaseError(error, 'mark this chat as read');
    }
  }

  Future<void> sendMessage({
    required String roomId,
    required String senderId,
    required String text,
  }) async {
    _requireUser(senderId);
    _requireUuid(roomId, 'chat');
    final normalized = text.trim();
    if (normalized.isEmpty || normalized.length > 1000) {
      throw const AppException('Messages must be 1 to 1000 characters.');
    }
    try {
      await _client.rpc(
        'send_chat_message',
        params: {'p_room_id': roomId, 'p_message': normalized},
      );
    } on PostgrestException catch (error) {
      throw _mapDatabaseError(error, 'send this message');
    }
  }

  Future<UploadedChatAttachment> sendAttachmentMessage({
    required String roomId,
    required String senderId,
    required PickedMediaFile file,
    required String text,
    UploadedChatAttachment? existingUpload,
    required CancelToken cancelToken,
    void Function(double progress)? onProgress,
  }) async {
    _requireUser(senderId);
    _requireUuid(roomId, 'chat');
    final normalized = text.trim();
    if (normalized.length > 1000) {
      throw const AppException('Messages must be 1 to 1000 characters.');
    }

    final upload =
        existingUpload ??
        await _mediaUploader.uploadChatAttachment(
          file,
          roomId: roomId,
          cancelToken: cancelToken,
          onProgress: onProgress,
        );
    developer.log(
      'attachment_rpc_start bytes=${upload.sizeInBytes} '
      'mime=${upload.contentType}',
      name: 'arua.chat_attachment',
    );
    try {
      await _client.rpc(
        'send_chat_attachment_message',
        params: {
          'p_room_id': roomId,
          'p_message': normalized,
          'p_storage_path': upload.storagePath,
          'p_attachment_name': upload.name,
          'p_content_type': upload.contentType,
          'p_size_bytes': upload.sizeInBytes,
        },
      );
      developer.log('attachment_rpc_complete', name: 'arua.chat_attachment');
      return upload;
    } on Object catch (error) {
      final errorCode = error is PostgrestException ? error.code : null;
      final safeCode =
          errorCode != null &&
              RegExp(r'^[A-Za-z0-9_-]{1,32}$').hasMatch(errorCode)
          ? errorCode
          : 'none';
      developer.log(
        'attachment_rpc_failed type=${error.runtimeType} code=$safeCode',
        name: 'arua.chat_attachment',
      );
      final appError = error is PostgrestException
          ? _mapDatabaseError(error, 'send this attachment')
          : const AppException('Unable to send the attachment. Please retry.');
      Map<String, dynamic>? existingMessage;
      try {
        existingMessage = await _client
            .from('chat_messages')
            .select('id')
            .eq('attachment_path', upload.storagePath)
            .maybeSingle();
      } on Object {
        throw ChatAttachmentSendException(
          appError.message,
          upload: upload,
          code: appError.code,
        );
      }
      if (existingMessage != null) {
        developer.log(
          'attachment_rpc_recovered_from_persisted_message',
          name: 'arua.chat_attachment',
        );
        return upload;
      }
      throw ChatAttachmentSendException(
        appError.message,
        upload: upload,
        code: appError.code,
      );
    }
  }

  Future<String> createAttachmentSignedUrl(String storagePath) async {
    _requireUser();
    if (!_isChatAttachmentPath(storagePath)) {
      throw const AppException('The attachment identifier is invalid.');
    }
    try {
      return await _client.storage
          .from('chat-attachments')
          .createSignedUrl(storagePath, 300);
    } on StorageException catch (error) {
      throw AppException(
        'Unable to open this attachment.',
        code: error.statusCode,
      );
    }
  }

  Future<Map<String, Map<String, dynamic>>> _loadListingDetails(
    List<Map<String, dynamic>> rows,
  ) async {
    final listingIds = rows
        .map((row) => row['listing_id'])
        .whereType<String>()
        .toSet()
        .toList(growable: false);
    if (listingIds.isEmpty) return const {};
    try {
      final results = await _client
          .from('listings')
          .select('id, title, thumbnail_url')
          .inFilter('id', listingIds);
      return {
        for (final row in results)
          if (row['id'] is String) row['id'] as String: row,
      };
    } on PostgrestException catch (error) {
      throw _mapDatabaseError(error, 'load chat listing details');
    }
  }

  ChatRoom _roomFromRow(
    Map<String, dynamic> row, {
    Map<String, Map<String, dynamic>> listingDetails = const {},
  }) {
    final id = row['id'];
    final listingId = row['listing_id'];
    final first = row['participant_one'];
    final second = row['participant_two'];
    final lastMessage = row['last_message'];
    final lastMessageAt = _parseDate(row['last_message_at']);
    final createdAt = _parseDate(row['created_at']);
    final rawUnread = row['unread_count'];
    if (id is! String ||
        listingId is! String ||
        first is! String ||
        second is! String ||
        first == second ||
        lastMessage is! String ||
        createdAt == null ||
        rawUnread is! Map) {
      throw const AppException('This chat contains invalid data.');
    }
    final unreadCount = <String, int>{};
    for (final entry in rawUnread.entries) {
      if (entry.key is! String ||
          entry.value is! num ||
          (entry.value as num) < 0) {
        throw const AppException('This chat contains invalid unread data.');
      }
      unreadCount[entry.key as String] = (entry.value as num).toInt();
    }
    final joinedListing = row['listings'];
    final listing = joinedListing is Map
        ? Map<String, dynamic>.from(joinedListing)
        : listingDetails[listingId];
    final title = listing?['title'];
    final thumbnail = listing?['thumbnail_url'];
    return ChatRoom(
      id: id,
      participants: List.unmodifiable([first, second]),
      listingId: listingId,
      listingTitle: title is String ? title : 'Listing unavailable',
      listingThumb: thumbnail is String ? thumbnail : '',
      lastMessage: lastMessage,
      lastMessageAt: lastMessageAt,
      unreadCount: Map.unmodifiable(unreadCount),
      createdAt: createdAt,
    );
  }

  ChatMessagePage _messagePage(List<Map<String, dynamic>> rows, int limit) {
    final items = rows.map(_messageFromRow).toList(growable: false);
    return ChatMessagePage(
      items: items,
      nextCursor: items.length < limit
          ? null
          : ChatCursor(createdAt: items.last.createdAt, id: items.last.id),
    );
  }

  ChatMessage _messageFromRow(Map<String, dynamic> row) {
    final id = row['id'];
    final senderId = row['sender_id'];
    final text = row['message'];
    final createdAt = _parseDate(row['created_at']);
    final messageType = row['message_type'];
    final attachmentPath = row['attachment_path'];
    final attachmentName = row['attachment_name'];
    final attachmentContentType = row['attachment_content_type'];
    final attachmentSize = row['attachment_size_bytes'];
    final hasAttachmentData =
        attachmentPath != null ||
        attachmentName != null ||
        attachmentContentType != null ||
        attachmentSize != null;
    ChatAttachment? attachment;
    if (hasAttachmentData) {
      if (attachmentPath is! String ||
          !_isChatAttachmentPath(attachmentPath) ||
          attachmentName is! String ||
          attachmentName.isEmpty ||
          attachmentContentType is! String ||
          attachmentSize is! num ||
          attachmentSize <= 0 ||
          attachmentSize > ChatAttachmentValidator.maxBytes ||
          messageType != 'file') {
        throw const AppException('A chat attachment contains invalid data.');
      }
      attachment = ChatAttachment(
        storagePath: attachmentPath,
        name: attachmentName,
        contentType: attachmentContentType,
        sizeInBytes: attachmentSize.toInt(),
      );
    } else if (messageType != 'text') {
      throw const AppException('A chat message contains an invalid type.');
    }
    if (id is! String ||
        senderId is! String ||
        text is! String ||
        createdAt == null) {
      throw const AppException('A chat message contains invalid data.');
    }
    return ChatMessage(
      id: id,
      senderId: senderId,
      text: text,
      createdAt: createdAt,
      attachment: attachment,
    );
  }

  Future<ChatMessagePage> _messagePageWithSignedAttachments(
    List<Map<String, dynamic>> rows,
    int limit,
  ) async {
    final page = _messagePage(rows, limit);
    final paths = page.items
        .map((message) => message.attachment?.storagePath)
        .whereType<String>()
        .toList(growable: false);
    if (paths.isEmpty) return page;

    try {
      final results = await _client.storage
          .from('chat-attachments')
          .createSignedUrlsResult(paths, 300);
      final signedUrls = <String, String>{
        for (final result in results)
          if (result case SignedUrlSuccess(:final path, :final signedUrl))
            path: signedUrl,
      };
      return ChatMessagePage(
        items: [
          for (final message in page.items)
            if (message.attachment == null)
              message
            else
              ChatMessage(
                id: message.id,
                senderId: message.senderId,
                text: message.text,
                createdAt: message.createdAt,
                attachment: message.attachment!.withSignedUrl(
                  signedUrls[message.attachment!.storagePath],
                ),
              ),
        ],
        nextCursor: page.nextCursor,
      );
    } on StorageException {
      return page;
    }
  }

  bool _isChatAttachmentPath(String path) {
    final parts = path.split('/');
    return parts.length == 3 &&
        _uuidPattern.hasMatch(parts[0]) &&
        _uuidPattern.hasMatch(parts[1]) &&
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}\.(csv|doc|docx|jpeg|jpg|pdf|png|txt|webp|xls|xlsx)$',
          caseSensitive: false,
        ).hasMatch(parts[2]);
  }

  DateTime? _parseDate(Object? value) =>
      value is String ? DateTime.tryParse(value) : null;

  void _requireUser([String? expectedId]) {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const AppException('Sign in to use chat.');
    }
    if (expectedId != null && user.id != expectedId) {
      throw const AppException('You can only use chat with your own account.');
    }
  }

  void _requireUuid(String value, String kind) {
    if (!_uuidPattern.hasMatch(value)) {
      throw AppException('The $kind identifier is invalid.');
    }
  }

  static int compareChatRoomsNewestFirst(ChatRoom first, ChatRoom second) {
    final firstActivity = first.lastMessageAt;
    final secondActivity = second.lastMessageAt;
    if (firstActivity != null && secondActivity == null) return -1;
    if (firstActivity == null && secondActivity != null) return 1;
    if (firstActivity != null && secondActivity != null) {
      final byActivity = secondActivity.compareTo(firstActivity);
      if (byActivity != 0) return byActivity;
    }
    return second.id.compareTo(first.id);
  }

  static List<ChatMessage> mergeChatMessages(Iterable<ChatMessage> messages) {
    final byId = <String, ChatMessage>{};
    for (final message in messages) {
      byId[message.id] = message;
    }
    final sorted = byId.values.toList()
      ..sort((first, second) {
        final byTimestamp = second.createdAt.compareTo(first.createdAt);
        return byTimestamp != 0 ? byTimestamp : second.id.compareTo(first.id);
      });
    return List.unmodifiable(sorted);
  }

  void _requirePageLimit(int limit) {
    if (limit < 1 || limit > 100) {
      throw const AppException('Page size must be between 1 and 100.');
    }
  }

  AppException _mapDatabaseError(PostgrestException error, String operation) {
    final message = switch (error.code) {
      '42501' => 'You are not allowed to $operation.',
      'P0001' => error.message,
      '23503' => 'The listing or chat is no longer available.',
      _ => 'Unable to $operation. Please try again.',
    };
    return AppException(message, code: error.code);
  }
}
