import 'dart:convert';
import 'dart:typed_data';

import 'package:arua_rentals/core/errors/app_exception.dart';
import 'package:arua_rentals/features/chat/data/chat_repository.dart';
import 'package:arua_rentals/features/listings/data/listing.dart';
import 'package:arua_rentals/features/listings/data/media_uploader.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _tenantId = '5f6563bf-1b9f-45bf-94a4-a19161d3810a';
const _ownerId = '7f6563bf-1b9f-45bf-94a4-a19161d3810a';
const _listingId = '310ac401-4357-414e-834f-269edb122111';
const _roomId = '410ac401-4357-414e-834f-269edb122111';
const _messageId = '510ac401-4357-414e-834f-269edb122111';
const _attachmentId = '610ac401-4357-414e-834f-269edb122111';
const _attachmentPath = '$_roomId/$_tenantId/$_attachmentId.pdf';
const _accessToken = 'eyJhbGciOiJub25lIn0.eyJleHAiOjQ3MDAwMDAwMDB9.';

http.Response _jsonResponse(
  http.Request request,
  Object body, {
  int status = 200,
}) => http.Response(
  jsonEncode(body),
  status,
  request: request,
  headers: const {'content-type': 'application/json'},
);

SupabaseClient _makeClient(
  Future<http.Response> Function(http.Request request) handler,
) => SupabaseClient(
  'https://test-project.supabase.co',
  'sb_publishable_test',
  authOptions: const AuthClientOptions(authFlowType: AuthFlowType.implicit),
  httpClient: MockClient(handler),
);

Future<void> _signIn(SupabaseClient client) async {
  await client.auth.signInWithPassword(
    email: 'tenant@example.test',
    password: 'valid-test-password',
  );
}

