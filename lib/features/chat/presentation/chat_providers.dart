import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/chat_repository.dart';

final chatRepositoryProvider = Provider<ChatRepository>(
  (ref) => ChatRepository(),
);

final chatRoomChangesProvider = StreamProvider.family<ChatRoomChange, String>((
  ref,
  uid,
) {
  return ref.watch(chatRepositoryProvider).watchRoomChanges(uid);
});

final chatRoomsProvider = StreamProvider<List<ChatRoom>>((ref) async* {
  final user = await watchCurrentAuthUser(ref);
  if (user == null) {
    yield const [];
    return;
  }

  final repository = ref.watch(chatRepositoryProvider);
  final changes = StreamController<ChatRoomChange>();
  final pendingChanges = <ChatRoomChange>[];
  var snapshotLoaded = false;
  final subscription = repository.watchRoomChanges(user.id).listen((change) {
    if (snapshotLoaded) {
      changes.add(change);
    } else {
      pendingChanges.add(change);
    }
  }, onError: changes.addError);
  try {
    var rooms = (await repository.getRoomsPage(
      user.id,
      limit: ChatRepository.unreadRoomLimit,
    )).items;
    for (final change in pendingChanges) {
      rooms = applyChatRoomChange(
        rooms,
        change,
        user.id,
        limit: ChatRepository.unreadRoomLimit,
      );
    }
    pendingChanges.clear();
    snapshotLoaded = true;
    yield rooms;

    await for (final change in changes.stream) {
      rooms = applyChatRoomChange(
        rooms,
        change,
        user.id,
        limit: ChatRepository.unreadRoomLimit,
      );
      yield rooms;
    }
  } finally {
    await subscription.cancel();
    await changes.close();
  }
});

final chatInboxProvider =
    AsyncNotifierProvider<ChatInboxController, ChatInboxState>(
      ChatInboxController.new,
    );

final chatRoomProvider = FutureProvider.family<ChatRoom, String>((
  ref,
  roomId,
) async {
  final user = await watchCurrentAuthUser(ref);
  if (user == null) {
    throw const AppException('Sign in to view this conversation.');
  }
  return ref.watch(chatRepositoryProvider).getRoom(roomId);
});

final chatMessagesProvider = StreamProvider.family<ChatMessagePage, String>((
  ref,
  roomId,
) async* {
  final user = await watchCurrentAuthUser(ref);
  if (user == null) {
    throw const AppException('Sign in to view this conversation.');
  }
  yield* ref
      .watch(chatRepositoryProvider)
      .watchRecentMessages(roomId, limit: ChatRepository.pageSize);
});

final totalUnreadChatsProvider = Provider<int>((ref) {
  final uid = ref.watch(supabaseAuthStateProvider).asData?.value?.id;
  final rooms = ref.watch(chatRoomsProvider).asData?.value;
  if (uid == null || rooms == null) return 0;
  return rooms
      .where((room) => room.participants.contains(uid))
      .fold(0, (sum, room) => sum + room.unreadFor(uid));
});

class ChatInboxState {
  const ChatInboxState({
    required this.items,
    required this.nextCursor,
    this.isLoadingMore = false,
    this.loadMoreError,
  });

  final List<ChatRoom> items;
  final ChatRoomCursor? nextCursor;
  final bool isLoadingMore;
  final Object? loadMoreError;

  bool get hasMore => nextCursor != null;
}

class ChatInboxController extends AsyncNotifier<ChatInboxState> {
  String? _uid;
  int _generation = 0;
  bool _initializing = false;
  final List<ChatRoomChange> _pendingChanges = [];
  Object? _pendingError;
  StackTrace? _pendingErrorStackTrace;

