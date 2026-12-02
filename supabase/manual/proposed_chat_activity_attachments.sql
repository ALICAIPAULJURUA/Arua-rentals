-- REVIEW-ONLY PROPOSAL.
-- Do not apply to a hosted database until the migration has been reviewed and
-- explicitly approved.
--
-- Dependency: apply
-- 20261127121431_chat_rpc_permissions_realtime.sql first. This proposal
-- replaces private.send_chat_message while relying on the authenticated-only
-- public wrapper and the existing direct-write revocations from that migration.
-- It does not change chat table RLS policies or Realtime publication membership.
--
-- Rollback is intentionally not an automatic DROP script. Before rollout,
-- back up database metadata and the bucket's object manifest/content. To stop
-- new attachment messages, first disable the client feature and revoke
-- EXECUTE on public.send_chat_attachment_message(uuid,text,text,text,text,bigint)
-- from authenticated. Keep the bucket, policies, columns, and existing
-- messages/files in place while clients or retention processes may reference
-- them. A later schema rollback requires an approved export/retention decision,
-- deleting objects through the Storage API, and acknowledging that dropping
-- attachment columns loses message metadata. Never drop or empty the bucket
-- while it contains user files. The activity backfill also overwrites prior
-- last_message_at values, so exact restoration requires a pre-change backup.

alter table public.chat_rooms
  alter column last_message_at drop default,
  alter column last_message_at drop not null;

update public.chat_rooms as room
set last_message_at = (
  select max(message.created_at)
  from public.chat_messages as message
  where message.room_id = room.id
)
where room.last_message_at is distinct from (
  select max(message.created_at)
  from public.chat_messages as message
  where message.room_id = room.id
);

create index if not exists chat_rooms_participant_one_activity_idx
  on public.chat_rooms (
    participant_one,
    last_message_at desc nulls last,
    id desc
  );
create index if not exists chat_rooms_participant_two_activity_idx
  on public.chat_rooms (
    participant_two,
    last_message_at desc nulls last,
    id desc
  );

alter table public.chat_messages
  add column if not exists attachment_path text,
  add column if not exists attachment_name text,
  add column if not exists attachment_content_type text,
  add column if not exists attachment_size_bytes bigint;

alter table public.chat_messages
  drop constraint if exists chat_messages_message_check,
  drop constraint if exists chat_messages_message_type_check,
  drop constraint if exists chat_messages_attachment_metadata_check;

alter table public.chat_messages
  add constraint chat_messages_message_type_check
    check (message_type in ('text', 'file')),
  add constraint chat_messages_message_check
    check (
      (message_type = 'text' and char_length(trim(message)) between 1 and 1000)
      or (
        message_type = 'file'
        and char_length(trim(message)) between 0 and 1000
      )
    ),
  add constraint chat_messages_attachment_metadata_check
    check (
      (
        message_type = 'text'
        and attachment_path is null
        and attachment_name is null
        and attachment_content_type is null
        and attachment_size_bytes is null
      )
      or (
        message_type = 'file'
        and attachment_path is not null
        and attachment_name is not null
        and char_length(trim(attachment_name)) between 1 and 255
        and attachment_content_type is not null
        and attachment_size_bytes is not null
        and attachment_size_bytes between 1 and 20971520
      )
    );

create unique index if not exists chat_messages_attachment_path_unique_idx
  on public.chat_messages (attachment_path)
  where attachment_path is not null;

