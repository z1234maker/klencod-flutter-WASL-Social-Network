-- Manual RLS smoke test. Run against a LOCAL Supabase (`supabase start`) via
-- `psql "$LOCAL_DB_URL" -f backend/supabase/tests_rls.sql`. Raises on failure.
begin;
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1','a@test.dev'),
  ('00000000-0000-0000-0000-0000000000b2','b@test.dev');
insert into public.posts (id, author_id, body, visibility) values
  ('00000000-0000-0000-0000-00000000f001','00000000-0000-0000-0000-0000000000a1','followers only','followers');

set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000000b2', true);
select set_config('request.jwt.claim.role','authenticated', true);
do $$ begin
  if exists (select 1 from public.posts) then raise exception 'FAIL: non-follower saw followers-only post'; end if;
end $$;
reset role;
insert into public.follows (follower_id, followee_id) values
  ('00000000-0000-0000-0000-0000000000b2','00000000-0000-0000-0000-0000000000a1');
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000000b2', true);
do $$ begin
  if not exists (select 1 from public.posts) then raise exception 'FAIL: follower cannot see post'; end if;
end $$;
rollback;
