create type public.post_visibility as enum ('public','followers','private');
create type public.media_type as enum ('image','video');

create table public.posts (
  id uuid primary key default gen_random_uuid(),
  author_id uuid not null references public.profiles(id) on delete cascade,
  body text check (char_length(body) <= 5000),
  visibility public.post_visibility not null default 'public',
  comments_enabled boolean not null default true,
  location_name text check (char_length(location_name) <= 80),
  is_draft boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);
create index posts_author_created_idx on public.posts (author_id, created_at desc, id desc) where deleted_at is null;
create index posts_feed_idx on public.posts (created_at desc, id desc) where deleted_at is null and not is_draft;
create trigger posts_updated before update on public.posts
  for each row execute function public.set_updated_at();

create table public.post_media (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references public.posts(id) on delete cascade,
  media_type public.media_type not null,
  storage_path text not null,
  position smallint not null default 0 check (position between 0 and 19),
  alt_text text check (char_length(alt_text) <= 500),
  width int, height int, duration_ms int,
  unique (post_id, position)
);

create table public.hashtags (
  id uuid primary key default gen_random_uuid(),
  tag citext not null unique check (tag ~ '^[[:alnum:]_]{1,60}$')
);
create table public.post_hashtags (
  post_id uuid not null references public.posts(id) on delete cascade,
  hashtag_id uuid not null references public.hashtags(id) on delete cascade,
  primary key (post_id, hashtag_id)
);
create index post_hashtags_tag_idx on public.post_hashtags (hashtag_id);

create table public.likes (
  user_id uuid not null references public.profiles(id) on delete cascade,
  post_id uuid not null references public.posts(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, post_id)
);
create index likes_post_idx on public.likes (post_id);

create table public.comments (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references public.posts(id) on delete cascade,
  author_id uuid not null references public.profiles(id) on delete cascade,
  parent_id uuid references public.comments(id) on delete cascade,
  body text not null check (char_length(body) between 1 and 2000),
  created_at timestamptz not null default now(),
  deleted_at timestamptz
);
create index comments_post_idx on public.comments (post_id, created_at, id) where deleted_at is null;

create table public.saves (
  user_id uuid not null references public.profiles(id) on delete cascade,
  post_id uuid not null references public.posts(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, post_id)
);

-- Visibility rule used by every policy that touches a post.
create or replace function public.can_view_post(pid uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1
    from public.posts p
    join public.profiles pr on pr.id = p.author_id
    where p.id = pid
      and p.deleted_at is null
      and pr.deleted_at is null
      and (
        p.author_id = auth.uid()
        or (
          not p.is_draft
          and not public.is_blocked_between(auth.uid(), p.author_id)
          and (
            (p.visibility = 'public'
              and (not pr.is_private or public.is_follower(auth.uid(), p.author_id)))
            or (p.visibility = 'followers'
              and public.is_follower(auth.uid(), p.author_id))
          )
        )
      )
  );
$$;

alter table public.posts enable row level security;
alter table public.post_media enable row level security;
alter table public.hashtags enable row level security;
alter table public.post_hashtags enable row level security;
alter table public.likes enable row level security;
alter table public.comments enable row level security;
alter table public.saves enable row level security;

create policy posts_select on public.posts for select to authenticated
  using (public.can_view_post(id));
create policy posts_insert on public.posts for insert to authenticated
  with check (author_id = auth.uid());
create policy posts_update on public.posts for update to authenticated
  using (author_id = auth.uid()) with check (author_id = auth.uid());
create policy posts_delete on public.posts for delete to authenticated
  using (author_id = auth.uid());

create policy post_media_select on public.post_media for select to authenticated
  using (public.can_view_post(post_id));
create policy post_media_write on public.post_media for all to authenticated
  using (exists (select 1 from public.posts p where p.id = post_id and p.author_id = auth.uid()))
  with check (exists (select 1 from public.posts p where p.id = post_id and p.author_id = auth.uid()));

create policy hashtags_read on public.hashtags for select to authenticated using (true);
-- hashtag creation goes through an Edge Function / service role (Phase 4).
create policy post_hashtags_select on public.post_hashtags for select to authenticated
  using (public.can_view_post(post_id));
create policy post_hashtags_write on public.post_hashtags for all to authenticated
  using (exists (select 1 from public.posts p where p.id = post_id and p.author_id = auth.uid()))
  with check (exists (select 1 from public.posts p where p.id = post_id and p.author_id = auth.uid()));

create policy likes_select on public.likes for select to authenticated
  using (public.can_view_post(post_id));
create policy likes_insert on public.likes for insert to authenticated
  with check (user_id = auth.uid() and public.can_view_post(post_id));
create policy likes_delete on public.likes for delete to authenticated
  using (user_id = auth.uid());

create policy comments_select on public.comments for select to authenticated
  using (deleted_at is null and public.can_view_post(post_id)
         and not public.is_blocked_between(auth.uid(), author_id));
create policy comments_insert on public.comments for insert to authenticated
  with check (
    author_id = auth.uid()
    and public.can_view_post(post_id)
    and exists (select 1 from public.posts p where p.id = post_id and p.comments_enabled));
create policy comments_update on public.comments for update to authenticated
  using (author_id = auth.uid()) with check (author_id = auth.uid());
create policy comments_delete on public.comments for delete to authenticated
  using (author_id = auth.uid()
         or exists (select 1 from public.posts p where p.id = post_id and p.author_id = auth.uid()));

create policy saves_own on public.saves for all to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid() and public.can_view_post(post_id));
