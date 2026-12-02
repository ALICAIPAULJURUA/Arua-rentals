begin;
-- The test environment must mirror the intended deployment grants:
-- authenticated has private-schema USAGE and private.is_app_admin() EXECUTE;
-- anon and service_role have neither. The original schema migration is not
-- rewritten here to encode environment-specific grants.
select plan(36);

insert into auth.users (id, email)
values
  ('a0000000-0000-4000-8000-000000000001', 'chat-tenant@example.test'),
  ('a0000000-0000-4000-8000-000000000002', 'chat-owner@example.test'),
  ('a0000000-0000-4000-8000-000000000003', 'chat-outsider@example.test');

insert into public.categories (id, name, slug)
values ('b0000000-0000-4000-8000-000000000001', 'Chat test', 'chat-test');

insert into public.areas (id, name, slug)
values ('b0000000-0000-4000-8000-000000000002', 'Chat test area', 'chat-test-area');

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
  'Chat test listing',
  'chat test listing',
  'Test listing for chat RPC permissions',
  100000,
  'month',
  'approved'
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
  'c0000000-0000-4000-8000-000000000003',
  'a0000000-0000-4000-8000-000000000002',
  'property',
  'b0000000-0000-4000-8000-000000000001',
  'b0000000-0000-4000-8000-000000000002',
  'Pending chat test listing',
  'pending chat test listing',
  'Test listing that is not available for chat',
  100000,
  'month',
  'pending'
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
  'c0000000-0000-4000-8000-000000000004',
  'a0000000-0000-4000-8000-000000000002',
  'property',
  'b0000000-0000-4000-8000-000000000001',
  'b0000000-0000-4000-8000-000000000002',
  'Concurrent chat test listing',
  'concurrent chat test listing',
  'Approved listing for repeated room creation',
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
    'a0000000-0000-4000-8000-000000000001', 1,
    'a0000000-0000-4000-8000-000000000002', 0
  )
);

