begin;
-- The SQL suite does not fabricate storage.objects rows. See
-- chat_attachment_storage_api_test.md for a local Storage API test covering
-- successful upload/send, metadata persistence, participant reads, and denied
-- client deletes. Policy catalog checks below are not Storage API tests.
select plan(26);

insert into auth.users (id, email)
values
  ('a0000000-0000-4000-8000-000000000001', 'activity-tenant@example.test'),
  ('a0000000-0000-4000-8000-000000000002', 'activity-owner@example.test'),
  ('a0000000-0000-4000-8000-000000000003', 'activity-outsider@example.test');

insert into public.categories (id, name, slug)
values (
  'b0000000-0000-4000-8000-000000000001',
  'Activity test',
  'activity-test'
);

insert into public.areas (id, name, slug)
values (
  'b0000000-0000-4000-8000-000000000002',
  'Activity test area',
  'activity-test-area'
);

insert into public.listings (
  id,
  owner_id,
  type,
  category_id,
  area_id,
  title,
  title_lower,
  description,
  price_ugx,
  price_unit,
  status
)
values (
  'c0000000-0000-4000-8000-000000000001',
  'a0000000-0000-4000-8000-000000000002',
  'property',
  'b0000000-0000-4000-8000-000000000001',
  'b0000000-0000-4000-8000-000000000002',
  'Activity test listing',
  'activity test listing',
  'Approved listing for chat attachment tests',
  100000,
  'month',
  'approved'
);

insert into public.chat_rooms (
  id,
  listing_id,
  participant_one,
  participant_two,
  unread_count
)
values (
  'c0000000-0000-4000-8000-000000000002',
  'c0000000-0000-4000-8000-000000000001',
  'a0000000-0000-4000-8000-000000000001',
  'a0000000-0000-4000-8000-000000000002',
  jsonb_build_object(
    'a0000000-0000-4000-8000-000000000001', 0,
    'a0000000-0000-4000-8000-000000000002', 0
  )
);

select ok(
  has_function_privilege(
    'authenticated',
    'public.send_chat_attachment_message(uuid,text,text,text,text,bigint)',
    'EXECUTE'
  ),
  'authenticated users can execute the attachment RPC'
);
select ok(
  not has_function_privilege(
    'anon',
    'public.send_chat_attachment_message(uuid,text,text,text,text,bigint)',
    'EXECUTE'
  ),
  'anonymous users cannot execute the attachment RPC'
);
select ok(
  not has_function_privilege(
    'anon',
    'private.send_chat_attachment_message(uuid,text,text,text,text,bigint)',
    'EXECUTE'
  )
  and not has_function_privilege(
    'authenticated',
    'private.send_chat_attachment_message(uuid,text,text,text,text,bigint)',
    'EXECUTE'
  )
  and not has_function_privilege(
    'service_role',
    'private.send_chat_attachment_message(uuid,text,text,text,text,bigint)',
    'EXECUTE'
  ),
  'API roles cannot execute the private attachment implementation directly'
);
select ok(
  (
    select prosecdef
    from pg_proc
    where oid =
      'public.send_chat_attachment_message(uuid,text,text,text,text,bigint)'::regprocedure
  ),
  'the public attachment wrapper runs with its owner privileges'
);
select ok(
  coalesce(
    (
      select proconfig @> array['search_path=""']
      from pg_proc
      where oid =
        'public.send_chat_attachment_message(uuid,text,text,text,text,bigint)'::regprocedure
    ),
    false
  ),
  'the public attachment wrapper keeps an empty search path'
);
select ok(
  exists (
    select 1
    from storage.buckets
    where id = 'chat-attachments'
      and public is false
      and file_size_limit = 20971520
      and cardinality(allowed_mime_types) = 10
      and allowed_mime_types @> array[
        'application/pdf',
        'application/msword',
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        'application/vnd.ms-excel',
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        'text/plain',
        'text/csv',
        'image/jpeg',
        'image/png',
        'image/webp'
      ]::text[]
      and 'application/vnd.android.package-archive' <> all(allowed_mime_types)
  ),
  'the attachment bucket is private, capped, and limited to supported MIME types'
);
select ok(
  exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'chat_rooms'
  ),
  'chat rooms remain in the Realtime publication'
);
select ok(
  exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'chat_messages'
  ),
  'chat messages remain in the Realtime publication'
);
select throws_ok(
  $$
    insert into public.chat_messages (
      room_id,
      sender_id,
      message,
      message_type,
      attachment_path,
      attachment_name,
      attachment_content_type,
      attachment_size_bytes
    )
    values (
      'c0000000-0000-4000-8000-000000000002',
      'a0000000-0000-4000-8000-000000000001',
      '',
      'file',
      'c0000000-0000-4000-8000-000000000002/a0000000-0000-4000-8000-000000000001/61000000-0000-4000-8000-000000000001.pdf',
      'lease.pdf',
      'application/pdf',
      null
    )
  $$,
  '23514',
  'new row for relation "chat_messages" violates check constraint "chat_messages_attachment_metadata_check"',
  'attachment metadata cannot omit its file size'
);

