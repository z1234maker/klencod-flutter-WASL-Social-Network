create type public.report_target as enum ('profile','post','comment','story','reel','message','live');
create type public.report_status as enum ('open','in_review','actioned','dismissed');

create table public.reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references public.profiles(id) on delete cascade,
  target_type public.report_target not null,
  target_id uuid not null,
  reason text not null check (char_length(reason) <= 100),
  details text check (char_length(details) <= 2000),
  status public.report_status not null default 'open',
  created_at timestamptz not null default now(),
  unique (reporter_id, target_type, target_id)
);
create index reports_status_idx on public.reports (status, created_at);

create table public.moderation_actions (
  id uuid primary key default gen_random_uuid(),
  report_id uuid references public.reports(id) on delete set null,
  moderator_id uuid not null references public.profiles(id),
  action text not null check (action in ('dismiss','remove_content','warn','suspend','ban','restore')),
  target_type public.report_target not null,
  target_id uuid not null,
  note text,
  created_at timestamptz not null default now()
);

create table public.admin_audit_logs (
  id bigint generated always as identity primary key,
  actor_id uuid references public.profiles(id),
  action text not null,
  target_type text,
  target_id text,
  metadata jsonb not null default '{}',
  created_at timestamptz not null default now()
);

-- Append-only: block UPDATE/DELETE/TRUNCATE for everyone, including staff.
create or replace function public.audit_immutable()
returns trigger language plpgsql as $$
begin
  raise exception 'audit log is append-only';
end $$;
create trigger audit_no_update before update or delete on public.admin_audit_logs
  for each row execute function public.audit_immutable();
create trigger audit_no_truncate before truncate on public.admin_audit_logs
  for each statement execute function public.audit_immutable();

alter table public.reports enable row level security;
alter table public.moderation_actions enable row level security;
alter table public.admin_audit_logs enable row level security;

create policy reports_insert on public.reports for insert to authenticated
  with check (reporter_id = auth.uid());
create policy reports_select_own on public.reports for select to authenticated
  using (reporter_id = auth.uid());
create policy reports_select_staff on public.reports for select to authenticated
  using (public.admin_role_of(auth.uid()) in ('OWNER','SUPER_ADMIN','MODERATOR','SUPPORT'));
create policy reports_update_staff on public.reports for update to authenticated
  using (public.admin_role_of(auth.uid()) in ('OWNER','SUPER_ADMIN','MODERATOR'))
  with check (public.admin_role_of(auth.uid()) in ('OWNER','SUPER_ADMIN','MODERATOR'));

create policy mod_actions_select on public.moderation_actions for select to authenticated
  using (public.admin_role_of(auth.uid()) in ('OWNER','SUPER_ADMIN','MODERATOR'));
create policy mod_actions_insert on public.moderation_actions for insert to authenticated
  with check (moderator_id = auth.uid()
    and public.admin_role_of(auth.uid()) in ('OWNER','SUPER_ADMIN','MODERATOR'));

create policy audit_select on public.admin_audit_logs for select to authenticated
  using (public.admin_role_of(auth.uid()) in ('OWNER','SUPER_ADMIN'));
-- No insert policy: audit rows are written by Edge Functions with the service role.
