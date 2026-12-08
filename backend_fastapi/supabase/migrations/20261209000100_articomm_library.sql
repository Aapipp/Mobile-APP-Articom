begin;

create table public.articomm_library (
  clerk_user_id text not null check (length(clerk_user_id) > 0),
  id uuid not null default gen_random_uuid(),
  analyzed_at timestamptz not null default now(),
  metadata jsonb not null check (jsonb_typeof(metadata) = 'object'),
  resume jsonb not null check (jsonb_typeof(resume) = 'object'),
  classification jsonb not null check (jsonb_typeof(classification) = 'object'),
  recommendations jsonb check (jsonb_typeof(recommendations) = 'object'),
  is_bookmarked boolean not null default false,
  cross_reference_enabled boolean not null default true,
  processing_time_sec double precision not null default 0 check (processing_time_sec >= 0),
  primary key (clerk_user_id, id)
);

create index articomm_library_recent
  on public.articomm_library (clerk_user_id, analyzed_at desc, id desc);

alter table public.articomm_library enable row level security;
alter table public.articomm_library force row level security;
revoke all on public.articomm_library from public, anon, authenticated;
grant select, insert, delete on public.articomm_library to authenticated;
grant update (is_bookmarked, recommendations) on public.articomm_library to authenticated;

create policy library_select on public.articomm_library for select to authenticated
  using ((select auth.jwt()->>'sub') = clerk_user_id);
create policy library_insert on public.articomm_library for insert to authenticated
  with check ((select auth.jwt()->>'sub') = clerk_user_id);
create policy library_update on public.articomm_library for update to authenticated
  using ((select auth.jwt()->>'sub') = clerk_user_id)
  with check ((select auth.jwt()->>'sub') = clerk_user_id);
create policy library_delete on public.articomm_library for delete to authenticated
  using ((select auth.jwt()->>'sub') = clerk_user_id);

notify pgrst, 'reload schema';
commit;