void main() {
  test('opens rooms through the trusted RPC and rejects self-chat', () async {
    final requests = <http.Request>[];
    final client = _makeClient((request) async {
      requests.add(request);
      if (request.url.path.endsWith('/auth/v1/token')) {
        return _jsonResponse(request, _authResponse());
      }
      if (request.url.path.endsWith('/rpc/open_chat_room')) {
        return _jsonResponse(request, _roomId);
      }
      return _jsonResponse(request, {
        'message': 'Unexpected request',
      }, status: 404);
    });
    addTearDown(client.dispose);
    await _signIn(client);
    final repository = ChatRepository(client: client);

    final roomId = await repository.openRoom(
      currentUid: _tenantId,
      listing: _listing(),
    );

    expect(roomId, _roomId);
    final request = requests.last;
    expect(jsonDecode(request.body), {'p_listing_id': _listingId});
    await expectLater(
      repository.openRoom(
        currentUid: _tenantId,
        listing: _listing(ownerId: _tenantId),
      ),
      throwsA(isA<AppException>()),
    );
    await expectLater(
      repository.openRoom(currentUid: _ownerId, listing: _listing()),
      throwsA(isA<AppException>()),
    );
  });

  test('loads participant chat room and listing snapshot', () async {
    final client = _makeClient((request) async {
      if (request.url.path.endsWith('/auth/v1/token')) {
        return _jsonResponse(request, _authResponse());
      }
      if (request.url.path.endsWith('/rest/v1/chat_rooms')) {
        return _jsonResponse(request, [_roomRow()]);
      }
      return _jsonResponse(request, {
        'message': 'Unexpected request',
      }, status: 404);
    });
    addTearDown(client.dispose);
    await _signIn(client);

    final room = await ChatRepository(client: client).getRoom(_roomId);

    expect(room.id, _roomId);
    expect(room.participants, [_tenantId, _ownerId]);
    expect(room.listingId, _listingId);
    expect(room.listingTitle, 'Room in Arua');
    expect(room.listingThumb, 'https://images.example.test/room.jpg');
    expect(room.lastMessage, 'Hello');
    expect(room.unreadFor(_tenantId), 0);
    expect(room.unreadFor(_ownerId), 1);
  });

  test(
    'loads the inbox with server-side participant and stable cursor filters',
    () async {
      final requests = <http.Request>[];
      final client = _makeClient((request) async {
        requests.add(request);
        if (request.url.path.endsWith('/auth/v1/token')) {
          return _jsonResponse(request, _authResponse());
        }
        if (request.url.path.endsWith('/rest/v1/chat_rooms')) {
          if (request.url.queryParameters['or']!.contains('last_message_at')) {
            return _jsonResponse(request, [
              {
                ..._roomRow(),
                'id': '610ac401-4357-414e-834f-269edb122111',
                'last_message_at': '2026-01-01T03:04:05.000Z',
              },
            ]);
          }
          return _jsonResponse(request, [
            _roomRow(),
            {
              ..._roomRow(),
              'id': '610ac401-4357-414e-834f-269edb122111',
              'last_message_at': '2026-01-01T03:04:05.000Z',
            },
          ]);
        }
        return _jsonResponse(request, {
          'message': 'Unexpected request',
        }, status: 404);
      });
      addTearDown(client.dispose);
      await _signIn(client);
      final repository = ChatRepository(client: client);

      final firstPage = await repository.getRoomsPage(_tenantId, limit: 1);
      expect(firstPage.items.single.id, _roomId);
      expect(firstPage.nextCursor, isNotNull);
      expect(requests.last.url.queryParameters['or'], contains(_tenantId));
      expect(
        requests.last.url.queryParameters['or'],
        contains('participant_one'),
      );
      expect(
        requests.last.url.queryParameters['or'],
        contains('participant_two'),
      );
      expect(
        requests.last.url.queryParameters['order'],
        contains('last_message_at.desc.nullslast,id.desc.nullslast'),
      );
      expect(requests.last.url.queryParameters['limit'], '2');

      final secondPage = await repository.getRoomsPage(
        _tenantId,
        startAfter: firstPage.nextCursor!,
        limit: 1,
      );
      expect(
        secondPage.items.single.id,
        '610ac401-4357-414e-834f-269edb122111',
      );
      expect(secondPage.nextCursor, isNull);
      final cursorFilter = requests.last.url.queryParameters['or']!;
      expect(cursorFilter, contains('participant_one.eq.$_tenantId'));
      expect(cursorFilter, contains('participant_two.eq.$_tenantId'));
      expect(cursorFilter, contains('last_message_at.lt.'));
      expect(cursorFilter, contains('id.lt.$_roomId'));
    },
  );

  test(
    'paginates active rooms before empty rooms without losing null cursors',
    () async {
      final requests = <http.Request>[];
      final activeRoomIds = [
        '710ac401-4357-414e-834f-269edb122111',
        '710ac401-4357-414e-834f-269edb122110',
      ];
      final emptyRoomIds = [
        '810ac401-4357-414e-834f-269edb122111',
        '810ac401-4357-414e-834f-269edb122110',
      ];
      final client = _makeClient((request) async {
        requests.add(request);
        if (request.url.path.endsWith('/auth/v1/token')) {
          return _jsonResponse(request, _authResponse());
        }
        if (request.url.path.endsWith('/rest/v1/chat_rooms')) {
          final filter = request.url.queryParameters['or'] ?? '';
          if (filter.contains('last_message_at.lt.')) {
            return _jsonResponse(request, [
              _roomRow(
                id: emptyRoomIds.first,
                lastMessageAt: null,
                lastMessage: '',
              ),
              _roomRow(
                id: emptyRoomIds.last,
                lastMessageAt: null,
                lastMessage: '',
              ),
            ]);
          }
          if (filter.contains('last_message_at.is.null') &&
              filter.contains('id.lt.')) {
            return _jsonResponse(request, [
              _roomRow(
                id: emptyRoomIds.last,
                lastMessageAt: null,
                lastMessage: '',
              ),
            ]);
          }
          if (filter.contains('last_message_at.is.null')) {
            return _jsonResponse(request, [
              _roomRow(
                id: emptyRoomIds.first,
                lastMessageAt: null,
                lastMessage: '',
              ),
              _roomRow(
                id: emptyRoomIds.last,
                lastMessageAt: null,
                lastMessage: '',
              ),
            ]);
          }
          return _jsonResponse(request, [
            _roomRow(
              id: activeRoomIds.first,
              lastMessageAt: '2026-01-03T03:04:05.000Z',
            ),
            _roomRow(
              id: activeRoomIds.last,
              lastMessageAt: '2026-01-02T03:04:05.000Z',
            ),
          ]);
        }
        return _jsonResponse(request, {
          'message': 'Unexpected request',
        }, status: 404);
      });
      addTearDown(client.dispose);
      await _signIn(client);
      final repository = ChatRepository(client: client);

      final activePage = await repository.getRoomsPage(_tenantId, limit: 1);
      expect(activePage.items.single.id, activeRoomIds.first);
      final emptyPage = await repository.getRoomsPage(
        _tenantId,
        startAfter: activePage.nextCursor!,
        limit: 1,
      );
      expect(emptyPage.items.single.id, emptyRoomIds.first);
      expect(emptyPage.items.single.lastMessageAt, isNull);
      expect(emptyPage.nextCursor?.lastMessageAt, isNull);

      final finalPage = await repository.getRoomsPage(
        _tenantId,
        startAfter: emptyPage.nextCursor!,
        limit: 1,
      );
      expect(finalPage.items.single.id, emptyRoomIds.last);
      expect(finalPage.nextCursor, isNull);
      expect(
        requests.last.url.queryParameters['or'],
        contains('last_message_at.is.null'),
      );
      expect(
        requests.last.url.queryParameters['or'],
        contains('id.lt.${emptyRoomIds.first}'),
      );
    },
  );

  test('sends and marks messages only through authenticated RPCs', () async {
    final requests = <http.Request>[];
    final client = _makeClient((request) async {
      requests.add(request);
      if (request.url.path.endsWith('/auth/v1/token')) {
        return _jsonResponse(request, _authResponse());
      }
      if (request.url.path.endsWith('/rpc/send_chat_message')) {
        return _jsonResponse(request, _messageId);
      }
      if (request.url.path.endsWith('/rpc/mark_chat_read')) {
        return http.Response('', 204, request: request);
      }
      return _jsonResponse(request, {
        'message': 'Unexpected request',
      }, status: 404);
    });
    addTearDown(client.dispose);
    await _signIn(client);
    final repository = ChatRepository(client: client);

    await repository.sendMessage(
      roomId: _roomId,
      senderId: _tenantId,
      text: '  Hello  ',
    );
    await repository.markRead(_roomId, _tenantId);

    expect(requests[1].url.path, endsWith('/rpc/send_chat_message'));
    expect(jsonDecode(requests[1].body), {
      'p_room_id': _roomId,
      'p_message': 'Hello',
    });
    expect(requests[2].url.path, endsWith('/rpc/mark_chat_read'));
    expect(jsonDecode(requests[2].body), {'p_room_id': _roomId});
    await expectLater(
      repository.sendMessage(
        roomId: _roomId,
        senderId: _ownerId,
        text: 'Not this account',
      ),
      throwsA(isA<AppException>()),
    );
  });

  test(
    'sends file attachments through the authenticated attachment RPC',
    () async {
      final requests = <http.Request>[];
      final client = _makeClient((request) async {
        requests.add(request);
        if (request.url.path.endsWith('/auth/v1/token')) {
          return _jsonResponse(request, _authResponse());
        }
        if (request.url.path.endsWith('/rpc/send_chat_attachment_message')) {
          return _jsonResponse(request, _messageId);
        }
        return _jsonResponse(request, {
          'message': 'Unexpected request',
        }, status: 404);
      });
      addTearDown(client.dispose);
      await _signIn(client);
      final uploader = _FakeMediaUploader(client);
      final repository = ChatRepository(
        client: client,
        mediaUploader: uploader,
      );

      final upload = await repository.sendAttachmentMessage(
        roomId: _roomId,
        senderId: _tenantId,
        file: PickedMediaFile(
          name: 'lease.pdf',
          bytes: Uint8List.fromList('%PDF-1.7'.codeUnits),
        ),
        text: '  Please review  ',
        cancelToken: CancelToken(),
      );

      expect(upload.storagePath, _attachmentPath);
      expect(
        requests.last.url.path,
        endsWith('/rpc/send_chat_attachment_message'),
      );
      expect(jsonDecode(requests.last.body), {
        'p_room_id': _roomId,
        'p_message': 'Please review',
        'p_storage_path': _attachmentPath,
        'p_attachment_name': 'lease.pdf',
        'p_content_type': 'application/pdf',
        'p_size_bytes': 8,
      });
    },
  );

  test(
    'retains uploaded file for retry after RPC failure without deleting it',
    () async {
      final requests = <http.Request>[];
      final client = _makeClient((request) async {
        requests.add(request);
        if (request.url.path.endsWith('/auth/v1/token')) {
          return _jsonResponse(request, _authResponse());
        }
        if (request.url.path.endsWith('/rpc/send_chat_attachment_message')) {
          return _jsonResponse(request, {
            'code': 'P0001',
            'message': 'The attachment is not available',
            'details': null,
            'hint': null,
          }, status: 400);
        }
        if (request.url.path.endsWith('/rest/v1/chat_messages')) {
          return _jsonResponse(request, const <Object>[]);
        }
        return _jsonResponse(request, {
          'message': 'Unexpected request',
        }, status: 404);
      });
      addTearDown(client.dispose);
      await _signIn(client);
      final repository = ChatRepository(
        client: client,
        mediaUploader: _FakeMediaUploader(client),
      );

      await expectLater(
        repository.sendAttachmentMessage(
          roomId: _roomId,
          senderId: _tenantId,
          file: PickedMediaFile(
            name: 'lease.pdf',
            bytes: Uint8List.fromList('%PDF-1.7'.codeUnits),
          ),
          text: '',
          cancelToken: CancelToken(),
        ),
        throwsA(
          isA<ChatAttachmentSendException>().having(
            (error) => error.upload.storagePath,
            'retained upload path',
            _attachmentPath,
          ),
        ),
      );

      expect(requests.any((request) => request.method == 'DELETE'), isFalse);
    },
  );

  test(
    'loads attachment metadata with server time and signs private paths',
    () async {
      final requests = <http.Request>[];
      final client = _makeClient((request) async {
        requests.add(request);
        if (request.url.path.endsWith('/auth/v1/token')) {
          return _jsonResponse(request, _authResponse());
        }
        if (request.url.path.endsWith('/rest/v1/chat_messages')) {
          return _jsonResponse(request, [
            {
              'id': _messageId,
              'sender_id': _ownerId,
              'message': '',
              'message_type': 'file',
              'created_at': '2026-01-01T03:04:05.000Z',
              'attachment_path': _attachmentPath,
              'attachment_name': 'lease.pdf',
              'attachment_content_type': 'application/pdf',
              'attachment_size_bytes': 8,
            },
          ]);
        }
        if (request.url.path.contains('/storage/v1/object/sign/')) {
          return _jsonResponse(request, [
            {
              'path': _attachmentPath,
              'signedURL': '/object/sign/chat-attachments/private-token',
            },
          ]);
        }
        return _jsonResponse(request, {
          'message': 'Unexpected request',
        }, status: 404);
      });
      addTearDown(client.dispose);
      await _signIn(client);

      final page =
          await ChatRepository(
            client: client,
            mediaUploader: _FakeMediaUploader(client),
          ).getOlderMessages(
            _roomId,
            startAfter: ChatCursor(
              createdAt: DateTime.parse('2026-01-02T03:04:05.000Z'),
              id: _messageId,
            ),
          );

      final message = page.items.single;
      expect(message.text, isEmpty);
      expect(message.createdAt.toUtc(), DateTime.utc(2026, 1, 1, 3, 4, 5));
      expect(message.attachment?.name, 'lease.pdf');
      expect(message.attachment?.signedUrl, contains('private-token'));
      expect(
        requests.any(
          (request) => request.url.path.contains('/storage/v1/object/sign/'),
        ),
        isTrue,
      );
    },
  );

  test('validates message size and maps participant denial', () async {
    final requests = <http.Request>[];
    final client = _makeClient((request) async {
      requests.add(request);
      if (request.url.path.endsWith('/auth/v1/token')) {
        return _jsonResponse(request, _authResponse());
      }
      return _jsonResponse(request, {
        'code': 'P0001',
        'message': 'You cannot access this chat',
        'details': null,
        'hint': null,
      }, status: 400);
    });
    addTearDown(client.dispose);
    await _signIn(client);
    final repository = ChatRepository(client: client);

    await expectLater(
      repository.sendMessage(roomId: _roomId, senderId: _tenantId, text: '  '),
      throwsA(isA<AppException>()),
    );
    await expectLater(
      repository.sendMessage(
        roomId: _roomId,
        senderId: _tenantId,
        text: List.filled(1001, 'x').join(),
      ),
      throwsA(isA<AppException>()),
    );
    expect(requests, hasLength(1));
    await expectLater(
      repository.sendMessage(
        roomId: _roomId,
        senderId: _tenantId,
        text: 'Hello',
      ),
      throwsA(
        isA<AppException>().having(
          (error) => error.message,
          'message',
          'You cannot access this chat',
        ),
      ),
    );
  });

  test('loads older messages with a stable timestamp and id cursor', () async {
    final requests = <http.Request>[];
    final client = _makeClient((request) async {
      requests.add(request);
      if (request.url.path.endsWith('/auth/v1/token')) {
        return _jsonResponse(request, _authResponse());
      }
      if (request.url.path.endsWith('/rest/v1/chat_messages')) {
        return _jsonResponse(request, [_messageRow()]);
      }
      return _jsonResponse(request, {
        'message': 'Unexpected request',
      }, status: 404);
    });
    addTearDown(client.dispose);
    await _signIn(client);

    final page = await ChatRepository(client: client).getOlderMessages(
      _roomId,
      startAfter: ChatCursor(
        createdAt: DateTime.parse('2026-01-02T03:04:05.000Z'),
        id: _messageId,
      ),
      limit: 1,
    );

    expect(page.items.single.text, 'Earlier');
    expect(page.nextCursor, isNotNull);
    expect(requests.last.url.queryParameters['room_id'], 'eq.$_roomId');
    expect(requests.last.url.queryParameters['or'], contains(_messageId));
  });
}

