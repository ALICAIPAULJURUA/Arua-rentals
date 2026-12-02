import 'dart:async';
import 'dart:typed_data';

import 'package:arua_rentals/features/auth/presentation/auth_providers.dart';
import 'package:arua_rentals/features/chat/data/chat_repository.dart';
import 'package:arua_rentals/features/chat/presentation/chat_providers.dart';
import 'package:arua_rentals/features/chat/presentation/chat_room_screen.dart';
import 'package:arua_rentals/features/chat/presentation/chat_time_format.dart';
import 'package:arua_rentals/features/favorites/presentation/favorites_providers.dart';
import 'package:arua_rentals/features/listings/data/listing.dart';
import 'package:arua_rentals/features/listings/data/media_uploader.dart';
import 'package:arua_rentals/features/listings/presentation/listing_detail_screen.dart';
import 'package:file_picker/file_picker.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

const _tenantId = 'a0000000-0000-4000-8000-000000000001';
const _ownerId = 'a0000000-0000-4000-8000-000000000002';

void main() {
  test('sorts rooms with no message after active rooms deterministically', () {
    final rooms = applyChatRoomChange(
      [
        _room('empty-a', lastMessageAt: null),
        _room('active', lastMessageAt: DateTime(2026, 1, 2)),
      ],
      ChatRoomChange.updated(_room('empty-z', lastMessageAt: null)),
      _tenantId,
    );

    expect(rooms.map((room) => room.id), ['active', 'empty-z', 'empty-a']);
  });

  test(
    'inbox pagination deduplicates rooms and applies live unread updates',
    () async {
      final firstRoom = _room('room-one', lastMessageAt: DateTime(2026, 1, 2));
      final secondRoom = _room('room-two', lastMessageAt: DateTime(2026, 1, 1));
      final repository = _FakeChatRepository(
        firstPage: ChatRoomsPage(
          items: [firstRoom],
          nextCursor: ChatRoomCursor(
            lastMessageAt: firstRoom.lastMessageAt,
            id: firstRoom.id,
          ),
        ),
        secondPage: ChatRoomsPage(
          items: [firstRoom, secondRoom],
          nextCursor: null,
        ),
      );
      final container = _container(repository);
      final subscription = container.listen(chatInboxProvider, (_, _) {});
      addTearDown(() async {
        subscription.close();
        container.dispose();
        await repository.dispose();
      });

      final initial = await container
          .read(chatInboxProvider.future)
          .timeout(const Duration(seconds: 5));
      expect(initial.items.map((room) => room.id), ['room-one']);
      await container.read(chatInboxProvider.notifier).loadMore();
      expect(
        container
            .read(chatInboxProvider)
            .requireValue
            .items
            .map((room) => room.id),
        ['room-one', 'room-two'],
      );

      repository.emit(
        ChatRoomChange.updated(
          _room('room-two', lastMessageAt: DateTime(2026, 1, 3), unread: 2),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      final updated = container.read(chatInboxProvider).requireValue;
      expect(updated.items.first.id, 'room-two');
      expect(updated.items.first.unreadFor(_tenantId), 2);
    },
  );

  testWidgets('switching chat rooms displays only the selected room state', (
    tester,
  ) async {
    final roomA = _room(
      'room-a',
      title: 'Room A',
      lastMessageAt: DateTime(2026, 1, 2),
    );
    final roomB = _room(
      'room-b',
      title: 'Room B',
      lastMessageAt: DateTime(2026, 1, 3),
    );
    final repository = _FakeChatRepository();
    final roomId = ValueNotifier('room-a');
    addTearDown(roomId.dispose);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await repository.dispose();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          supabaseAuthStateProvider.overrideWith(
            (ref) => Stream.value(_authUser),
          ),
          chatRepositoryProvider.overrideWithValue(repository),
          chatRoomProvider.overrideWith(
            (ref, id) async => id == 'room-a' ? roomA : roomB,
          ),
          chatMessagesProvider.overrideWith(
            (ref, id) => Stream.value(_messagePage(id)),
          ),
        ],
        child: MaterialApp(
          home: ValueListenableBuilder(
            valueListenable: roomId,
            builder: (context, id, child) => ChatRoomScreen(roomId: id),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Room A'), findsOneWidget);
    expect(find.text('Room A latest message'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Draft for room A');
    roomId.value = 'room-b';
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Room B'), findsOneWidget);
    expect(find.text('Room B latest message'), findsOneWidget);
    expect(find.text('Room A latest message'), findsNothing);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '',
    );
    expect(repository.markedReadRooms, containsAll(['room-a', 'room-b']));
    expect(tester.takeException(), isNull);
  });

  testWidgets('renders the newest message above earlier messages', (
    tester,
  ) async {
    final repository = _FakeChatRepository();
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await repository.dispose();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          supabaseAuthStateProvider.overrideWith(
            (ref) => Stream.value(_authUser),
          ),
          chatRepositoryProvider.overrideWithValue(repository),
          chatRoomProvider.overrideWith(
            (ref, id) async =>
                _room(id, title: 'Arua room', lastMessageAt: DateTime(2026)),
          ),
          chatMessagesProvider.overrideWith(
            (ref, id) => Stream.value(
              ChatMessagePage(
                items: [
                  _message(
                    'newest-message',
                    'Newest message',
                    DateTime(2026, 2),
                  ),
                  _message(
                    'earlier-message',
                    'Earlier message',
                    DateTime(2026, 1),
                  ),
                ],
                nextCursor: null,
              ),
            ),
          ),
        ],
        child: const MaterialApp(home: ChatRoomScreen(roomId: 'room-a')),
      ),
    );
    await tester.pumpAndSettle();

    final newestPosition = tester.getTopLeft(find.text('Newest message')).dy;
    final earlierPosition = tester.getTopLeft(find.text('Earlier message')).dy;
    expect(newestPosition, lessThan(earlierPosition));
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows local message times and separates calendar days', (
    tester,
  ) async {
    final repository = _FakeChatRepository();
    final newestTime = DateTime(2026, 2, 2, 10);
    final earlierTime = DateTime(2026, 2, 1, 9);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await repository.dispose();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          supabaseAuthStateProvider.overrideWith(
            (ref) => Stream.value(_authUser),
          ),
          chatRepositoryProvider.overrideWithValue(repository),
          chatRoomProvider.overrideWith(
            (ref, id) async =>
                _room(id, title: 'Arua room', lastMessageAt: newestTime),
          ),
          chatMessagesProvider.overrideWith(
            (ref, id) => Stream.value(
              ChatMessagePage(
                items: [
                  _message('latest', 'Latest', newestTime),
                  _message('earlier', 'Earlier', earlierTime),
                ],
                nextCursor: null,
              ),
            ),
          ),
        ],
        child: const MaterialApp(home: ChatRoomScreen(roomId: 'room-a')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Feb 2, 2026'), findsOneWidget);
    expect(find.text('Feb 1, 2026'), findsOneWidget);
    expect(find.text(formatChatMessageTime(newestTime)), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('renders an existing linked chat attachment', (tester) async {
    final repository = _FakeChatRepository();
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await repository.dispose();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          supabaseAuthStateProvider.overrideWith(
            (ref) => Stream.value(_authUser),
          ),
          chatRepositoryProvider.overrideWithValue(repository),
          chatRoomProvider.overrideWith(
            (ref, id) async =>
                _room(id, title: 'Arua room', lastMessageAt: DateTime(2026)),
          ),
          chatMessagesProvider.overrideWith(
            (ref, id) => Stream.value(
              ChatMessagePage(
                items: [
                  ChatMessage(
                    id: 'linked-file',
                    senderId: _ownerId,
                    text: 'Please review',
                    createdAt: DateTime(2026),
                    attachment: const ChatAttachment(
                      storagePath:
                          'room-a/$_ownerId/61000000-0000-4000-8000-000000000001.pdf',
                      name: 'lease.pdf',
                      contentType: 'application/pdf',
                      sizeInBytes: 8,
                    ),
                  ),
                ],
                nextCursor: null,
              ),
            ),
          ),
        ],
        child: const MaterialApp(home: ChatRoomScreen(roomId: 'room-a')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('lease.pdf'), findsOneWidget);
    expect(find.text('Please review'), findsOneWidget);
    expect(find.byTooltip('Open attachment'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'failed attachment send stays retryable and composer discard is local',
    (tester) async {
      final previousPicker = FilePickerPlatform.instance;
      FilePickerPlatform.instance = _SingleFilePickerPlatform(
        _MemoryPlatformFile(
          name: 'lease.pdf',
          bytes: Uint8List.fromList('%PDF-1.7'.codeUnits),
        ),
      );
      addTearDown(() => FilePickerPlatform.instance = previousPicker);

      const upload = UploadedChatAttachment(
        storagePath:
            'room-a/$_tenantId/61000000-0000-4000-8000-000000000001.pdf',
        name: 'lease.pdf',
        contentType: 'application/pdf',
        sizeInBytes: 8,
      );
      final repository = _FakeChatRepository(
        attachmentError: const ChatAttachmentSendException(
          'Unable to send the attachment.',
          upload: upload,
        ),
      );
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await repository.dispose();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            supabaseAuthStateProvider.overrideWith(
              (ref) => Stream.value(_authUser),
            ),
            chatRepositoryProvider.overrideWithValue(repository),
            chatRoomProvider.overrideWith(
              (ref, id) async =>
                  _room(id, title: 'Arua room', lastMessageAt: DateTime(2026)),
            ),
            chatMessagesProvider.overrideWith(
              (ref, id) => Stream.value(_messagePage(id)),
            ),
          ],
          child: const MaterialApp(home: ChatRoomScreen(roomId: 'room-a')),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Attach a file'));
      await tester.pumpAndSettle();
      expect(find.text('lease.pdf'), findsOneWidget);

      await tester.tap(find.byTooltip('Send message'));
      await tester.pumpAndSettle();
      expect(repository.attachmentSendCount, 1);
      expect(find.text('lease.pdf'), findsOneWidget);
      expect(find.textContaining('Ready to retry'), findsOneWidget);

      await tester.tap(find.widgetWithText(TextButton, 'Retry'));
      await tester.pumpAndSettle();
      expect(repository.attachmentSendCount, 2);
      expect(repository.attachmentExistingUploadPaths, [
        null,
        upload.storagePath,
      ]);

      await tester.tap(find.byTooltip('Remove attachment'));
      await tester.pumpAndSettle();
      expect(find.text('lease.pdf'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('starting a chat needs auth identity, not a loaded profile', (
    tester,
  ) async {
    final listing = _listing();
    final repository = _FakeChatRepository(openRoomResult: 'opened-room');
    final router = GoRouter(
      initialLocation: '/listing/${listing.id}',
      routes: [
        GoRoute(
          path: '/listing/:id',
          builder: (context, state) =>
              ListingDetailScreen(listingId: state.pathParameters['id']!),
        ),
        GoRoute(
          path: '/chat/:roomId',
          builder: (context, state) =>
              Scaffold(body: Text('Opened ${state.pathParameters['roomId']}')),
        ),
      ],
    );
    addTearDown(router.dispose);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await repository.dispose();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          supabaseAuthStateProvider.overrideWith(
            (ref) => Stream.value(_authUser),
          ),
          currentAppUserProvider.overrideWith((ref) async => null),
          listingDetailProvider.overrideWith((ref, id) async => listing),
          favoriteStatusProvider.overrideWith((ref, id) async => false),
          chatRepositoryProvider.overrideWithValue(repository),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Chat'));
    await tester.pumpAndSettle();

    expect(repository.openedBy, _tenantId);
    expect(find.text('Opened opened-room'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

ProviderContainer _container(_FakeChatRepository repository) =>
    ProviderContainer(
      overrides: [
        supabaseAuthStateProvider.overrideWith(
          (ref) => Stream.value(_authUser),
        ),
        chatRepositoryProvider.overrideWithValue(repository),
      ],
    );

final _authUser = supabase.User.fromJson({
  'id': _tenantId,
  'aud': 'authenticated',
  'role': 'authenticated',
  'email': 'tenant@example.test',
  'app_metadata': <String, dynamic>{},
  'user_metadata': <String, dynamic>{},
  'created_at': '2026-01-01T00:00:00.000Z',
});

ChatRoom _room(
  String id, {
  String? title,
  required DateTime? lastMessageAt,
  int unread = 0,
}) => ChatRoom(
  id: id,
  participants: const [_tenantId, _ownerId],
  listingId: 'listing-$id',
  listingTitle: title ?? id,
  listingThumb: '',
  lastMessage: 'Latest message',
  lastMessageAt: lastMessageAt,
  unreadCount: {_tenantId: unread, _ownerId: 0},
  createdAt: DateTime(2026, 1, 1),
);

ChatMessagePage _messagePage(String roomId) {
  if (roomId == 'room-b') {
    return ChatMessagePage(
      items: [
        _message('room-b-latest', 'Room B latest message', DateTime(2026)),
      ],
      nextCursor: null,
    );
  }
  return ChatMessagePage(
    items: [_message('room-a-latest', 'Room A latest message', DateTime(2026))],
    nextCursor: null,
  );
}

ChatMessage _message(String id, String text, DateTime createdAt) =>
    ChatMessage(id: id, senderId: _ownerId, text: text, createdAt: createdAt);

Listing _listing() => const Listing(
  id: 'listing-id',
  ownerId: _ownerId,
  ownerName: 'Arua Owner',
  ownerPhone: '+256700111222',
  type: ListingType.property,
  category: 'Rentals',
  title: 'Two-bedroom rental',
  description: 'A comfortable rental home.',
  priceUgx: 350000,
  priceUnit: ListingPriceUnit.month,
  area: 'Oli',
  amenities: [],
  imageUrls: [],
  thumbnailUrl: '',
  searchKeywords: [],
  status: ListingStatus.approved,
  ratingAvg: 0,
  ratingCount: 0,
  isFeatured: false,
);

class _FakeChatRepository extends ChatRepository {
  _FakeChatRepository({
    this.firstPage,
    this.secondPage,
    this.openRoomResult,
    this.attachmentError,
  }) : super();

  final ChatRoomsPage? firstPage;
  final ChatRoomsPage? secondPage;
  final String? openRoomResult;
  final Object? attachmentError;
  final _changes = StreamController<ChatRoomChange>.broadcast();
  final markedReadRooms = <String>[];
  final attachmentExistingUploadPaths = <String?>[];
  String? openedBy;
  int attachmentSendCount = 0;

  void emit(ChatRoomChange change) => _changes.add(change);

  Future<void> dispose() => _changes.close();

  @override
  Future<String> openRoom({
    required String currentUid,
    required Listing listing,
  }) async {
    openedBy = currentUid;
    return openRoomResult ?? 'opened-room';
  }

  @override
  Future<ChatRoomsPage> getRoomsPage(
    String uid, {
    ChatRoomCursor? startAfter,
    int limit = ChatRepository.inboxPageSize,
  }) async => startAfter == null
      ? firstPage ?? const ChatRoomsPage(items: [], nextCursor: null)
      : secondPage ?? const ChatRoomsPage(items: [], nextCursor: null);

  @override
  Stream<ChatRoomChange> watchRoomChanges(String uid) => _changes.stream;

  @override
  Future<ChatRoom> getRoom(String roomId) async =>
      _room(roomId, lastMessageAt: DateTime(2026));

  @override
  Stream<ChatMessagePage> watchRecentMessages(
    String roomId, {
    int limit = ChatRepository.pageSize,
  }) => Stream.value(_messagePage(roomId));

  @override
  Future<ChatMessagePage> getOlderMessages(
    String roomId, {
    required ChatCursor startAfter,
    int limit = ChatRepository.pageSize,
  }) async => const ChatMessagePage(items: [], nextCursor: null);

  @override
  Future<UploadedChatAttachment> sendAttachmentMessage({
    required String roomId,
    required String senderId,
    required PickedMediaFile file,
    required String text,
    UploadedChatAttachment? existingUpload,
    required CancelToken cancelToken,
    void Function(double progress)? onProgress,
  }) async {
    attachmentSendCount++;
    attachmentExistingUploadPaths.add(existingUpload?.storagePath);
    final error = attachmentError;
    if (error != null) throw error;
    return existingUpload ??
        const UploadedChatAttachment(
          storagePath:
              'room-a/$_tenantId/61000000-0000-4000-8000-000000000001.pdf',
          name: 'lease.pdf',
          contentType: 'application/pdf',
          sizeInBytes: 8,
        );
  }

  @override
  Future<void> markRead(String roomId, String uid) async {
    markedReadRooms.add(roomId);
  }
}

base class _SingleFilePickerPlatform extends FilePickerPlatform {
  _SingleFilePickerPlatform(this.file);

  final PlatformFile file;

  @override
  Future<PlatformFile?> pickFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async => file;
}

base class _MemoryPlatformFile extends PlatformFile {
  _MemoryPlatformFile({required this.name, required this.bytes});

  @override
  final String name;

  final Uint8List bytes;

  @override
  String get extension => 'pdf';

  @override
  String? get path => null;

  @override
  Uri get uri => Uri.parse('memory://chat-attachment/$name');

  @override
  get xFile => throw UnsupportedError('Not used by this test.');

  @override
  int? lengthSync() => bytes.length;

  @override
  Future<int> length() async => bytes.length;

  @override
  Future<Uint8List> readAsBytes() async => bytes;

  @override
  Stream<Uint8List> readAsByteStream() => Stream<Uint8List>.value(bytes);
}
