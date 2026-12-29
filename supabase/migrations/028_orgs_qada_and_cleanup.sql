-- ============================================================
-- SOHBA — Migration 028
-- Phase 7:
--   A) Multi-Tenant Organization Isolation (Organizations -> Groups)
--   B) Qada & Tawbah + 200 Sayyiat Lock System
--   C) Two Focused Streaks (All 5 Prayers + Fajr) & Ledger Fixes
-- ============================================================
-- Fully idempotent (safe to re-run).
-- ============================================================

-- ============================================================
-- PART A: MULTI-TENANT ORGANIZATIONS
-- ============================================================

-- 1. Organizations table
create table if not exists public.organizations (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  type text not null check (type in ('school', 'mosque', 'general')),
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now()
);

create index if not exists organizations_type_idx
  on public.organizations(type);

alter table public.organizations enable row level security;

-- 2. Organization admins table
create table if not exists public.organization_admins (
  organization_id uuid not null references public.organizations(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (organization_id, user_id)
);

create index if not exists organization_admins_user_idx
  on public.organization_admins(user_id);

alter table public.organization_admins enable row level security;

-- 3. Add nullable organization_id to groups, challenges, daily_lessons, admin_alerts
--    and join_code to groups
alter table public.groups
  add column if not exists organization_id uuid references public.organizations(id) on delete set null,
  add column if not exists join_code text;

alter table public.challenges
  add column if not exists organization_id uuid references public.organizations(id) on delete cascade;

alter table public.daily_lessons
  add column if not exists organization_id uuid references public.organizations(id) on delete set null;

alter table public.admin_alerts
  add column if not exists organization_id uuid references public.organizations(id) on delete cascade;

create index if not exists groups_organization_idx
  on public.groups(organization_id);
create index if not exists challenges_organization_idx
  on public.challenges(organization_id);
create index if not exists daily_lessons_organization_idx
  on public.daily_lessons(organization_id);
create index if not exists admin_alerts_organization_idx
  on public.admin_alerts(organization_id);

-- 4. Helper: generate unique uppercase 6-char alphanumeric join_code
create or replace function public._generate_group_join_code()
returns text
language plpgsql
security definer
set search_path = public
as $$
declare
  v_alphabet constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  v_code text;
  v_attempt int := 0;
  v_i int;
begin
  loop
    v_attempt := v_attempt + 1;
    v_code := '';
    for v_i in 1..6 loop
      v_code := v_code || substr(
        v_alphabet,
        1 + floor(random() * length(v_alphabet))::int,
        1
      );
    end loop;

    exit when not exists (
      select 1 from public.groups
      where upper(join_code) = v_code
         or upper(invite_code) = v_code
    );

    if v_attempt >= 50 then
      raise exception 'Failed to generate unique group join code';
    end if;
  end loop;

  return v_code;
end;
$$;

-- 5. Backfill default organization for legacy data + backfill unique join_codes
--    Note: global daily_lessons remain organization_id IS NULL so every
--    organization can access global lessons via get_org_daily_lessons().
do $$
declare
  v_default_org_id uuid;
  v_grp record;
  v_candidate text;
begin
  select id into v_default_org_id
  from public.organizations
  order by created_at asc
  limit 1;

  if v_default_org_id is null then
    insert into public.organizations (name, type)
    values ('مؤسسة صحبة العامة', 'general')
    returning id into v_default_org_id;
  end if;

  -- Backfill groups.organization_id
  update public.groups
  set organization_id = v_default_org_id
  where organization_id is null;

  -- Backfill groups.join_code (reuse valid 6-char invite_code when unique, else generate)
  for v_grp in
    select id, invite_code, join_code
    from public.groups
    where join_code is null or join_code !~ '^[A-Z0-9]{6}$'
  loop
    v_candidate := upper(trim(coalesce(v_grp.invite_code, '')));
    if v_candidate ~ '^[A-Z0-9]{6}$' and not exists (
      select 1 from public.groups
      where id != v_grp.id and upper(join_code) = v_candidate
    ) then
      update public.groups
      set join_code = v_candidate
      where id = v_grp.id;
    else
      v_candidate := public._generate_group_join_code();
      update public.groups
      set join_code = v_candidate
      where id = v_grp.id;
    end if;
  end loop;

  -- Normalize any lowercase join_code
  update public.groups
  set join_code = upper(trim(join_code))
  where join_code is not null and join_code != upper(trim(join_code));

  -- Backfill challenges.organization_id from linked group, then default org
  update public.challenges c
  set organization_id = g.organization_id
  from public.groups g
  where c.group_id = g.id
    and c.organization_id is null;

  update public.challenges
  set organization_id = v_default_org_id
  where organization_id is null;

  -- Backfill admin_alerts.organization_id from linked group, then default org
  update public.admin_alerts a
  set organization_id = g.organization_id
  from public.groups g
  where a.group_id = g.id
    and a.organization_id is null;

  update public.admin_alerts
  set organization_id = v_default_org_id
  where organization_id is null;
end $$;

-- Enforce join_code format & uniqueness
alter table public.groups
  drop constraint if exists groups_join_code_format_check;
alter table public.groups
  add constraint groups_join_code_format_check
  check (join_code is null or join_code ~ '^[A-Z0-9]{6}$');

create unique index if not exists groups_join_code_upper_uniq
  on public.groups (upper(join_code))
  where join_code is not null;

-- Allow different organizations to share the same group/class name
drop index if exists public.groups_name_lower_idx;
create unique index if not exists groups_org_name_lower_uniq
  on public.groups (organization_id, lower(name));

-- 6. Multi-tenant SECURITY DEFINER helper functions
create or replace function public.is_system_admin(
  p_user_id uuid default auth.uid()
)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.profiles
    where id = p_user_id
      and is_admin = true
  );
$$;

grant execute on function public.is_system_admin(uuid) to authenticated;

create or replace function public.user_org_id(p_user_id uuid)
returns uuid
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_org_id uuid;
begin
  if p_user_id is null then
    return null;
  end if;

  -- 1) Primary source: user's current group
  select g.organization_id
  into v_org_id
  from public.profiles p
  join public.groups g on g.id = p.current_group_id
  where p.id = p_user_id
  limit 1;

  if v_org_id is not null then
    return v_org_id;
  end if;

  -- 2) Fallback: latest group membership
  select g.organization_id
  into v_org_id
  from public.group_members gm
  join public.groups g on g.id = gm.group_id
  where gm.user_id = p_user_id
  order by gm.joined_at desc
  limit 1;

  if v_org_id is not null then
    return v_org_id;
  end if;

  -- 3) Fallback: organization admin assignment
  select oa.organization_id
  into v_org_id
  from public.organization_admins oa
  where oa.user_id = p_user_id
  order by oa.created_at asc
  limit 1;

  return v_org_id;
end;
$$;

grant execute on function public.user_org_id(uuid) to authenticated;