  @override
  Future<ChatInboxState> build() async {
    final generation = ++_generation;
    _pendingChanges.clear();
    _pendingError = null;
    _pendingErrorStackTrace = null;
    _initializing = true;

    final user = await watchCurrentAuthUser(ref);
    _uid = user?.id;
    if (user == null) {
      _initializing = false;
      return const ChatInboxState(items: [], nextCursor: null);
    }

    ref.listen(chatRoomChangesProvider(user.id), (previous, next) {
      if (!ref.mounted || generation != _generation || _uid != user.id) return;
      if (next.hasError) {
        final error = next.error!;
        final stackTrace = next.stackTrace ?? StackTrace.current;
        if (_initializing || state.asData == null) {
          _pendingError = error;
          _pendingErrorStackTrace = stackTrace;
        } else {
          state = AsyncError(error, stackTrace);
        }
        return;
      }

      final change = next.asData?.value;
      if (change == null) return;
      if (_initializing || state.asData == null) {
        _pendingChanges.add(change);
      } else {
        _applyChange(change, user.id);
      }
    });

    final page = await ref.watch(chatRepositoryProvider).getRoomsPage(user.id);
    if (!ref.mounted || generation != _generation) {
      return const ChatInboxState(items: [], nextCursor: null);
    }
    if (_pendingError != null) {
      final error = _pendingError!;
      final stackTrace = _pendingErrorStackTrace ?? StackTrace.current;
      _initializing = false;
      Error.throwWithStackTrace(error, stackTrace);
    }

    var inbox = ChatInboxState(items: page.items, nextCursor: page.nextCursor);
    for (final change in _pendingChanges) {
      inbox = _applyToInbox(inbox, change, user.id);
    }
    _pendingChanges.clear();
    _initializing = false;
    return inbox;
  }

  Future<void> loadMore() async {
    final current = state.asData?.value;
    final uid = _uid;
    final cursor = current?.nextCursor;
    if (uid == null ||
        current == null ||
        cursor == null ||
        current.isLoadingMore) {
      return;
    }

    final generation = _generation;
    state = AsyncData(
      ChatInboxState(
        items: current.items,
        nextCursor: cursor,
        isLoadingMore: true,
      ),
    );
    try {
      final page = await ref
          .read(chatRepositoryProvider)
          .getRoomsPage(uid, startAfter: cursor);
      if (!ref.mounted || generation != _generation) return;
      final latest = state.asData?.value;
      if (latest == null) return;
      state = AsyncData(
        ChatInboxState(
          items: _mergeRoomLists(latest.items, page.items),
          nextCursor: page.nextCursor,
        ),
      );
    } on Object catch (error) {
      if (!ref.mounted || generation != _generation) return;
      final latest = state.asData?.value;
      if (latest == null) return;
      state = AsyncData(
        ChatInboxState(
          items: latest.items,
          nextCursor: latest.nextCursor,
          loadMoreError: error,
        ),
      );
    }
  }

  void _applyChange(ChatRoomChange change, String uid) {
    final current = state.asData?.value;
    if (current == null) {
      _pendingChanges.add(change);
      return;
    }
    state = AsyncData(_applyToInbox(current, change, uid));
  }

  ChatInboxState _applyToInbox(
    ChatInboxState inbox,
    ChatRoomChange change,
    String uid,
  ) => ChatInboxState(
    items: applyChatRoomChange(inbox.items, change, uid),
    nextCursor: inbox.nextCursor,
    isLoadingMore: inbox.isLoadingMore,
    loadMoreError: inbox.loadMoreError,
  );
}

List<ChatRoom> applyChatRoomChange(
  List<ChatRoom> rooms,
  ChatRoomChange change,
  String uid, {
  int? limit,
}) {
  final updated = {for (final room in rooms) room.id: room};
  if (change.deleted) {
    updated.remove(change.roomId);
  } else {
    final room = change.room!;
    if (room.participants.contains(uid)) {
      updated[room.id] = room;
    } else {
      updated.remove(room.id);
    }
  }
  final sorted = updated.values.toList()
    ..sort(ChatRepository.compareChatRoomsNewestFirst);
  return List.unmodifiable(limit == null ? sorted : sorted.take(limit));
}

List<ChatRoom> _mergeRoomLists(List<ChatRoom> existing, List<ChatRoom> page) {
  final rooms = {for (final room in page) room.id: room};
  for (final room in existing) {
    rooms[room.id] = room;
  }
  final sorted = rooms.values.toList()
    ..sort(ChatRepository.compareChatRoomsNewestFirst);
  return List.unmodifiable(sorted);
}
