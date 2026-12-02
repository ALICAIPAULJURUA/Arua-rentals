-- Keep the private schema closed to API roles. Definer wrappers allow only
-- these authenticated RPCs to reach their private implementations.
create or replace function private.open_chat_room(p_listing_id uuid)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  listing_record public.listings%rowtype;
  current_user_id uuid;
  canonical_one uuid;
  canonical_two uuid;
  room_id uuid;
begin
  current_user_id := (select auth.uid());
  if current_user_id is null then
    raise exception 'Authentication is required';
  end if;

  select * into listing_record
  from public.listings
  where id = p_listing_id
  for share;

  if listing_record.id is null or listing_record.status <> 'approved' then
    raise exception 'This listing is not available for chat';
  end if;
  if listing_record.owner_id = current_user_id then
    raise exception 'You cannot chat with yourself';
  end if;

  if current_user_id::text < listing_record.owner_id::text then
    canonical_one := current_user_id;
    canonical_two := listing_record.owner_id;
  else
    canonical_one := listing_record.owner_id;
    canonical_two := current_user_id;
  end if;

  select id into room_id
  from public.chat_rooms
  where listing_id = p_listing_id
    and participant_one = canonical_one
    and participant_two = canonical_two;

  if room_id is not null then
    return room_id;
  end if;

  insert into public.chat_rooms (
    listing_id,
    participant_one,
    participant_two,
    unread_count
  )
  values (
    p_listing_id,
    canonical_one,
    canonical_two,
    jsonb_build_object(canonical_one::text, 0, canonical_two::text, 0)
  )
  on conflict (listing_id, participant_one, participant_two) do nothing
  returning id into room_id;

  if room_id is null then
    select id into room_id
    from public.chat_rooms
    where listing_id = p_listing_id
      and participant_one = canonical_one
      and participant_two = canonical_two;
  end if;

  return room_id;
end;
$$;

create or replace function public.open_chat_room(p_listing_id uuid)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
begin
  return private.open_chat_room(p_listing_id);
end;
$$;

create or replace function public.send_chat_message(
  p_room_id uuid,
  p_message text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
begin
  return private.send_chat_message(p_room_id, p_message);
end;
$$;

create or replace function public.mark_chat_read(p_room_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.mark_chat_read(p_room_id);
end;
$$;

revoke execute on function private.open_chat_room(uuid)
  from public, anon, authenticated;
revoke execute on function private.send_chat_message(uuid, text)
  from public, anon, authenticated;
revoke execute on function private.mark_chat_read(uuid)
  from public, anon, authenticated;

revoke execute on function public.open_chat_room(uuid) from public, anon;
revoke execute on function public.send_chat_message(uuid, text) from public, anon;
revoke execute on function public.mark_chat_read(uuid) from public, anon;
grant execute on function public.open_chat_room(uuid) to authenticated;
grant execute on function public.send_chat_message(uuid, text) to authenticated;
grant execute on function public.mark_chat_read(uuid) to authenticated;

revoke insert, update, delete on table
  public.chat_rooms,
  public.chat_messages
from public, anon, authenticated;

do $$
begin
  if not exists (
    select 1
    from pg_publication
    where pubname = 'supabase_realtime'
  ) then
    create publication supabase_realtime;
  end if;

  if not exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'chat_rooms'
  ) then
    alter publication supabase_realtime add table public.chat_rooms;
  end if;

  if not exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'chat_messages'
  ) then
    alter publication supabase_realtime add table public.chat_messages;
  end if;
end;
$$;