set local role authenticated;
set local request.jwt.claim.sub = 'a0000000-0000-4000-8000-000000000001';

select public.open_chat_room('c0000000-0000-4000-8000-000000000001');
select is(
  (
    select last_message_at
    from public.chat_rooms
    where id = 'c0000000-0000-4000-8000-000000000002'
  ),
  null::timestamptz,
  'an empty room has no message activity timestamp'
);

select ok(
  public.send_chat_message(
    'c0000000-0000-4000-8000-000000000002',
    'Text timestamp test'
  ) is not null,
  'authenticated participants can send a text message'
);
select ok(
  exists (
    select 1
    from public.chat_messages as message
    join public.chat_rooms as room on room.id = message.room_id
    where message.room_id = 'c0000000-0000-4000-8000-000000000002'
      and message.sender_id = 'a0000000-0000-4000-8000-000000000001'
      and message.message = 'Text timestamp test'
      and message.created_at = room.last_message_at
  ),
  'text message time and room activity use the same server timestamp'
);
select ok(
  exists (
    select 1
    from public.chat_messages
    where room_id = 'c0000000-0000-4000-8000-000000000002'
      and message = 'Text timestamp test'
      and message_type = 'text'
      and attachment_path is null
      and attachment_name is null
      and attachment_content_type is null
      and attachment_size_bytes is null
  ),
  'text messages retain the existing text-only shape'
);

select throws_ok(
  $$
    select public.send_chat_attachment_message(
      'c0000000-0000-4000-8000-000000000002',
      'Please review',
      'c0000000-0000-4000-8000-000000000002/a0000000-0000-4000-8000-000000000001/61000000-0000-4000-8000-000000000001.pdf',
      'lease.pdf',
      'application/pdf',
      8
    )
  $$,
  'P0001',
  'The attachment is not available',
  'the attachment RPC rejects paths without a matching Storage object'
);

set local request.jwt.claim.sub = 'a0000000-0000-4000-8000-000000000003';
select throws_ok(
  $$
    select public.send_chat_attachment_message(
      'c0000000-0000-4000-8000-000000000002',
      '',
      'c0000000-0000-4000-8000-000000000002/a0000000-0000-4000-8000-000000000003/61000000-0000-4000-8000-000000000002.pdf',
      'lease.pdf',
      'application/pdf',
      8
    )
  $$,
  'P0001',
  'You cannot access this chat',
  'a nonparticipant cannot send an attachment to another conversation'
);
select throws_ok(
  $$select public.mark_chat_read('c0000000-0000-4000-8000-000000000002')$$,
  'P0001',
  'You cannot access this chat',
  'a nonparticipant cannot mark another conversation as read'
);