create or replace function public.is_org_admin(
  p_user_id uuid,
  p_org_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select
    p_user_id is not null
    and p_org_id is not null
    and exists (
      select 1
      from public.organization_admins oa
      where oa.user_id = p_user_id
        and oa.organization_id = p_org_id
    );
$$;

grant execute on function public.is_org_admin(uuid, uuid) to authenticated;

create or replace function public.is_group_admin(
  p_user_id uuid,
  p_group_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select
    p_user_id is not null
    and p_group_id is not null
    and exists (
      select 1
      from public.group_members gm
      where gm.user_id = p_user_id
        and gm.group_id = p_group_id
        and gm.role = 'admin'
    );
$$;

grant execute on function public.is_group_admin(uuid, uuid) to authenticated;

-- 7. Auto-populate organization_id / join_code on inserts for legacy callers
create or replace function public._sync_group_defaults()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_code text;
begin
  if new.join_code is null or new.join_code !~ '^[A-Z0-9]{6}$' then
    v_code := upper(trim(coalesce(new.invite_code, '')));
    if v_code !~ '^[A-Z0-9]{6}$' or exists (
      select 1 from public.groups where upper(join_code) = v_code
    ) then
      v_code := public._generate_group_join_code();
    end if;
    new.join_code := v_code;
  else
    new.join_code := upper(trim(new.join_code));
  end if;

  if new.invite_code is null or trim(new.invite_code) = '' then
    new.invite_code := new.join_code;
  end if;

  if new.organization_id is null then
    new.organization_id := public.user_org_id(coalesce(new.created_by, auth.uid()));
  end if;

  return new;
end;
$$;

drop trigger if exists trg_sync_group_defaults on public.groups;
create trigger trg_sync_group_defaults
  before insert on public.groups
  for each row execute function public._sync_group_defaults();

create or replace function public._sync_org_from_group()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if new.organization_id is null and new.group_id is not null then
    select organization_id into new.organization_id
    from public.groups
    where id = new.group_id;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_challenges_sync_org on public.challenges;
create trigger trg_challenges_sync_org
  before insert on public.challenges
  for each row execute function public._sync_org_from_group();

drop trigger if exists trg_admin_alerts_sync_org on public.admin_alerts;
create trigger trg_admin_alerts_sync_org
  before insert on public.admin_alerts
  for each row execute function public._sync_org_from_group();

-- 8. STRICT MULTI-TENANT RLS POLICIES

-- ---------- organizations ----------
drop policy if exists "Users read own organization" on public.organizations;
create policy "Users read own organization"
  on public.organizations for select
  using (
    public.is_system_admin(auth.uid())
    or id = public.user_org_id(auth.uid())
    or public.is_org_admin(auth.uid(), id)
  );

drop policy if exists "System admins manage organizations" on public.organizations;
create policy "System admins manage organizations"
  on public.organizations for all
  using (public.is_system_admin(auth.uid()))
  with check (public.is_system_admin(auth.uid()));

-- ---------- organization_admins ----------
drop policy if exists "Admins read org admins" on public.organization_admins;
create policy "Admins read org admins"
  on public.organization_admins for select
  using (
    public.is_system_admin(auth.uid())
    or user_id = auth.uid()
    or public.is_org_admin(auth.uid(), organization_id)
  );

drop policy if exists "System admins manage org admins" on public.organization_admins;
create policy "System admins manage org admins"
  on public.organization_admins for all
  using (public.is_system_admin(auth.uid()))
  with check (public.is_system_admin(auth.uid()));

-- ---------- groups ----------
drop policy if exists "Members can view their group" on public.groups;
drop policy if exists "Authenticated users can create groups" on public.groups;
drop policy if exists "Group admins can update" on public.groups;
drop policy if exists "Org scoped select groups" on public.groups;
drop policy if exists "Org admins insert groups" on public.groups;
drop policy if exists "Org admins update groups" on public.groups;
drop policy if exists "Org admins delete groups" on public.groups;

create policy "Org scoped select groups"
  on public.groups for select
  using (
    public.is_system_admin(auth.uid())
    or organization_id = public.user_org_id(auth.uid())
    or public.is_org_admin(auth.uid(), organization_id)
  );

create policy "Org admins insert groups"
  on public.groups for insert
  with check (
    public.is_system_admin(auth.uid())
    or public.is_org_admin(auth.uid(), organization_id)
  );

create policy "Org admins update groups"
  on public.groups for update
  using (
    public.is_system_admin(auth.uid())
    or public.is_org_admin(auth.uid(), organization_id)
    or (
      organization_id = public.user_org_id(auth.uid())
      and public.is_group_admin(auth.uid(), id)
    )
  )
  with check (
    public.is_system_admin(auth.uid())
    or public.is_org_admin(auth.uid(), organization_id)
    or (
      organization_id = public.user_org_id(auth.uid())
      and public.is_group_admin(auth.uid(), id)
    )
  );

create policy "Org admins delete groups"
  on public.groups for delete
  using (
    public.is_system_admin(auth.uid())
    or public.is_org_admin(auth.uid(), organization_id)
  );

-- ---------- group_members ----------
drop policy if exists "Members can view same group members" on public.group_members;
drop policy if exists "Users can join groups" on public.group_members;
drop policy if exists "Admins can manage members" on public.group_members;
drop policy if exists "Org scoped select group_members" on public.group_members;
drop policy if exists "Org scoped insert group_members" on public.group_members;
drop policy if exists "Org scoped update group_members" on public.group_members;
drop policy if exists "Org scoped delete group_members" on public.group_members;

create policy "Org scoped select group_members"
  on public.group_members for select
  using (
    public.is_system_admin(auth.uid())
    or exists (
      select 1 from public.groups g
      where g.id = group_id
        and (
          g.organization_id = public.user_org_id(auth.uid())
          or public.is_org_admin(auth.uid(), g.organization_id)
        )
    )
  );

create policy "Org scoped insert group_members"
  on public.group_members for insert
  with check (
    public.is_system_admin(auth.uid())
    or exists (
      select 1 from public.groups g
      where g.id = group_id
        and (
          public.is_org_admin(auth.uid(), g.organization_id)
          or (
            user_id = auth.uid()
            and (
              public.user_org_id(auth.uid()) is null
              or g.organization_id = public.user_org_id(auth.uid())
            )
          )
        )
    )
  );

create policy "Org scoped update group_members"
  on public.group_members for update
  using (
    public.is_system_admin(auth.uid())
    or exists (
      select 1 from public.groups g
      where g.id = group_id
        and (
          public.is_org_admin(auth.uid(), g.organization_id)
          or (
            g.organization_id = public.user_org_id(auth.uid())
            and public.is_group_admin(auth.uid(), group_id)
          )
        )
    )
  );

create policy "Org scoped delete group_members"
  on public.group_members for delete
  using (
    public.is_system_admin(auth.uid())
    or user_id = auth.uid()
    or exists (
      select 1 from public.groups g
      where g.id = group_id
        and (
          public.is_org_admin(auth.uid(), g.organization_id)
          or (
            g.organization_id = public.user_org_id(auth.uid())
            and public.is_group_admin(auth.uid(), group_id)
          )
        )
    )
  );

-- ---------- challenges ----------
drop policy if exists "Group members see challenges" on public.challenges;
drop policy if exists "Org scoped select challenges" on public.challenges;
drop policy if exists "Org scoped insert challenges" on public.challenges;
drop policy if exists "Org scoped update challenges" on public.challenges;
drop policy if exists "Org scoped delete challenges" on public.challenges;

create policy "Org scoped select challenges"
  on public.challenges for select
  using (
    public.is_system_admin(auth.uid())
    or organization_id = public.user_org_id(auth.uid())
    or public.is_org_admin(auth.uid(), organization_id)
  );

create policy "Org scoped insert challenges"
  on public.challenges for insert
  with check (
    public.is_system_admin(auth.uid())
    or public.is_org_admin(auth.uid(), organization_id)
    or (
      organization_id = public.user_org_id(auth.uid())
      and group_id is not null
      and public.is_group_admin(auth.uid(), group_id)
    )
  );

create policy "Org scoped update challenges"
  on public.challenges for update
  using (
    public.is_system_admin(auth.uid())
    or public.is_org_admin(auth.uid(), organization_id)
    or (
      organization_id = public.user_org_id(auth.uid())
      and group_id is not null
      and public.is_group_admin(auth.uid(), group_id)
    )
  );

create policy "Org scoped delete challenges"
  on public.challenges for delete
  using (
    public.is_system_admin(auth.uid())
    or public.is_org_admin(auth.uid(), organization_id)
    or (
      organization_id = public.user_org_id(auth.uid())
      and group_id is not null
      and public.is_group_admin(auth.uid(), group_id)
    )
  );

-- ---------- challenge_participants ----------
drop policy if exists "Group members see participation" on public.challenge_participants;
drop policy if exists "Org scoped select challenge_participants" on public.challenge_participants;
drop policy if exists "Org scoped write challenge_participants" on public.challenge_participants;

create policy "Org scoped select challenge_participants"
  on public.challenge_participants for select
  using (
    public.is_system_admin(auth.uid())
    or exists (
      select 1 from public.challenges c
      where c.id = challenge_id
        and (
          c.organization_id = public.user_org_id(auth.uid())
          or public.is_org_admin(auth.uid(), c.organization_id)
        )
    )
  );

create policy "Org scoped write challenge_participants"
  on public.challenge_participants for all
  using (
    public.is_system_admin(auth.uid())
    or (
      user_id = auth.uid()
      and exists (
        select 1 from public.challenges c
        where c.id = challenge_id
          and c.organization_id = public.user_org_id(auth.uid())
      )
    )
    or exists (
      select 1 from public.challenges c
      where c.id = challenge_id
        and public.is_org_admin(auth.uid(), c.organization_id)
    )
  )
  with check (
    public.is_system_admin(auth.uid())
    or (
      user_id = auth.uid()
      and exists (
        select 1 from public.challenges c
        where c.id = challenge_id
          and c.organization_id = public.user_org_id(auth.uid())
      )
    )
    or exists (
      select 1 from public.challenges c
      where c.id = challenge_id
        and public.is_org_admin(auth.uid(), c.organization_id)
    )
  );

-- ---------- challenge_groups ----------
drop policy if exists "read all challenge_groups" on public.challenge_groups;
drop policy if exists "admin write challenge_groups" on public.challenge_groups;
drop policy if exists "Org scoped select challenge_groups" on public.challenge_groups;
drop policy if exists "Org admins manage challenge_groups" on public.challenge_groups;

create policy "Org scoped select challenge_groups"
  on public.challenge_groups for select
  using (
    public.is_system_admin(auth.uid())
    or exists (
      select 1 from public.challenges c
      where c.id = challenge_id
        and (
          c.organization_id = public.user_org_id(auth.uid())
          or public.is_org_admin(auth.uid(), c.organization_id)
        )
    )
  );

create policy "Org admins manage challenge_groups"
  on public.challenge_groups for all
  using (
    public.is_system_admin(auth.uid())
    or exists (
      select 1 from public.challenges c
      where c.id = challenge_id
        and public.is_org_admin(auth.uid(), c.organization_id)
    )
  )
  with check (
    public.is_system_admin(auth.uid())
    or exists (
      select 1 from public.challenges c
      where c.id = challenge_id
        and public.is_org_admin(auth.uid(), c.organization_id)
    )
  );

-- ---------- daily_lessons ----------
drop policy if exists "Anyone reads lessons" on public.daily_lessons;
drop policy if exists "Admins can insert lessons" on public.daily_lessons;
drop policy if exists "Admins can update lessons" on public.daily_lessons;
drop policy if exists "Admins can delete lessons" on public.daily_lessons;
drop policy if exists "Org scoped select daily_lessons" on public.daily_lessons;
drop policy if exists "Org admins insert daily_lessons" on public.daily_lessons;
drop policy if exists "Org admins update daily_lessons" on public.daily_lessons;
drop policy if exists "Org admins delete daily_lessons" on public.daily_lessons;

create policy "Org scoped select daily_lessons"
  on public.daily_lessons for select
  using (
    public.is_system_admin(auth.uid())
    or organization_id is null
    or organization_id = public.user_org_id(auth.uid())
    or public.is_org_admin(auth.uid(), organization_id)
  );

create policy "Org admins insert daily_lessons"
  on public.daily_lessons for insert
  with check (
    public.is_system_admin(auth.uid())
    or (
      organization_id is not null
      and public.is_org_admin(auth.uid(), organization_id)
    )
  );

create policy "Org admins update daily_lessons"
  on public.daily_lessons for update
  using (
    public.is_system_admin(auth.uid())
    or (
      organization_id is not null
      and public.is_org_admin(auth.uid(), organization_id)
    )
  )
  with check (
    public.is_system_admin(auth.uid())
    or (
      organization_id is not null
      and public.is_org_admin(auth.uid(), organization_id)
    )
  );

create policy "Org admins delete daily_lessons"
  on public.daily_lessons for delete
  using (
    public.is_system_admin(auth.uid())
    or (
      organization_id is not null
      and public.is_org_admin(auth.uid(), organization_id)
    )
  );

-- ---------- admin_alerts ----------
drop policy if exists "Admins read their group alerts" on public.admin_alerts;
drop policy if exists "Admins resolve alerts" on public.admin_alerts;
drop policy if exists "Users insert their own alerts" on public.admin_alerts;
drop policy if exists "Org scoped select admin_alerts" on public.admin_alerts;
drop policy if exists "Org scoped update admin_alerts" on public.admin_alerts;
drop policy if exists "Org scoped insert admin_alerts" on public.admin_alerts;
drop policy if exists "Org scoped delete admin_alerts" on public.admin_alerts;

create policy "Org scoped select admin_alerts"
  on public.admin_alerts for select
  using (
    public.is_system_admin(auth.uid())
    or public.is_org_admin(auth.uid(), organization_id)
    or (
      organization_id = public.user_org_id(auth.uid())
      and group_id is not null
      and public.is_group_admin(auth.uid(), group_id)
    )
  );

create policy "Org scoped update admin_alerts"
  on public.admin_alerts for update
  using (
    public.is_system_admin(auth.uid())
    or public.is_org_admin(auth.uid(), organization_id)
    or (
      organization_id = public.user_org_id(auth.uid())
      and group_id is not null
      and public.is_group_admin(auth.uid(), group_id)
    )
  );

create policy "Org scoped insert admin_alerts"
  on public.admin_alerts for insert
  with check (
    auth.uid() = user_id
    or public.is_system_admin(auth.uid())
    or public.is_org_admin(auth.uid(), organization_id)
  );

create policy "Org scoped delete admin_alerts"
  on public.admin_alerts for delete
  using (
    public.is_system_admin(auth.uid())
    or public.is_org_admin(auth.uid(), organization_id)
  );

-- 9. SERVER-AUTHORITATIVE MULTI-TENANT RPCs

-- Helper: consecutive-day streak calculator (idempotent, safe if 027 not yet run)
create or replace function public._calc_consecutive_streak(
  p_dates date[],
  p_today date default current_date
)
returns int
language plpgsql
immutable
as $$
declare
  v_cursor date;
  v_streak int := 0;
begin
  if p_dates is null or array_length(p_dates, 1) is null then
    return 0;
  end if;

  if p_today = any(p_dates) then
    v_cursor := p_today;
  elsif (p_today - 1) = any(p_dates) then
    v_cursor := p_today - 1;
  else
    return 0;
  end if;

  while v_cursor = any(p_dates) and v_streak < 400 loop
    v_streak := v_streak + 1;
    v_cursor := v_cursor - 1;
  end loop;

  return v_streak;
end;
$$;

-- 9a. join_group_by_code(p_code text)
create or replace function public.join_group_by_code(p_code text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_code text := upper(trim(coalesce(p_code, '')));
  v_group public.groups;
  v_org public.organizations;
begin
  if v_uid is null then
    raise exception 'Unauthorized';
  end if;

  if v_code = '' then
    raise exception 'يرجى إدخال كود المجموعة';
  end if;

  select *
  into v_group
  from public.groups
  where (upper(join_code) = v_code or upper(invite_code) = v_code)
    and coalesce(is_active, true) = true
  limit 1;

  if v_group.id is null then
    raise exception 'كود المجموعة غير صحيح أو غير موجود';
  end if;

  -- Leave previous group(s) cleanly so user belongs to a single group/org
  delete from public.group_members
  where user_id = v_uid
    and group_id != v_group.id;

  -- Join target group idempotently
  insert into public.group_members (group_id, user_id, role)
  values (v_group.id, v_uid, 'member')
  on conflict (group_id, user_id) do nothing;

  -- Point profile to target group
  update public.profiles
  set current_group_id = v_group.id,
      updated_at = now()
  where id = v_uid;

  if v_group.organization_id is not null then
    select * into v_org
    from public.organizations
    where id = v_group.organization_id;
  end if;

  return jsonb_build_object(
    'group_id', v_group.id,
    'group_name', v_group.name,
    'description', v_group.description,
    'join_code', coalesce(v_group.join_code, v_group.invite_code),
    'organization_id', v_group.organization_id,
    'organization_name', v_org.name,
    'organization_type', v_org.type,
    'group', jsonb_build_object(
      'id', v_group.id,
      'name', v_group.name,
      'description', v_group.description,
      'join_code', coalesce(v_group.join_code, v_group.invite_code),
      'invite_code', v_group.invite_code,
      'organization_id', v_group.organization_id,
      'created_by', v_group.created_by
    ),
    'organization', case
      when v_org.id is not null then jsonb_build_object(
        'id', v_org.id,
        'name', v_org.name,
        'type', v_org.type
      )
      else null
    end
  );
end;
$$;

grant execute on function public.join_group_by_code(text) to authenticated;

-- 9b. create_organization(p_name text, p_type text) — System Admin only
create or replace function public.create_organization(
  p_name text,
  p_type text
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_name text := trim(coalesce(p_name, ''));
  v_type text := lower(trim(coalesce(p_type, '')));
  v_org public.organizations;
begin
  if v_uid is null or not public.is_system_admin(v_uid) then
    raise exception 'Unauthorized: system admin only';
  end if;

  if v_name = '' then
    raise exception 'اسم المؤسسة مطلوب';
  end if;

  if v_type not in ('school', 'mosque', 'general') then
    raise exception 'Invalid organization type: %', p_type;
  end if;

  insert into public.organizations (name, type, created_by)
  values (v_name, v_type, v_uid)
  returning * into v_org;

  return jsonb_build_object(
    'id', v_org.id,
    'name', v_org.name,
    'type', v_org.type,
    'created_by', v_org.created_by,
    'created_at', v_org.created_at
  );
end;
$$;

grant execute on function public.create_organization(text, text) to authenticated;

-- 9c. assign_org_admin(p_org_id uuid, p_email text) — System Admin only
create or replace function public.assign_org_admin(
  p_org_id uuid,
  p_email text
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_email text := lower(trim(coalesce(p_email, '')));
  v_target_user_id uuid;
begin
  if v_uid is null or not public.is_system_admin(v_uid) then
    raise exception 'Unauthorized: system admin only';
  end if;

  if p_org_id is null or not exists (
    select 1 from public.organizations where id = p_org_id
  ) then
    raise exception 'المؤسسة غير موجودة';
  end if;

  if v_email = '' then
    raise exception 'البريد الإلكتروني مطلوب';
  end if;

  select id
  into v_target_user_id
  from auth.users
  where lower(email) = v_email
  limit 1;

  if v_target_user_id is null then
    raise exception 'لم يتم العثور على مستخدم بهذا البريد الإلكتروني';
  end if;

  insert into public.organization_admins (organization_id, user_id)
  values (p_org_id, v_target_user_id)
  on conflict (organization_id, user_id) do nothing;

  return jsonb_build_object(
    'organization_id', p_org_id,
    'user_id', v_target_user_id,
    'email', v_email,
    'assigned', true
  );
end;
$$;

grant execute on function public.assign_org_admin(uuid, text) to authenticated;

-- 9d. create_group_in_org(p_name text, p_description text, p_org_id uuid)
create or replace function public.create_group_in_org(
  p_name text,
  p_description text default null,
  p_org_id uuid default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_name text := trim(coalesce(p_name, ''));
  v_desc text := nullif(trim(coalesce(p_description, '')), '');
  v_org_id uuid;
  v_code text;
  v_group public.groups;
begin
  if v_uid is null then
    raise exception 'Unauthorized';
  end if;

  if v_name = '' then
    raise exception 'اسم المجموعة مطلوب';
  end if;

  if p_org_id is not null then
    v_org_id := p_org_id;
  else
    select oa.organization_id
    into v_org_id
    from public.organization_admins oa
    where oa.user_id = v_uid
    order by oa.created_at asc
    limit 1;

    if v_org_id is null then
      v_org_id := public.user_org_id(v_uid);
    end if;
  end if;

  if v_org_id is null or not exists (
    select 1 from public.organizations where id = v_org_id
  ) then
    raise exception 'لم يتم تحديد المؤسسة';
  end if;

  if not (public.is_system_admin(v_uid) or public.is_org_admin(v_uid, v_org_id)) then
    raise exception 'Unauthorized: org admin or system admin only';
  end if;

  if exists (
    select 1 from public.groups
    where organization_id = v_org_id
      and lower(name) = lower(v_name)
  ) then
    raise exception 'يوجد مجموعة بنفس الاسم داخل هذه المؤسسة';
  end if;

  v_code := public._generate_group_join_code();

  insert into public.groups
    (name, description, invite_code, join_code, organization_id, created_by, is_active)
  values
    (v_name, v_desc, v_code, v_code, v_org_id, v_uid, true)
  returning * into v_group;

  return jsonb_build_object(
    'id', v_group.id,
    'name', v_group.name,
    'description', v_group.description,
    'join_code', v_group.join_code,
    'invite_code', v_group.invite_code,
    'organization_id', v_group.organization_id,
    'created_by', v_group.created_by,
    'created_at', v_group.created_at
  );
end;
$$;

grant execute on function public.create_group_in_org(text, text, uuid) to authenticated;

-- 9e. get_org_groups_leaderboard(p_start_date, p_end_date, p_org_id)
drop function if exists public.get_org_groups_leaderboard(date, date, uuid);

create or replace function public.get_org_groups_leaderboard(
  p_start_date date,
  p_end_date   date,
  p_org_id     uuid default null
)
returns table (
  group_id      uuid,
  group_name    text,
  join_code     text,
  members_count bigint,
  total_points  bigint,
  avg_points    numeric,
  mosque_count  bigint,
  rank          bigint
)
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_is_sys_admin boolean := public.is_system_admin(v_uid);
  v_caller_org_id uuid := public.user_org_id(v_uid);
  v_target_org_id uuid;
begin
  if v_uid is null then
    raise exception 'Unauthorized';
  end if;

  if p_org_id is not null then
    if not v_is_sys_admin
       and p_org_id is distinct from v_caller_org_id
       and not public.is_org_admin(v_uid, p_org_id) then
      raise exception 'Unauthorized';
    end if;
    v_target_org_id := p_org_id;
  else
    v_target_org_id := v_caller_org_id;
  end if;

  if v_target_org_id is null then
    return;
  end if;

  return query
    with group_scores as (
      select
        g.id as group_id,
        g.name as group_name,
        coalesce(g.join_code, g.invite_code) as join_code,
        count(distinct gm.user_id)::bigint as members_count,
        coalesce(sum(pl.hasanat), 0)::bigint as total_points,
        count(pl.id) filter (where pl.status = 'mosque')::bigint as mosque_count
      from public.groups g
      left join public.group_members gm on gm.group_id = g.id
      left join public.prayer_logs pl
        on pl.user_id = gm.user_id
        and pl.date between p_start_date and p_end_date
      where g.organization_id = v_target_org_id
        and coalesce(g.is_active, true) = true
      group by g.id, g.name, g.join_code, g.invite_code
    ),
    ranked as (
      select
        gs.group_id,
        gs.group_name,
        gs.join_code,
        gs.members_count,
        gs.total_points,
        round(gs.total_points::numeric / greatest(gs.members_count, 1), 1) as avg_points,
        gs.mosque_count
      from group_scores gs
    )
    select
      r.group_id,
      r.group_name,
      r.join_code,
      r.members_count,
      r.total_points,
      r.avg_points,
      r.mosque_count,
      dense_rank() over (order by r.avg_points desc, r.total_points desc)::bigint as rank
    from ranked r
    order by r.avg_points desc, r.total_points desc, r.group_name asc;
end;
$$;

grant execute on function public.get_org_groups_leaderboard(date, date, uuid) to authenticated;

-- Also scope legacy get_groups_leaderboard(date, date) to caller's organization
create or replace function public.get_groups_leaderboard(
  p_start_date date,
  p_end_date   date
)
returns table (
  group_id      uuid,
  group_name    text,
  members_count bigint,
  mosque_count  bigint,
  total_points  bigint,
  avg_points    numeric,
  rank          bigint
)
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_caller_org_id uuid := public.user_org_id(v_uid);
begin
  return query
    select
      l.group_id,
      l.group_name,
      l.members_count,
      l.mosque_count,
      l.total_points,
      l.avg_points,
      l.rank
    from public.get_org_groups_leaderboard(p_start_date, p_end_date, v_caller_org_id) l;
end;
$$;

grant execute on function public.get_groups_leaderboard(date, date) to authenticated;

-- 9f. get_group_members_leaderboard(p_group_id uuid default null)
--     Strictly scoped to caller's org, returning real member names (no anonymization),
--     current_streak, fajr_streak, total_hasanat, weekly_points, and rank.
drop function if exists public.get_group_members_leaderboard(uuid);

create or replace function public.get_group_members_leaderboard(
  p_group_id uuid default null
)
returns table (
  user_id        uuid,
  name           text,
  avatar_url     text,
  role           text,
  current_streak int,
  fajr_streak    int,
  total_hasanat  bigint,
  weekly_points  int,
  rank           bigint
)
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_group_id uuid;
  v_group_org_id uuid;
  v_caller_org_id uuid;
  v_today date := current_date;
  v_week_start date := current_date - 6;
begin
  if v_uid is null then
    raise exception 'Unauthorized';
  end if;

  v_group_id := coalesce(
    p_group_id,
    (select current_group_id from public.profiles where id = v_uid)
  );

  if v_group_id is null then
    return;
  end if;

  select organization_id
  into v_group_org_id
  from public.groups
  where id = v_group_id;

  if v_group_org_id is null then
    return;
  end if;

  v_caller_org_id := public.user_org_id(v_uid);

  if not public.is_system_admin(v_uid)
     and v_group_org_id is distinct from v_caller_org_id
     and not public.is_org_admin(v_uid, v_group_org_id) then
    raise exception 'Unauthorized';
  end if;

  return query
    with member_stats as (
      select
        p.id as user_id,
        p.name as name,
        p.avatar_url as avatar_url,
        gm.role as role,
        coalesce(p.current_streak, 0)::int as current_streak,
        public._calc_consecutive_streak(
          (
            select array_agg(distinct pl.date order by pl.date desc)
            from public.prayer_logs pl
            where pl.user_id = p.id
              and pl.prayer = 'fajr'
              and pl.status in ('mosque', 'congregation', 'individual')
              and pl.date >= v_today - 400
          ),
          v_today
        )::int as fajr_streak,
        coalesce(p.total_hasanat, 0)::bigint as total_hasanat,
        (
          coalesce((
            select sum(pl.hasanat)
            from public.prayer_logs pl
            where pl.user_id = p.id
              and pl.date between v_week_start and v_today
          ), 0)
          +
          coalesce((
            select sum(t.amount)
            from public.transactions t
            where t.user_id = p.id
              and t.amount > 0
              and t.type != 'tawbah'
              and t.created_at::date between v_week_start and v_today
          ), 0)
        )::int as weekly_points
      from public.group_members gm
      join public.profiles p on p.id = gm.user_id
      where gm.group_id = v_group_id
    )
    select
      ms.user_id,
      ms.name,
      ms.avatar_url,
      ms.role,
      ms.current_streak,
      ms.fajr_streak,
      ms.total_hasanat,
      ms.weekly_points,
      dense_rank() over (
        order by ms.weekly_points desc, ms.total_hasanat desc, ms.current_streak desc
      )::bigint as rank
    from member_stats ms
    order by ms.weekly_points desc, ms.total_hasanat desc, ms.current_streak desc, ms.name asc;
end;
$$;

grant execute on function public.get_group_members_leaderboard(uuid) to authenticated;

-- 9g. get_org_daily_lessons(p_limit int default 30)
drop function if exists public.get_org_daily_lessons(int);

create or replace function public.get_org_daily_lessons(
  p_limit int default 30
)
returns setof public.daily_lessons
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_org_id uuid;
begin
  if v_uid is null then
    raise exception 'Unauthorized';
  end if;

  v_org_id := public.user_org_id(v_uid);

  return query
    select dl.*
    from public.daily_lessons dl
    where dl.organization_id is null
       or dl.organization_id = v_org_id
       or public.is_org_admin(v_uid, dl.organization_id)
       or public.is_system_admin(v_uid)
    order by dl.publish_date desc nulls last, dl.created_at desc
    limit least(greatest(coalesce(p_limit, 30), 1), 100);
end;
$$;

grant execute on function public.get_org_daily_lessons(int) to authenticated;

-- Update create_multi_group_challenge to enforce org isolation and set organization_id
create or replace function public.create_multi_group_challenge(
  p_title       text,
  p_type        text,
  p_daily_time  text,
  p_target_days int,
  p_group_ids   uuid[]
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_org_id uuid;
  v_challenge_id uuid;
  v_gid uuid;
begin
  if v_uid is null then
    raise exception 'Unauthorized';
  end if;

  if p_group_ids is null or cardinality(p_group_ids) = 0 then
    raise exception 'يجب اختيار مجموعة واحدة على الأقل';
  end if;

  select organization_id into v_org_id
  from public.groups
  where id = p_group_ids[1];

  if not (public.is_system_admin(v_uid) or public.is_org_admin(v_uid, v_org_id)) then
    raise exception 'admin only';
  end if;

  -- Ensure all selected groups belong to the same organization
  if exists (
    select 1 from public.groups
    where id = any(p_group_ids)
      and organization_id is distinct from v_org_id
  ) then
    raise exception 'لا يمكن دمج مجموعات من مؤسسات مختلفة في تحدٍ واحد';
  end if;

  insert into public.challenges
    (group_id, organization_id, created_by, title, type, target_days, daily_time, starts_at, ends_at, status)
  values (
    p_group_ids[1],
    v_org_id,
    v_uid,
    p_title,
    p_type,
    p_target_days,
    p_daily_time,
    current_date,
    current_date + p_target_days,
    'active'
  )
  returning id into v_challenge_id;

  foreach v_gid in array p_group_ids loop
    insert into public.challenge_groups (challenge_id, group_id)
    values (v_challenge_id, v_gid)
    on conflict do nothing;
  end loop;

  return v_challenge_id;
end;
$$;

grant execute on function public.create_multi_group_challenge(text, text, text, int, uuid[]) to authenticated;

-- Update finalize_challenge_and_notify to allow Org Admin of challenge's org or System Admin
create or replace function public.finalize_challenge_and_notify(p_challenge_id uuid)
returns text
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid          uuid := auth.uid();
  v_challenge    record;
  v_winner_id    uuid;
  v_winner_name  text;
  v_winner_score bigint;
begin
  select * into v_challenge from public.challenges where id = p_challenge_id;
  if v_challenge is null then
    raise exception 'التحدي غير موجود';
  end if;

  if not (public.is_system_admin(v_uid) or public.is_org_admin(v_uid, v_challenge.organization_id)) then
    raise exception 'admin only';
  end if;

  select g.id, g.name, coalesce(sum(pl.hasanat), 0) as pts
  into v_winner_id, v_winner_name, v_winner_score
  from public.challenge_groups cg
  join public.groups g on g.id = cg.group_id
  join public.group_members gm on gm.group_id = g.id
  left join public.prayer_logs pl
    on pl.user_id = gm.user_id
    and pl.date between v_challenge.starts_at::date and v_challenge.ends_at::date
  where cg.challenge_id = p_challenge_id
  group by g.id, g.name
  order by pts desc
  limit 1;

  update public.challenges
  set status = 'finished',
      winner_group_id = v_winner_id,
      winner_name = v_winner_name
  where id = p_challenge_id;

  insert into public.notifications (user_id, type, title, message, icon)
  select distinct
    gm.user_id,
    'challenge_winner',
    'انتهى تحدي: ' || v_challenge.title,
    'الفائز: فرقة "' || coalesce(v_winner_name, 'غير محدد') || '" بمجموع ' ||
      coalesce(v_winner_score, 0) || ' حسنة! مبارك للأبطال.',
    'trophy'
  from public.challenge_groups cg
  join public.group_members gm on gm.group_id = cg.group_id
  where cg.challenge_id = p_challenge_id;

  return coalesce(v_winner_name, 'لا يوجد مشاركون');
end;
$$;

grant execute on function public.finalize_challenge_and_notify(uuid) to authenticated;

-- ============================================================
-- PART B: QADA & TAWBAH + LOCK SYSTEM (200 SAYYIAT -> CLEARED)
-- ============================================================

-- 1. Ensure prayer_logs.status CHECK includes 'qada'
alter table public.prayer_logs
  drop constraint if exists prayer_logs_status_check;

alter table public.prayer_logs
  add constraint prayer_logs_status_check
  check (status in ('upcoming', 'pending', 'mosque', 'congregation', 'individual', 'qada', 'missed'));

-- Ensure profiles has locked_date column
alter table public.profiles
  add column if not exists locked_date date;

-- Helper: Arabic prayer label for ledger / alerts
create or replace function public._prayer_name_ar(p_prayer text)
returns text
language sql
immutable
as $$
  select case p_prayer
    when 'fajr'    then 'الفجر'
    when 'dhuhr'   then 'الظهر'
    when 'asr'     then 'العصر'
    when 'maghrib' then 'المغرب'
    when 'isha'    then 'العشاء'
    else coalesce(p_prayer, '')
  end;
$$;

-- 2. Fix _recompute_user_totals (no dropped sayyiat_repented column,
--    and exclude 'tawbah' offset entries from total_hasanat)
create or replace function public._recompute_user_totals(p_user_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  h bigint;
  s bigint;
  i numeric(10,2);
begin
  if p_user_id is null then return; end if;

  h := coalesce((
    select sum(hasanat) from public.prayer_logs where user_id = p_user_id
  ), 0) + coalesce((
    select sum(amount) from public.transactions
    where user_id = p_user_id
      and amount > 0
      and type != 'tawbah'
  ), 0);

  s := greatest(0, coalesce((
    select sum(sayyiat) from public.prayer_logs
    where user_id = p_user_id
      and status = 'missed'
      and sayyiat > 0
  ), 0));

  i := (h::numeric / 100.0) - (s::numeric / 50.0);

  perform set_config('app.allow_protected_update', 'true', true);

  update public.profiles
  set total_hasanat = h,
      total_sayyiat_unrepented = s::int,
      iman = i,
      updated_at = now()
  where id = p_user_id;
end;
$$;

-- Re-attach triggers cleanly
create or replace function public.recompute_totals_on_prayer_log()
returns trigger
language plpgsql
as $$
begin
  perform public._recompute_user_totals(coalesce(new.user_id, old.user_id));
  return coalesce(new, old);
end;
$$;

drop trigger if exists on_prayer_log_change on public.prayer_logs;
create trigger on_prayer_log_change
  after insert or update or delete on public.prayer_logs
  for each row execute function public.recompute_totals_on_prayer_log();

create or replace function public.recompute_totals_on_transaction()
returns trigger
language plpgsql
as $$
begin
  perform public._recompute_user_totals(coalesce(new.user_id, old.user_id));
  return coalesce(new, old);
end;
$$;

drop trigger if exists on_transaction_change on public.transactions;
create trigger on_transaction_change
  after insert or update or delete on public.transactions
  for each row execute function public.recompute_totals_on_transaction();

-- 3. Update hasanat_ledger view & get_ledger RPC
--    Includes prayers (mosque/congregation/individual/qada), legacy missed prayers
--    without a transaction row, and all transactions (missed_prayer, tawbah,
--    qiyam, sunnah, dhikr, badge_unlock, bonus).
drop function if exists public.get_ledger(uuid, integer, integer);
drop view if exists public.hasanat_ledger;

create or replace view public.hasanat_ledger as
  select
    pl.id::text || '_hasanat' as id,
    pl.user_id,
    coalesce(pl.recorded_at, pl.date::timestamptz) as event_at,
    pl.date as event_date,
    case
      when pl.status = 'mosque'       then 'prayer_mosque'
      when pl.status = 'congregation' then 'prayer_congregation'
      when pl.status = 'individual'   then 'prayer_individual'
      else 'prayer'
    end as source,
    pl.prayer as ref_key,
    ('صلاة ' || public._prayer_name_ar(pl.prayer))::text as description,
    pl.hasanat::int as amount,
    null::text as note
  from public.prayer_logs pl
  where pl.status in ('mosque', 'congregation', 'individual')
    and pl.hasanat > 0

  union all

  select
    pl.id::text || '_sayyiat' as id,
    pl.user_id,
    coalesce(pl.recorded_at, pl.date::timestamptz) as event_at,
    pl.date as event_date,
    'missed_prayer'::text as source,
    pl.prayer as ref_key,
    ('تفويت صلاة ' || public._prayer_name_ar(pl.prayer))::text as description,
    (-pl.sayyiat)::int as amount,
    null::text as note
  from public.prayer_logs pl
  where pl.status = 'missed'
    and pl.sayyiat > 0
    and not exists (
      select 1 from public.transactions t
      where t.user_id = pl.user_id
        and t.type = 'missed_prayer'
        and t.reference_id = 'missed_' || pl.id
    )

  union all

  select
    t.id::text as id,
    t.user_id,
    t.created_at as event_at,
    t.created_at::date as event_date,
    t.type::text as source,
    t.reference_id as ref_key,
    coalesce(t.description, t.type)::text as description,
    t.amount::int as amount,
    case when t.type = 'tawbah' then 'تم القضاء والتوبة' else null end as note
  from public.transactions t;

create or replace function public.get_ledger(
  p_user_id uuid,
  p_limit   int default 100,
  p_offset  int default 0
)
returns setof public.hasanat_ledger
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.role() is distinct from 'service_role'
     and auth.uid() is distinct from p_user_id then
    raise exception 'Unauthorized';
  end if;

  return query
    select *
    from public.hasanat_ledger
    where user_id = p_user_id
    order by event_at desc
    limit least(greatest(coalesce(p_limit, 100), 1), 200)
    offset greatest(coalesce(p_offset, 0), 0);
end;
$$;

grant execute on function public.get_ledger(uuid, int, int) to authenticated;

-- Exclude tawbah offset entries from weekly leaderboard points as well
create or replace view public.leaderboard_weekly as
  select
    p.id as user_id,
    case when coalesce(p.show_in_leaderboard, true) then p.name else 'عبد من عباد الله' end as display_name,
    p.avatar_url,
    p.current_streak,
    (
      coalesce((
        select sum(hasanat) from public.prayer_logs
        where user_id = p.id
          and date >= current_date - 7
      ), 0)
      +
      coalesce((
        select sum(amount) from public.transactions
        where user_id = p.id
          and amount > 0
          and type != 'tawbah'
          and created_at::date >= current_date - 7
      ), 0)
    )::int as weekly_points
  from public.profiles p
  where coalesce(p.is_locked, false) = false;

-- 4. Update lock_user_for_missed_prayer (internal helper called by record_prayer & sweep)
create or replace function public.lock_user_for_missed_prayer(
  p_user_id uuid,
  p_prayer text,
  p_date date
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_group uuid;
  v_org uuid;
  v_name text;
begin
  perform set_config('app.allow_protected_update', 'true', true);

  update public.profiles
  set is_locked = true,
      locked_at = coalesce(locked_at, now()),
      locked_reason = 'missed_prayer',
      locked_prayer = p_prayer,
      locked_date = p_date,
      updated_at = now()
  where id = p_user_id;

  select p.current_group_id, p.name, g.organization_id
  into v_group, v_name, v_org
  from public.profiles p
  left join public.groups g on g.id = p.current_group_id
  where p.id = p_user_id;

  if not exists (
    select 1 from public.admin_alerts
    where user_id = p_user_id
      and type = 'lock'
      and is_resolved = false
      and (payload->>'prayer') = p_prayer
      and (payload->>'date') = p_date::text
  ) then
    insert into public.admin_alerts
      (user_id, group_id, organization_id, type, severity, title, message, payload)
    values (
      p_user_id,
      v_group,
      v_org,
      'lock',
      'high',
      'توقف رحلة: ' || coalesce(v_name, 'طالب'),
      'فاتت صلاة ' || public._prayer_name_ar(p_prayer) || ' (' || p_date::text || ')',
      jsonb_build_object('prayer', p_prayer, 'date', p_date::text)
    );
  end if;
end;
$$;

revoke all on function public.lock_user_for_missed_prayer(uuid, text, date) from public;
grant execute on function public.lock_user_for_missed_prayer(uuid, text, date) to service_role;

-- 5. Update record_prayer: supports mosque/congregation/individual/qada/missed,
--    applies 200 sayyiat + ledger entry + lock on 'missed'.
create or replace function public.record_prayer(
  p_user_id uuid,
  p_prayer text,
  p_status text,
  p_date date,
  p_adhan timestamptz,
  p_congregation_open timestamptz,
  p_congregation_close timestamptz,
  p_individual_close timestamptz,
  p_qada_close timestamptz,
  p_bonus_multiplier numeric default 1.0
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_now timestamptz := now();
  v_hasanat int := 0;
  v_sayyiat int := 0;
  v_id text;
  v_row public.prayer_logs;
begin
  if auth.role() is distinct from 'service_role'
     and auth.uid() is distinct from p_user_id then
    raise exception 'Unauthorized';
  end if;

  if p_prayer not in ('fajr', 'dhuhr', 'asr', 'maghrib', 'isha') then
    raise exception 'Invalid prayer: %', p_prayer;
  end if;

  if p_status not in ('mosque', 'congregation', 'individual', 'qada', 'missed') then
    raise exception 'Invalid status: %', p_status;
  end if;

  -- Date sanity guard (allow timezone offset across UTC day boundary)
  if p_date < current_date - 2 or p_date > current_date + 1 then
    raise exception 'Invalid date: %', p_date;
  end if;

  -- Reward / penalty computation
  if p_status = 'mosque' then
    v_hasanat := 50;
    v_sayyiat := 0;
  elsif p_status = 'congregation' then
    v_hasanat := 27;
    v_sayyiat := 0;
  elsif p_status = 'individual' then
    v_hasanat := 1;
    v_sayyiat := 0;
  elsif p_status = 'qada' then
    v_hasanat := 0;
    v_sayyiat := 0;
  else
    -- missed: 200 sayyiat penalty
    v_hasanat := 0;
    v_sayyiat := 200;
  end if;

  perform set_config('app.allow_protected_update', 'true', true);

  v_id := p_user_id::text || '_' || to_char(p_date, 'YYYYMMDD') || '_' || p_prayer;

  insert into public.prayer_logs
    (id, user_id, date, prayer, status, hasanat, sayyiat, recorded_at)
  values
    (v_id, p_user_id, p_date, p_prayer, p_status, v_hasanat, v_sayyiat, v_now)
  on conflict (user_id, date, prayer) do update
    set status = excluded.status,
        hasanat = excluded.hasanat,
        sayyiat = excluded.sayyiat,
        recorded_at = excluded.recorded_at
  returning * into v_row;

  if p_status = 'missed' then
    -- Record ledger entry (idempotent per missed prayer log)
    insert into public.transactions
      (user_id, type, amount, reference_id, description)
    values (
      p_user_id,
      'missed_prayer',
      -200,
      'missed_' || v_id,
      'تفويت صلاة ' || public._prayer_name_ar(p_prayer) || ' (' || p_date::text || ')'
    )
    on conflict (user_id, reference_id) where reference_id is not null do nothing;

    -- Lock user until Qada & Tawbah are completed
    perform public.lock_user_for_missed_prayer(p_user_id, p_prayer, p_date);
  end if;

  return jsonb_build_object(
    'id', v_row.id,
    'prayer', v_row.prayer,
    'status', v_row.status,
    'hasanat', v_row.hasanat,
    'sayyiat', v_row.sayyiat,
    'recorded_at', v_row.recorded_at
  );
end;
$$;

grant execute on function public.record_prayer(
  uuid, text, text, date,
  timestamptz, timestamptz, timestamptz, timestamptz, timestamptz,
  numeric
) to authenticated;

-- 6. Update sweep_missed_prayers_for_user:
--    Marks expired unrecorded/pending prayers as 'missed' with sayyiat = 200,
--    writes ledger entry, updates total_sayyiat_unrepented, and locks user.
create or replace function public.sweep_missed_prayers_for_user(
  p_user_id uuid
)
returns int
language plpgsql
security definer
set search_path = public
as $$
declare
  v_account_date date;
  v_tz text;
  v_local_now timestamp;
  v_local_today date;
  v_cutoff_date date;
  d date;
  p text;
  v_id text;
  v_row_count int;
  affected int := 0;
  v_exists boolean;
  v_most_recent_missed_date date;
  v_most_recent_missed_prayer text;
begin
  if auth.role() is distinct from 'service_role'
     and auth.uid() is distinct from p_user_id then
    raise exception 'Unauthorized';
  end if;

  perform set_config('app.allow_protected_update', 'true', true);

  select
    coalesce(timezone, 'Africa/Cairo'),
    coalesce(created_at::date, current_date)
  into v_tz, v_account_date
  from public.profiles
  where id = p_user_id;

  if v_account_date is null then
    return 0;
  end if;

  begin
    v_local_now := now() at time zone v_tz;
  exception when others then
    v_local_now := now() at time zone 'Africa/Cairo';
  end;

  v_local_today := v_local_now::date;
  -- Before 06:00 local time, yesterday's prayer day may still be open until Fajr.
  if v_local_now::time < time '06:00:00' then
    v_cutoff_date := v_local_today - 2;
  else
    v_cutoff_date := v_local_today - 1;
  end if;

  d := greatest(v_account_date, v_local_today - 90);

  while d <= v_cutoff_date loop
    foreach p in array array['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'] loop
      v_id := p_user_id::text || '_' || to_char(d, 'YYYYMMDD') || '_' || p;

      select exists(
        select 1 from public.prayer_logs
        where user_id = p_user_id and date = d and prayer = p
      ) into v_exists;

      if not v_exists then
        insert into public.prayer_logs
          (id, user_id, date, prayer, status, hasanat, sayyiat, recorded_at)
        values
          (v_id, p_user_id, d, p, 'missed', 0, 200, now())
        on conflict (user_id, date, prayer) do nothing;

        get diagnostics v_row_count = row_count;
        if v_row_count > 0 then
          affected := affected + v_row_count;
          insert into public.transactions
            (user_id, type, amount, reference_id, description)
          values (
            p_user_id,
            'missed_prayer',
            -200,
            'missed_' || v_id,
            'تفويت صلاة ' || public._prayer_name_ar(p) || ' (' || d::text || ')'
          )
          on conflict (user_id, reference_id) where reference_id is not null do nothing;
        end if;
      else
        update public.prayer_logs
        set status = 'missed',
            hasanat = 0,
            sayyiat = 200,
            recorded_at = now()
        where user_id = p_user_id
          and date = d
          and prayer = p
          and status = 'pending';

        get diagnostics v_row_count = row_count;
        if v_row_count > 0 then
          affected := affected + v_row_count;
          insert into public.transactions
            (user_id, type, amount, reference_id, description)
          values (
            p_user_id,
            'missed_prayer',
            -200,
            'missed_' || v_id,
            'تفويت صلاة ' || public._prayer_name_ar(p) || ' (' || d::text || ')'
          )
          on conflict (user_id, reference_id) where reference_id is not null do nothing;
        end if;
      end if;
    end loop;
    d := d + 1;
  end loop;

  -- Lock user if any unrepented missed prayer exists
  select date, prayer
  into v_most_recent_missed_date, v_most_recent_missed_prayer
  from public.prayer_logs
  where user_id = p_user_id
    and status = 'missed'
    and sayyiat > 0
  order by date desc, recorded_at desc
  limit 1;

  if v_most_recent_missed_date is not null then
    perform public.lock_user_for_missed_prayer(
      p_user_id,
      v_most_recent_missed_prayer,
      v_most_recent_missed_date
    );
  end if;

  return affected;
end;
$$;

grant execute on function public.sweep_missed_prayers_for_user(uuid) to authenticated;

-- 7. RPC: get_unrepented_missed_prayers(p_user_id uuid)
drop function if exists public.get_unrepented_missed_prayers(uuid);

create or replace function public.get_unrepented_missed_prayers(
  p_user_id uuid
)
returns setof public.prayer_logs
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.role() is distinct from 'service_role'
     and auth.uid() is distinct from p_user_id then
    raise exception 'Unauthorized';
  end if;

  return query
    select *
    from public.prayer_logs
    where user_id = p_user_id
      and status = 'missed'
      and sayyiat > 0
    order by
      date desc,
      case prayer
        when 'isha'    then 5
        when 'maghrib' then 4
        when 'asr'     then 3
        when 'dhuhr'   then 2
        when 'fajr'    then 1
        else 0
      end desc;
end;
$$;

grant execute on function public.get_unrepented_missed_prayers(uuid) to authenticated;

-- 8. RPC: complete_qada_and_unlock(p_user_id uuid, p_prayer_log_ids text[] default null)
drop function if exists public.complete_qada_and_unlock(uuid, text[]);

create or replace function public.complete_qada_and_unlock(
  p_user_id        uuid,
  p_prayer_log_ids text[] default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_qada_count int := 0;
  v_sayyiat_cleared int := 0;
  v_updated_ids text[] := array[]::text[];
  v_remaining_sayyiat int := 0;
begin
  if auth.role() is distinct from 'service_role'
     and auth.uid() is distinct from p_user_id then
    raise exception 'Unauthorized';
  end if;

  perform set_config('app.allow_protected_update', 'true', true);

  with updated as (
    update public.prayer_logs
    set status = 'qada',
        sayyiat = 0,
        hasanat = 0,
        recorded_at = now()
    where user_id = p_user_id
      and status = 'missed'
      and sayyiat > 0
      and (
        p_prayer_log_ids is null
        or cardinality(p_prayer_log_ids) = 0
        or id = any(p_prayer_log_ids)
      )
    returning id
  )
  select count(*)::int, coalesce(array_agg(id), array[]::text[])
  into v_qada_count, v_updated_ids
  from updated;

  v_sayyiat_cleared := v_qada_count * 200;

  -- Insert a 'tawbah' ledger entry describing the Qada & repentance
  if v_qada_count > 0 then
    insert into public.transactions
      (user_id, type, amount, reference_id, description)
    values (
      p_user_id,
      'tawbah',
      v_sayyiat_cleared,
      'tawbah_' || p_user_id::text || '_' || extract(epoch from clock_timestamp())::bigint::text || '_' || substr(md5(random()::text), 1, 6),
      'قضاء وتوبة عن ' || v_qada_count || ' ' ||
        case
          when v_qada_count = 1 then 'صلاة فائتة'
          when v_qada_count = 2 then 'صلاتين فائتتين'
          else 'صلوات فائتة'
        end ||
        ' (محو ' || v_sayyiat_cleared || ' سيئة)'
    );
  end if;

  -- Recompute remaining unrepented sayyiat (clamped >= 0) & unlock profile
  -- Note: updating prayer_logs already triggers _recompute_user_totals, so
  -- v_remaining_sayyiat reflects the exact balance after clearing 200 * count.
  select greatest(0, coalesce(sum(sayyiat), 0))::int
  into v_remaining_sayyiat
  from public.prayer_logs
  where user_id = p_user_id
    and status = 'missed'
    and sayyiat > 0;

  update public.profiles
  set total_sayyiat_unrepented = v_remaining_sayyiat,
      iman = (coalesce(total_hasanat, 0)::numeric / 100.0) - (v_remaining_sayyiat::numeric / 50.0),
      is_locked = false,
      locked_at = null,
      locked_reason = null,
      locked_prayer = null,
      locked_date = null,
      updated_at = now()
  where id = p_user_id;

  return jsonb_build_object(
    'unlocked', true,
    'qada_count', v_qada_count,
    'sayyiat_cleared', v_sayyiat_cleared,
    'updated_ids', to_jsonb(v_updated_ids)
  );
end;
$$;

grant execute on function public.complete_qada_and_unlock(uuid, text[]) to authenticated;

-- ============================================================
-- PART C: TWO FOCUSED STREAKS (ALL 5 PRAYERS + FAJR)
-- ============================================================

create or replace function public._calc_longest_streak(p_dates date[])
returns int
language plpgsql
immutable
as $$
declare
  v_sorted date[];
  v_len int;
  v_i int;
  v_run int := 0;
  v_best int := 0;
  v_prev date;
begin
  if p_dates is null or array_length(p_dates, 1) is null then
    return 0;
  end if;

  select array_agg(distinct d order by d asc)
  into v_sorted
  from unnest(p_dates) as d;

  v_len := coalesce(array_length(v_sorted, 1), 0);
  if v_len = 0 then
    return 0;
  end if;

  for v_i in 1..v_len loop
    if v_prev is not null and v_sorted[v_i] = v_prev + 1 then
      v_run := v_run + 1;
    else
      v_run := 1;
    end if;
    if v_run > v_best then
      v_best := v_run;
    end if;
    v_prev := v_sorted[v_i];
  end loop;

  return v_best;
end;
$$;

-- Upgrade recompute_streak to compute ONLY the 2 focused streaks:
--   1) all_five_streak (consecutive days completing all 5 daily prayers on time)
--   2) fajr_streak     (consecutive days praying Fajr on time: mosque/congregation/individual)
-- Removes streak_protections dependency completely.
create or replace function public.recompute_streak(p_user_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_today date := current_date;
  v_all_five_dates date[];
  v_fajr_dates date[];
  v_all_five_current int := 0;
  v_all_five_longest int := 0;
  v_fajr_current int := 0;
  v_fajr_longest int := 0;
  v_stored_longest int := 0;
  v_last_active date;
begin
  if auth.role() is distinct from 'service_role'
     and auth.uid() is distinct from p_user_id then
    raise exception 'Unauthorized';
  end if;

  -- Days with all 5 daily prayers recorded on time (mosque / congregation / individual)
  select array_agg(d order by d desc)
  into v_all_five_dates
  from (
    select pl.date as d
    from public.prayer_logs pl
    where pl.user_id = p_user_id
      and pl.status in ('mosque', 'congregation', 'individual')
    group by pl.date
    having count(distinct pl.prayer) = 5
  ) full_days;

  -- Days with Fajr prayed on time (mosque / congregation / individual)
  select array_agg(distinct pl.date order by pl.date desc)
  into v_fajr_dates
  from public.prayer_logs pl
  where pl.user_id = p_user_id
    and pl.prayer = 'fajr'
    and pl.status in ('mosque', 'congregation', 'individual');

  v_all_five_current := public._calc_consecutive_streak(v_all_five_dates, v_today);
  v_all_five_longest := public._calc_longest_streak(v_all_five_dates);
  v_fajr_current := public._calc_consecutive_streak(v_fajr_dates, v_today);
  v_fajr_longest := public._calc_longest_streak(v_fajr_dates);

  select coalesce(longest_streak, 0)
  into v_stored_longest
  from public.profiles
  where id = p_user_id;

  v_all_five_longest := greatest(coalesce(v_stored_longest, 0), v_all_five_longest, v_all_five_current);

  if v_all_five_dates is not null and array_length(v_all_five_dates, 1) > 0 then
    v_last_active := v_all_five_dates[1];
  end if;

  perform set_config('app.allow_protected_update', 'true', true);

  update public.profiles
  set current_streak = v_all_five_current,
      longest_streak = v_all_five_longest,
      last_active_date = coalesce(v_last_active, last_active_date),
      updated_at = now()
  where id = p_user_id;

  return jsonb_build_object(
    'streak', v_all_five_current,
    'longest', v_all_five_longest,
    'all_five_streak', v_all_five_current,
    'all_five_longest', v_all_five_longest,
    'fajr_streak', v_fajr_current,
    'fajr_longest', v_fajr_longest
  );
end;
$$;

grant execute on function public.recompute_streak(uuid) to authenticated;