Map<String, dynamic> _authResponse() => {
  'access_token': _accessToken,
  'refresh_token': 'test-refresh-token',
  'expires_in': 3600,
  'token_type': 'bearer',
  'user': {
    'id': _tenantId,
    'aud': 'authenticated',
    'role': 'authenticated',
    'email': 'tenant@example.test',
    'app_metadata': <String, dynamic>{},
    'user_metadata': <String, dynamic>{},
    'created_at': '2026-01-01T00:00:00.000Z',
  },
};

Map<String, dynamic> _roomRow({
  String id = _roomId,
  Object? lastMessageAt = '2026-01-02T03:04:05.000Z',
  String lastMessage = 'Hello',
}) => {
  'id': id,
  'listing_id': _listingId,
  'participant_one': _tenantId,
  'participant_two': _ownerId,
  'last_message': lastMessage,
  'last_message_at': lastMessageAt,
  'unread_count': {_tenantId: 0, _ownerId: 1},
  'created_at': '2026-01-01T00:00:00.000Z',
  'listings': {
    'title': 'Room in Arua',
    'thumbnail_url': 'https://images.example.test/room.jpg',
  },
};

Map<String, dynamic> _messageRow() => {
  'id': _messageId,
  'sender_id': _ownerId,
  'message': 'Earlier',
  'message_type': 'text',
  'created_at': '2026-01-01T03:04:05.000Z',
};

Listing _listing({String ownerId = _ownerId}) => Listing(
  id: _listingId,
  ownerId: ownerId,
  ownerName: 'Arua Owner',
  ownerPhone: '+256700111222',
  type: ListingType.property,
  category: 'Rentals',
  title: 'Room in Arua',
  description: 'A test listing.',
  priceUgx: 350000,
  priceUnit: ListingPriceUnit.month,
  area: 'Oli',
  amenities: const [],
  imageUrls: const [],
  thumbnailUrl: 'https://images.example.test/room.jpg',
  searchKeywords: const [],
  status: ListingStatus.approved,
  ratingAvg: 0,
  ratingCount: 0,
  isFeatured: false,
);

class _FakeMediaUploader extends SupabaseMediaUploader {
  _FakeMediaUploader(SupabaseClient client) : super(client: client);

  @override
  Future<UploadedChatAttachment> uploadChatAttachment(
    PickedMediaFile attachment, {
    required String roomId,
    required CancelToken cancelToken,
    void Function(double progress)? onProgress,
  }) async => const UploadedChatAttachment(
    storagePath: _attachmentPath,
    name: 'lease.pdf',
    contentType: 'application/pdf',
    sizeInBytes: 8,
  );
}
