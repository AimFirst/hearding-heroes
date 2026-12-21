-- Single kingdom save slot per authenticated user.
create table public.player_saves (
  user_id uuid primary key references auth.users(id) on delete cascade,
  schema_version integer not null check (schema_version >= 1),
  save_revision bigint not null default 1 check (save_revision >= 1),
  frontier_rank integer not null default 1 check (frontier_rank >= 1),
  charter_star_rank integer not null default 1 check (charter_star_rank between 1 and 5),
  crown_seals integer not null default 0 check (crown_seals >= 0),
  playtime_seconds double precision not null default 0 check (playtime_seconds >= 0),
  device_id text not null,
  payload jsonb not null check (pg_column_size(payload) <= 262144),
  updated_at timestamptz not null default now()
);

alter table public.player_saves enable row level security;

-- Explicit grants (required when Data API auto-exposure is disabled).
revoke all on table public.player_saves from anon;
grant select, insert, update, delete on table public.player_saves to authenticated;

-- Strict owner-only RLS policies (never use deprecated auth.role()).
create policy "player_saves_select_own"
  on public.player_saves for select
  to authenticated
  using ((select auth.uid()) = user_id);

create policy "player_saves_insert_own"
  on public.player_saves for insert
  to authenticated
  with check ((select auth.uid()) = user_id);

create policy "player_saves_update_own"
  on public.player_saves for update
  to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "player_saves_delete_own"
  on public.player_saves for delete
  to authenticated
  using ((select auth.uid()) = user_id);

-- Atomic compare-and-swap upsert RPC preventing silent overwrites across devices.
create or replace function public.upsert_player_save(
  p_expected_revision bigint,
  p_schema_version integer,
  p_frontier_rank integer,
  p_charter_star_rank integer,
  p_crown_seals integer,
  p_playtime_seconds double precision,
  p_device_id text,
  p_payload jsonb
)
returns jsonb
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_user_id uuid := (select auth.uid());
  v_row public.player_saves%rowtype;
begin
  if v_user_id is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  if p_expected_revision = 0 then
    insert into public.player_saves (
      user_id, schema_version, save_revision, frontier_rank,
      charter_star_rank, crown_seals, playtime_seconds, device_id, payload, updated_at
    )
    values (
      v_user_id, p_schema_version, 1, p_frontier_rank,
      p_charter_star_rank, p_crown_seals, p_playtime_seconds, p_device_id, p_payload, now()
    )
    on conflict (user_id) do nothing
    returning * into v_row;

    if found then
      return jsonb_build_object(
        'status', 'ok',
        'save_revision', v_row.save_revision,
        'updated_at', v_row.updated_at
      );
    end if;
  else
    update public.player_saves
       set schema_version = p_schema_version,
           save_revision = save_revision + 1,
           frontier_rank = p_frontier_rank,
           charter_star_rank = p_charter_star_rank,
           crown_seals = p_crown_seals,
           playtime_seconds = p_playtime_seconds,
           device_id = p_device_id,
           payload = p_payload,
           updated_at = now()
     where user_id = v_user_id
       and save_revision = p_expected_revision
    returning * into v_row;

    if found then
      return jsonb_build_object(
        'status', 'ok',
        'save_revision', v_row.save_revision,
        'updated_at', v_row.updated_at
      );
    end if;
  end if;

  select * into v_row
    from public.player_saves
   where user_id = v_user_id;

  return jsonb_build_object(
    'status', 'conflict',
    'remote', jsonb_build_object(
      'schema_version', v_row.schema_version,
      'save_revision', v_row.save_revision,
      'frontier_rank', v_row.frontier_rank,
      'charter_star_rank', v_row.charter_star_rank,
      'crown_seals', v_row.crown_seals,
      'playtime_seconds', v_row.playtime_seconds,
      'device_id', v_row.device_id,
      'updated_at', v_row.updated_at
    )
  );
end;
$$;

revoke all on function public.upsert_player_save(
  bigint, integer, integer, integer, integer, double precision, text, jsonb
) from public;
grant execute on function public.upsert_player_save(
  bigint, integer, integer, integer, integer, double precision, text, jsonb
) to authenticated;