select ok(
  has_function_privilege('authenticated', 'public.open_chat_room(uuid)', 'EXECUTE'),
  'authenticated can execute the open-room RPC'
);
select ok(
  has_function_privilege('authenticated', 'public.send_chat_message(uuid,text)', 'EXECUTE'),
  'authenticated can execute the send-message RPC'
);
select ok(
  has_function_privilege('authenticated', 'public.mark_chat_read(uuid)', 'EXECUTE'),
  'authenticated can execute the mark-read RPC'
);
select ok(
  not has_function_privilege('anon', 'public.open_chat_room(uuid)', 'EXECUTE'),
  'anon cannot execute the open-room RPC'
);
select ok(
  not has_function_privilege('anon', 'public.send_chat_message(uuid,text)', 'EXECUTE'),
  'anon cannot execute the send-message RPC'
);
select ok(
  not has_function_privilege('anon', 'public.mark_chat_read(uuid)', 'EXECUTE'),
  'anon cannot execute the mark-read RPC'
);
select ok(
  (select prosecdef from pg_proc where oid = 'public.open_chat_room(uuid)'::regprocedure),
  'open-room wrapper invokes its private implementation as its owner'
);
select ok(
  (select prosecdef from pg_proc where oid = 'public.send_chat_message(uuid,text)'::regprocedure),
  'send-message wrapper invokes its private implementation as its owner'
);
select ok(
  (select prosecdef from pg_proc where oid = 'public.mark_chat_read(uuid)'::regprocedure),
  'mark-read wrapper invokes its private implementation as its owner'
);
select ok(
  coalesce(
    (
      select proconfig @> array['search_path=""']
      from pg_proc
      where oid = 'public.open_chat_room(uuid)'::regprocedure
    ),
    false
  ),
  'open-room wrapper keeps an empty search path'
);
select ok(
  coalesce(
    (
      select proconfig @> array['search_path=""']
      from pg_proc
      where oid = 'public.send_chat_message(uuid,text)'::regprocedure
    ),
    false
  ),
  'send-message wrapper keeps an empty search path'
);
select ok(
  coalesce(
    (
      select proconfig @> array['search_path=""']
      from pg_proc
      where oid = 'public.mark_chat_read(uuid)'::regprocedure
    ),
    false
  ),
  'mark-read wrapper keeps an empty search path'
);
select ok(
  has_schema_privilege('authenticated', 'private', 'USAGE'),
  'authenticated can resolve private functions used by application RLS policies'
);
select ok(
  not has_schema_privilege('anon', 'private', 'USAGE')
  and not has_schema_privilege('service_role', 'private', 'USAGE'),
  'anon and service_role cannot access the private schema'
);
select ok(
  not has_function_privilege('anon', 'private.open_chat_room(uuid)', 'EXECUTE')
  and not has_function_privilege('authenticated', 'private.open_chat_room(uuid)', 'EXECUTE')
  and not has_function_privilege('service_role', 'private.open_chat_room(uuid)', 'EXECUTE'),
  'API roles cannot execute the private open-room implementation directly'
);
select ok(
  not has_function_privilege('anon', 'private.send_chat_message(uuid,text)', 'EXECUTE')
  and not has_function_privilege('authenticated', 'private.send_chat_message(uuid,text)', 'EXECUTE')
  and not has_function_privilege('service_role', 'private.send_chat_message(uuid,text)', 'EXECUTE'),
  'API roles cannot execute the private send-message implementation directly'
);
select ok(
  not has_function_privilege('anon', 'private.mark_chat_read(uuid)', 'EXECUTE')
  and not has_function_privilege('authenticated', 'private.mark_chat_read(uuid)', 'EXECUTE')
  and not has_function_privilege('service_role', 'private.mark_chat_read(uuid)', 'EXECUTE'),
  'API roles cannot execute the private mark-read implementation directly'
);
select ok(
  not has_table_privilege('anon', 'public.chat_rooms', 'INSERT')
  and not has_table_privilege('anon', 'public.chat_rooms', 'UPDATE')
  and not has_table_privilege('anon', 'public.chat_rooms', 'DELETE')
  and not has_table_privilege('anon', 'public.chat_messages', 'INSERT')
  and not has_table_privilege('anon', 'public.chat_messages', 'UPDATE')
  and not has_table_privilege('anon', 'public.chat_messages', 'DELETE'),
  'anon has no direct chat-room or chat-message write grants'
);
select ok(
  not has_table_privilege('authenticated', 'public.chat_rooms', 'INSERT')
  and not has_table_privilege('authenticated', 'public.chat_rooms', 'UPDATE')
  and not has_table_privilege('authenticated', 'public.chat_rooms', 'DELETE')
  and not has_table_privilege('authenticated', 'public.chat_messages', 'INSERT')
  and not has_table_privilege('authenticated', 'public.chat_messages', 'UPDATE')
  and not has_table_privilege('authenticated', 'public.chat_messages', 'DELETE'),
  'authenticated has no direct chat-room or chat-message write grants'
);
select ok(
  has_table_privilege('authenticated', 'public.chat_rooms', 'SELECT')
  and has_table_privilege('authenticated', 'public.chat_messages', 'SELECT'),
  'authenticated retains chat-room and chat-message SELECT access'
);
select ok(
  exists (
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
  'chat attachments have a restrictive API delete guard and no uploader delete policy'
);

set local role authenticated;
set local request.jwt.claim.sub = 'a0000000-0000-4000-8000-000000000001';

select ok(
  private.is_app_admin() is false,
  'authenticated can call the RLS helper private.is_app_admin()'
);
select ok(
  not has_function_privilege('anon', 'private.is_app_admin()', 'EXECUTE')
  and not has_function_privilege('service_role', 'private.is_app_admin()', 'EXECUTE'),
  'anon and service_role cannot execute private.is_app_admin()'
);
select is(
  public.open_chat_room('c0000000-0000-4000-8000-000000000001'),
  'c0000000-0000-4000-8000-000000000002'::uuid,
  'authenticated can open a room through the public wrapper'
);
select ok(
  public.open_chat_room('c0000000-0000-4000-8000-000000000004')
    = public.open_chat_room('c0000000-0000-4000-8000-000000000004')
  and (
    select count(*) = 1
    from public.chat_rooms
    where listing_id = 'c0000000-0000-4000-8000-000000000004'
      and participant_one = 'a0000000-0000-4000-8000-000000000001'
      and participant_two = 'a0000000-0000-4000-8000-000000000002'
  ),
  'repeated room creation reuses a single conversation'
);
select ok(
  public.send_chat_message(
    'c0000000-0000-4000-8000-000000000002',
    'Permission test message'
  ) is not null,
  'authenticated can send through the public wrapper'
);
select results_eq(
  $$select sender_id::text || ':' || message
    from public.chat_messages
    where room_id = 'c0000000-0000-4000-8000-000000000002'
      and sender_id = 'a0000000-0000-4000-8000-000000000001'$$,
  array['a0000000-0000-4000-8000-000000000001:Permission test message'],
  'the send RPC persists the authenticated user as sender'
);
select throws_ok(
  $$insert into public.chat_messages (room_id, sender_id, message)
    values (
      'c0000000-0000-4000-8000-000000000002',
      'a0000000-0000-4000-8000-000000000002',
      'Impersonation attempt'
    )$$,
  '42501',
  null,
  'a participant cannot insert a message as another sender'
);
select lives_ok(
  $$select public.mark_chat_read('c0000000-0000-4000-8000-000000000002')$$,
  'authenticated can mark a participant room as read'
);
select results_eq(
  $$select unread_count ->> 'a0000000-0000-4000-8000-000000000001'
    from public.chat_rooms
    where id = 'c0000000-0000-4000-8000-000000000002'$$,
  array['0'],
  'mark-read updates only the authenticated participant state'
);

set local request.jwt.claim.sub = 'a0000000-0000-4000-8000-000000000003';
select throws_ok(
  $$select public.open_chat_room('c0000000-0000-4000-8000-000000000003')$$,
  'P0001',
  'This listing is not available for chat',
  'an outsider cannot start a chat from another user''s unapproved listing'
);
select throws_ok(
  $$select public.send_chat_message(
      'c0000000-0000-4000-8000-000000000002',
      'Outsider attempt'
    )$$,
  'P0001',
  'You cannot access this chat',
  'an outsider cannot send a message to another conversation'
);
select is_empty(
  $$select id
    from public.chat_messages
    where room_id = 'c0000000-0000-4000-8000-000000000002'$$,
  'a nonparticipant cannot read another conversation''s messages'
);
select throws_ok(
  $$select public.mark_chat_read('c0000000-0000-4000-8000-000000000002')$$,
  'P0001',
  'You cannot access this chat',
  'a nonparticipant cannot mark another conversation as read'
);

reset role;
select ok(
  exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'chat_rooms'
  ),
  'chat_rooms is included in supabase_realtime'
);
select ok(
  exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'chat_messages'
  ),
  'chat_messages is included in supabase_realtime'
);

select * from finish();
rollback;
