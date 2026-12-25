-- Harden public.player_saves against unauthenticated RPC calls, unbounded
-- device_id strings, and high-frequency write/WAL spam.

-- 1. Explicitly revoke EXECUTE from anon (default privileges granted it directly,
--    so REVOKE ... FROM PUBLIC did not remove anon's grant).
revoke all on function public.upsert_player_save(
  bigint, integer, integer, integer, integer, double precision, text, jsonb
) from anon;

-- 2. Cap device_id length so a single authenticated user cannot store multi-MB strings.
alter table public.player_saves
  add constraint player_saves_device_id_length
  check (char_length(device_id) between 1 and 128);

-- 3. Enforce server-side write cooldown (3s) and server-authoritative updated_at
--    across both upsert_player_save RPC and direct PostgREST INSERT/UPDATE calls.
create or replace function public.enforce_player_save_write_guard()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if tg_op = 'UPDATE'
     and old.updated_at is not null
     and (now() - old.updated_at) < interval '3 seconds' then
    raise exception 'Cloud save rate limit exceeded; please wait a few seconds before saving again.'
      using errcode = 'P0001';
  end if;

  new.updated_at := now();
  return new;
end;
$$;

revoke all on function public.enforce_player_save_write_guard() from public, anon;
grant execute on function public.enforce_player_save_write_guard() to authenticated;

drop trigger if exists trg_player_saves_write_guard on public.player_saves;
create trigger trg_player_saves_write_guard
  before insert or update on public.player_saves
  for each row
  execute function public.enforce_player_save_write_guard();