do $$
begin
  if exists (
    select 1
    from storage.buckets
    where id = 'chat-attachments'
      and (
        name <> 'chat-attachments'
        or public is distinct from false
        or file_size_limit is distinct from 20971520
        or allowed_mime_types is distinct from array[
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
      )
  ) then
    raise exception
      'Review the existing chat-attachments bucket before applying this proposal';
  end if;
end;
$$;

insert into storage.buckets (
  id,
  name,
  public,
  file_size_limit,
  allowed_mime_types
)
values (
  'chat-attachments',
  'chat-attachments',
  false,
  20971520,
  array[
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
)
on conflict (id) do nothing;

do $$
begin
  if not coalesce(
    (
      select relrowsecurity
      from pg_class
      where oid = 'storage.objects'::regclass
    ),
    false
  ) then
    raise exception 'RLS must be enabled on storage.objects';
  end if;
end;
$$;

-- Storage policies are permissive by default and combine with OR. These
-- restrictive guards constrain every ordinary API role for this bucket,
-- including access granted by any other permissive storage.objects policy.
drop policy if exists chat_attachments_participant_select
  on storage.objects;
create policy chat_attachments_participant_select
  on storage.objects
  for select
  to authenticated
  using (
    bucket_id = 'chat-attachments'
    and array_length(storage.foldername(name), 1) = 2
    and (storage.foldername(name))[2] ~*
      '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$'
    and exists (
      select 1
      from public.chat_messages as message
      join public.chat_rooms as room on room.id = message.room_id
      where message.attachment_path = storage.objects.name
        and message.message_type = 'file'
        and (storage.foldername(name))[1] = room.id::text
        and (storage.foldername(name))[2] = message.sender_id::text
        and (select auth.uid()) in (
          room.participant_one,
          room.participant_two
        )
    )
  );

drop policy if exists chat_attachments_linked_select_guard
  on storage.objects;
create policy chat_attachments_linked_select_guard
  on storage.objects
  as restrictive
  for select
  to public
  using (
    bucket_id <> 'chat-attachments'
    or (
      array_length(storage.foldername(name), 1) = 2
      and (storage.foldername(name))[2] ~*
        '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$'
      and exists (
        select 1
        from public.chat_messages as message
        join public.chat_rooms as room on room.id = message.room_id
        where message.attachment_path = storage.objects.name
          and message.message_type = 'file'
          and (storage.foldername(name))[1] = room.id::text
          and (storage.foldername(name))[2] = message.sender_id::text
          and (select auth.uid()) in (
            room.participant_one,
            room.participant_two
          )
      )
    )
  );

drop policy if exists chat_attachments_participant_insert
  on storage.objects;
create policy chat_attachments_participant_insert
  on storage.objects
  for insert
  to authenticated
  with check (
    bucket_id = 'chat-attachments'
    and array_length(storage.foldername(name), 1) = 2
    and (storage.foldername(name))[1] ~*
      '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$'
    and (storage.foldername(name))[2] = (select auth.uid())::text
    and storage.extension(name) in (
      'csv', 'doc', 'docx', 'jpeg', 'jpg', 'pdf',
      'png', 'txt', 'webp', 'xls', 'xlsx'
    )
    and metadata ->> 'mimetype' in (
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
    )
    and (
      case lower(storage.extension(name))
        when 'csv' then 'text/csv'
        when 'doc' then 'application/msword'
        when 'docx' then 'application/vnd.openxmlformats-officedocument.wordprocessingml.document'
        when 'jpeg' then 'image/jpeg'
        when 'jpg' then 'image/jpeg'
        when 'pdf' then 'application/pdf'
        when 'png' then 'image/png'
        when 'txt' then 'text/plain'
        when 'webp' then 'image/webp'
        when 'xls' then 'application/vnd.ms-excel'
        when 'xlsx' then 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'
        else null
      end
    ) = metadata ->> 'mimetype'
    and case
      when metadata ->> 'size' ~ '^[0-9]{1,8}$'
        then (metadata ->> 'size')::bigint
      else 0
    end between 1 and 20971520
    and exists (
      select 1
      from public.chat_rooms as room
      where room.id::text = (storage.foldername(name))[1]
        and (select auth.uid()) in (
          room.participant_one,
          room.participant_two
        )
    )
  );

drop policy if exists chat_attachments_upload_guard
  on storage.objects;
create policy chat_attachments_upload_guard
  on storage.objects
  as restrictive
  for insert
  to public
  with check (
    bucket_id <> 'chat-attachments'
    or (
      (select auth.uid()) is not null
      and array_length(storage.foldername(name), 1) = 2
      and (storage.foldername(name))[1] ~*
        '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$'
      and (storage.foldername(name))[2] = (select auth.uid())::text
      and storage.extension(name) in (
        'csv', 'doc', 'docx', 'jpeg', 'jpg', 'pdf',
        'png', 'txt', 'webp', 'xls', 'xlsx'
      )
      and metadata ->> 'mimetype' in (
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
      )
      and (
        case lower(storage.extension(name))
          when 'csv' then 'text/csv'
          when 'doc' then 'application/msword'
          when 'docx' then 'application/vnd.openxmlformats-officedocument.wordprocessingml.document'
          when 'jpeg' then 'image/jpeg'
          when 'jpg' then 'image/jpeg'
          when 'pdf' then 'application/pdf'
          when 'png' then 'image/png'
          when 'txt' then 'text/plain'
          when 'webp' then 'image/webp'
          when 'xls' then 'application/vnd.ms-excel'
          when 'xlsx' then 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'
          else null
        end
      ) = metadata ->> 'mimetype'
      and case
        when metadata ->> 'size' ~ '^[0-9]{1,8}$'
          then (metadata ->> 'size')::bigint
        else 0
      end between 1 and 20971520
      and exists (
        select 1
        from public.chat_rooms as room
        where room.id::text = (storage.foldername(name))[1]
          and (select auth.uid()) in (
            room.participant_one,
            room.participant_two
          )
      )
    )
  );

drop policy if exists chat_attachments_no_update_guard
  on storage.objects;
create policy chat_attachments_no_update_guard
  on storage.objects
  as restrictive
  for update
  to public
  using (bucket_id <> 'chat-attachments')
  with check (bucket_id <> 'chat-attachments');

-- No client DELETE policy is created. Unlinked uploads remain for future
-- controlled cleanup through a trusted Storage API worker.
drop policy if exists chat_attachments_uploader_delete
  on storage.objects;
drop policy if exists chat_attachments_no_delete_guard
  on storage.objects;
create policy chat_attachments_no_delete_guard
  on storage.objects
  as restrictive
  for delete
  to public
  using (bucket_id <> 'chat-attachments');

create or replace function private.send_chat_message(
  p_room_id uuid,
  p_message text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  room_record public.chat_rooms%rowtype;
  current_user_id uuid;
  recipient_id uuid;
  message_id uuid;
  recipient_count integer;
  message_time timestamptz;
  message_text text;
begin
  current_user_id := (select auth.uid());
  if current_user_id is null then
    raise exception 'Authentication is required';
  end if;
  if p_message is null
     or char_length(trim(p_message)) < 1
     or char_length(trim(p_message)) > 1000 then
    raise exception 'Messages must be 1 to 1000 characters';
  end if;

  select * into room_record
  from public.chat_rooms
  where id = p_room_id
  for update;

  if room_record.id is null
     or current_user_id not in (
       room_record.participant_one,
       room_record.participant_two
     ) then
    raise exception 'You cannot access this chat';
  end if;

  recipient_id := case
    when room_record.participant_one = current_user_id
      then room_record.participant_two
    else room_record.participant_one
  end;
  message_text := trim(p_message);
  message_time := clock_timestamp();

  insert into public.chat_messages (
    room_id,
    sender_id,
    message,
    message_type,
    created_at
  )
  values (
    p_room_id,
    current_user_id,
    message_text,
    'text',
    message_time
  )
  returning id into message_id;

  recipient_count := coalesce(
    (room_record.unread_count ->> recipient_id::text)::integer,
    0
  );

  update public.chat_rooms
  set
    last_message = message_text,
    last_message_at = message_time,
    unread_count = room_record.unread_count || jsonb_build_object(
      recipient_id::text,
      recipient_count + 1
    ),
    updated_at = message_time
  where id = p_room_id;

  return message_id;
end;
$$;

create or replace function private.send_chat_attachment_message(
  p_room_id uuid,
  p_message text,
  p_storage_path text,
  p_attachment_name text,
  p_content_type text,
  p_size_bytes bigint
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  room_record public.chat_rooms%rowtype;
  existing_message public.chat_messages%rowtype;
  current_user_id uuid;
  recipient_id uuid;
  message_id uuid;
  recipient_count integer;
  message_time timestamptz;
  message_text text;
  expected_content_type text;
  attachment_extension text;
  storage_extension text;
  object_exists boolean;
begin
  current_user_id := (select auth.uid());
  if current_user_id is null then
    raise exception 'Authentication is required';
  end if;
  if p_message is not null and char_length(trim(p_message)) > 1000 then
    raise exception 'Messages must be 1 to 1000 characters';
  end if;
  if p_attachment_name is null
     or char_length(trim(p_attachment_name)) not between 1 and 255
     or position('/' in p_attachment_name) > 0
     or position(chr(92) in p_attachment_name) > 0
     or p_attachment_name ~ '[[:cntrl:]]'
     or p_size_bytes is null
     or p_size_bytes not between 1 and 20971520 then
    raise exception 'The attachment is invalid';
  end if;

  attachment_extension := lower(
    substring(p_attachment_name from '\.([^.]+)$')
  );
  expected_content_type := case
    when right(lower(p_attachment_name), 5) = '.jpeg'
      or right(lower(p_attachment_name), 4) = '.jpg'
      then 'image/jpeg'
    when right(lower(p_attachment_name), 4) = '.png'
      then 'image/png'
    when right(lower(p_attachment_name), 5) = '.webp'
      then 'image/webp'
    when right(lower(p_attachment_name), 4) = '.pdf'
      then 'application/pdf'
    when right(lower(p_attachment_name), 4) = '.doc'
      then 'application/msword'
    when right(lower(p_attachment_name), 5) = '.docx'
      then 'application/vnd.openxmlformats-officedocument.wordprocessingml.document'
    when right(lower(p_attachment_name), 4) = '.xls'
      then 'application/vnd.ms-excel'
    when right(lower(p_attachment_name), 5) = '.xlsx'
      then 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'
    when right(lower(p_attachment_name), 4) = '.csv'
      then 'text/csv'
    when right(lower(p_attachment_name), 4) = '.txt'
      then 'text/plain'
    else null
  end;
  if expected_content_type is null
     or p_content_type is distinct from expected_content_type then
    raise exception 'The attachment type is not supported';
  end if;

  if p_storage_path is null
     or p_storage_path !~* (
       '^' || p_room_id::text || '/' || current_user_id::text
       || '/[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}'
       || '\.(csv|doc|docx|jpeg|jpg|pdf|png|txt|webp|xls|xlsx)$'
     ) then
    raise exception 'The attachment path is invalid';
  end if;
  storage_extension := lower(substring(p_storage_path from '\.([^.]+)$'));
  if attachment_extension is null
     or storage_extension is distinct from attachment_extension then
    raise exception 'The attachment path is invalid';
  end if;

  select * into room_record
  from public.chat_rooms
  where id = p_room_id
  for update;
  if room_record.id is null
     or current_user_id not in (
       room_record.participant_one,
       room_record.participant_two
     ) then
    raise exception 'You cannot access this chat';
  end if;

  select exists (
    select 1
    from storage.objects as object
    where object.bucket_id = 'chat-attachments'
      and object.name = p_storage_path
      and object.metadata ->> 'mimetype' = p_content_type
      and case
        when object.metadata ->> 'size' ~ '^[0-9]{1,8}$'
          then (object.metadata ->> 'size')::bigint
        else -1
      end = p_size_bytes
  ) into object_exists;
  if not object_exists then
    raise exception 'The attachment is not available';
  end if;

  select * into existing_message
  from public.chat_messages
  where attachment_path = p_storage_path;
  if found then
    if existing_message.room_id <> p_room_id
       or existing_message.sender_id <> current_user_id
       or existing_message.attachment_name <> p_attachment_name
       or existing_message.attachment_content_type <> p_content_type
       or existing_message.attachment_size_bytes <> p_size_bytes then
      raise exception 'The attachment is already linked to another message';
    end if;
    return existing_message.id;
  end if;

  recipient_id := case
    when room_record.participant_one = current_user_id
      then room_record.participant_two
    else room_record.participant_one
  end;
  message_text := coalesce(trim(p_message), '');
  message_time := clock_timestamp();

  insert into public.chat_messages (
    room_id,
    sender_id,
    message,
    message_type,
    attachment_path,
    attachment_name,
    attachment_content_type,
    attachment_size_bytes,
    created_at
  )
  values (
    p_room_id,
    current_user_id,
    message_text,
    'file',
    p_storage_path,
    p_attachment_name,
    p_content_type,
    p_size_bytes,
    message_time
  )
  returning id into message_id;

  recipient_count := coalesce(
    (room_record.unread_count ->> recipient_id::text)::integer,
    0
  );

  update public.chat_rooms
  set
    last_message = case
      when message_text = '' then '[File] ' || p_attachment_name
      else message_text
    end,
    last_message_at = message_time,
    unread_count = room_record.unread_count || jsonb_build_object(
      recipient_id::text,
      recipient_count + 1
    ),
    updated_at = message_time
  where id = p_room_id;

  return message_id;
end;
$$;

create or replace function public.send_chat_attachment_message(
  p_room_id uuid,
  p_message text,
  p_storage_path text,
  p_attachment_name text,
  p_content_type text,
  p_size_bytes bigint
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
begin
  return private.send_chat_attachment_message(
    p_room_id,
    p_message,
    p_storage_path,
    p_attachment_name,
    p_content_type,
    p_size_bytes
  );
end;
$$;

revoke execute on function private.send_chat_attachment_message(
  uuid, text, text, text, text, bigint
) from public, anon, authenticated;

revoke execute on function public.send_chat_attachment_message(
  uuid, text, text, text, text, bigint
) from public, anon;
grant execute on function public.send_chat_attachment_message(
  uuid, text, text, text, text, bigint
) to authenticated;

revoke execute on function private.send_chat_message(uuid, text)
  from public, anon, authenticated;
