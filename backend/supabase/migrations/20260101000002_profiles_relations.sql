-- Profiles, settings, follows, blocks, mutes
create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  username citext not null unique
    check (username ~ '^[a-z0-9_.]{3,30}$'),
  display_name text check (char_length(display_name) <= 60),
  bio text check (char_length(bio) <= 300),
  avatar_url text,
  cover_url text,
  website text check (char_length(website) <= 200),
  location_name text check (char_length(location_name) <= 80),
  is_private boolean not null default false,
  is_verified boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);
create trigger profiles_updated before update on public.profiles
  for each row execute function public.set_updated_at();

-- Users may not self-verify or resurrect deleted accounts.
create or replace function public.protect_profile_fields()
returns trigger language plpgsql as $$
begin
  if coalesce(auth.role(), '') <> 'service_role' then
    if new.is_verified is distinct from old.is_verified
       or new.deleted_at is distinct from old.deleted_at then
      raise exception 'protected column';
    end if;
  end if;
  return new;
end $$;
create trigger profiles_protect before update on public.profiles
  for each row execute function public.protect_profile_fields();

create table public.user_settings (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  language text not null default 'en',
  theme text not null default 'system' check (theme in ('system','light','dark')),
  autoplay text not null default 'wifi' check (autoplay in ('always','wifi','never')),
  quiet_hours_start time,
  quiet_hours_end time,
  updated_at timestamptz not null default now()
);
create trigger user_settings_updated before update on public.user_settings
  for each row execute function public.set_updated_at();

-- Create profile + settings automatically for every new auth user.
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
declare base text; candidate text; n int := 0;
begin
  base := lower(regexp_replace(split_part(coalesce(new.email, 'user'), '@', 1), '[^a-z0-9_.]', '', 'gi'));
  if char_length(base) < 3 then base := 'user' || base; end if;
  base := left(base, 24);
  candidate := base;
  while exists (select 1 from public.profiles where username = candidate) loop
    n := n + 1;
    candidate := base || n::text;
  end loop;
  insert into public.profiles (id, username, display_name)
    values (new.id, candidate, split_part(coalesce(new.email, candidate), '@', 1));
  insert into public.user_settings (user_id) values (new.id);
  return new;
end $$;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

create table public.follows (
  follower_id uuid not null references public.profiles(id) on delete cascade,
  followee_id uuid not null references public.profiles(id) on delete cascade,
  status text not null default 'accepted' check (status in ('pending','accepted')),
  created_at timestamptz not null default now(),
  primary key (follower_id, followee_id),
  check (follower_id <> followee_id)
);
create index follows_followee_idx on public.follows (followee_id, status);

create table public.blocks (
  blocker_id uuid not null references public.profiles(id) on delete cascade,
  blocked_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  check (blocker_id <> blocked_id)
);
create index blocks_blocked_idx on public.blocks (blocked_id);

create table public.mutes (
  muter_id uuid not null references public.profiles(id) on delete cascade,
  muted_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (muter_id, muted_id),
  check (muter_id <> muted_id)
);

-- Helpers (security definer so policies can read blocks/follows of others)
create or replace function public.is_blocked_between(a uuid, b uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.blocks
    where (blocker_id = a and blocked_id = b) or (blocker_id = b and blocked_id = a));
$$;

create or replace function public.is_follower(viewer uuid, author uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.follows
    where follower_id = viewer and followee_id = author and status = 'accepted');
$$;

-- Admin role table lives here so policies below can reference it.
create type public.admin_role as enum ('OWNER','SUPER_ADMIN','MODERATOR','SUPPORT','ANALYST');
create table public.admin_roles (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  role public.admin_role not null,
  granted_by uuid references public.profiles(id),
  created_at timestamptz not null default now()
);

create or replace function public.admin_role_of(uid uuid)
returns public.admin_role language sql stable security definer set search_path = public as $$
  select role from public.admin_roles where user_id = uid;
$$;

create or replace function public.is_staff()
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.admin_roles where user_id = auth.uid());
$$;

-- RLS
alter table public.profiles enable row level security;
alter table public.user_settings enable row level security;
alter table public.follows enable row level security;
alter table public.blocks enable row level security;
alter table public.mutes enable row level security;
alter table public.admin_roles enable row level security;

-- Profiles are discoverable (needed for search/follow) unless blocked or deleted;
-- private accounts still expose the header, but post visibility is enforced separately.
create policy profiles_select on public.profiles for select to authenticated
  using (deleted_at is null and (id = auth.uid() or not public.is_blocked_between(auth.uid(), id)));
create policy profiles_update_own on public.profiles for update to authenticated
  using (id = auth.uid()) with check (id = auth.uid());

create policy settings_all_own on public.user_settings for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

create policy follows_select on public.follows for select to authenticated
  using (follower_id = auth.uid() or followee_id = auth.uid());
create policy follows_insert on public.follows for insert to authenticated
  with check (follower_id = auth.uid() and not public.is_blocked_between(follower_id, followee_id));
create policy follows_delete on public.follows for delete to authenticated
  using (follower_id = auth.uid() or followee_id = auth.uid());
-- Accepting a pending request (followee updates status)
create policy follows_accept on public.follows for update to authenticated
  using (followee_id = auth.uid()) with check (followee_id = auth.uid());

create policy blocks_own on public.blocks for all to authenticated
  using (blocker_id = auth.uid()) with check (blocker_id = auth.uid());
create policy mutes_own on public.mutes for all to authenticated
  using (muter_id = auth.uid()) with check (muter_id = auth.uid());

-- admin_roles: staff may read; writes only via service role / Edge Functions (no write policy).
create policy admin_roles_read on public.admin_roles for select to authenticated
  using (public.is_staff());

-- New follows to private accounts start as pending (cannot be chosen by the client).
create or replace function public.follow_status_default()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' then
    new.status := case when exists (
      select 1 from public.profiles where id = new.followee_id and is_private)
      then 'pending' else 'accepted' end;
  elsif new.follower_id <> old.follower_id or new.followee_id <> old.followee_id then
    raise exception 'immutable';
  end if;
  return new;
end $$;
create trigger follows_status before insert or update on public.follows
  for each row execute function public.follow_status_default();