set local request.jwt.claim.sub = 'a0000000-0000-4000-8000-000000000001';
select throws_ok(
  $$
    select public.send_chat_attachment_message(
      'c0000000-0000-4000-8000-000000000002',
      '',
      'c0000000-0000-4000-8000-000000000002/a0000000-0000-4000-8000-000000000001/61000000-0000-4000-8000-000000000001.pdf',
      'lease.pdf',
      'text/plain',
      8
    )
  $$,
  'P0001',
  'The attachment type is not supported',
  'the RPC rejects extension and content-type mismatches'
);
select throws_ok(
  $$
    select public.send_chat_attachment_message(
      'c0000000-0000-4000-8000-000000000002',
      '',
      'c0000000-0000-4000-8000-000000000002/a0000000-0000-4000-8000-000000000001/61000000-0000-4000-8000-000000000003.pdf',
      'lease.txt',
      'text/plain',
      8
    )
  $$,
  'P0001',
  'The attachment path is invalid',
  'the RPC rejects a Storage path extension that disagrees with the filename'
);
select throws_ok(
  $$
    select public.send_chat_attachment_message(
      'c0000000-0000-4000-8000-000000000002',
      '',
      'c0000000-0000-4000-8000-000000000002/a0000000-0000-4000-8000-000000000001/61000000-0000-4000-8000-000000000004.pdf',
      'lease.pdf',
      'application/pdf',
      20971521
    )
  $$,
  'P0001',
  'The attachment is invalid',
  'the RPC rejects attachment metadata larger than 20 MiB'
);
select ok(
  exists (
    select 1
    from pg_policies
    where schemaname = 'storage'
      and tablename = 'objects'
      and policyname = 'chat_attachments_participant_select'
      and cmd = 'SELECT'
      and upper(permissive) = 'PERMISSIVE'
      and qual ilike '%attachment_path%'
      and qual ilike '%message_type%'
      and qual ilike '%room_id%'
      and qual ilike '%participant_one%'
      and qual ilike '%participant_two%'
      and qual ilike '%auth.uid%'
  ),
  'participant reads require a linked file message in the same participant room'
);
select ok(
  exists (
    select 1
    from pg_policies
    where schemaname = 'storage'
      and tablename = 'objects'
      and policyname = 'chat_attachments_linked_select_guard'
      and cmd = 'SELECT'
      and upper(permissive) = 'RESTRICTIVE'
      and roles::text ilike '%public%'
      and qual ilike '%attachment_path%'
      and qual ilike '%participant_one%'
      and qual ilike '%participant_two%'
      and qual ilike '%auth.uid%'
  ),
  'linked-message read guard also constrains any broader permissive policy'
);
select ok(
  exists (
    select 1
    from pg_policies
    where schemaname = 'storage'
      and tablename = 'objects'
      and policyname = 'chat_attachments_participant_insert'
      and with_check ilike '%participant_one%'
      and with_check ilike '%participant_two%'
      and with_check ilike '%auth.uid%'
  ),
  'attachment uploads retain authenticated uploader and room checks'
);
select ok(
  exists (
    select 1
    from pg_policies
    where schemaname = 'storage'
      and tablename = 'objects'
      and policyname = 'chat_attachments_upload_guard'
      and cmd = 'INSERT'
      and upper(permissive) = 'RESTRICTIVE'
      and roles::text ilike '%public%'
      and with_check ilike '%mimetype%'
      and with_check ilike '%20971520%'
      and with_check ilike '%participant_one%'
      and with_check ilike '%participant_two%'
  ),
  'restrictive upload guard preserves file and participant restrictions'
);
select ok(
  exists (
    select 1
    from pg_policies
    where schemaname = 'storage'
      and tablename = 'objects'
      and policyname = 'chat_attachments_no_update_guard'
      and cmd = 'UPDATE'
      and upper(permissive) = 'RESTRICTIVE'
      and qual ilike '%chat-attachments%'
      and with_check ilike '%chat-attachments%'
  )
  and exists (
    select 1
    from pg_policies
    where schemaname = 'storage'
      and tablename = 'objects'
      and policyname = 'chat_attachments_no_delete_guard'
      and cmd = 'DELETE'
      and upper(permissive) = 'RESTRICTIVE'
      and roles::text ilike '%public%'
      and qual ilike '%chat-attachments%'
  )
  and not exists (
    select 1
    from pg_policies
    where schemaname = 'storage'
      and tablename = 'objects'
      and policyname = 'chat_attachments_uploader_delete'
  ),
  'restrictive guards prevent API updates and deletes despite broader policies'
);
select ok(
  not has_table_privilege('authenticated', 'public.chat_rooms', 'INSERT')
  and not has_table_privilege('authenticated', 'public.chat_rooms', 'UPDATE')
  and not has_table_privilege('authenticated', 'public.chat_rooms', 'DELETE')
  and not has_table_privilege('authenticated', 'public.chat_messages', 'INSERT')
  and not has_table_privilege('authenticated', 'public.chat_messages', 'UPDATE')
  and not has_table_privilege('authenticated', 'public.chat_messages', 'DELETE'),
  'authenticated clients retain no direct chat-room or message write grants'
);
select ok(
  exists (
    select 1
    from pg_policies
    where schemaname = 'public'
      and tablename = 'chat_message_reads'
      and policyname = 'chat_reads_participant_manage'
  ),
  'the existing participant-only read-receipt policy remains in place'
);

select * from finish();
rollback;
