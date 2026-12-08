-- Run against the migrated project. Fixtures are rolled back.
begin;
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"articomm_rls_probe_a","role":"authenticated"}', true);

insert into public.articomm_library (id, clerk_user_id, metadata, resume, classification)
values ('c15cb454-ea75-41d4-b6fd-e9129df9e949', 'articomm_rls_probe_a', '{}', '{}', '{}');

select set_config('request.jwt.claims', '{"sub":"articomm_rls_probe_b","role":"authenticated"}', true);
do $$
begin
  if exists (select 1 from public.articomm_library where clerk_user_id = 'articomm_rls_probe_a') then
    raise exception 'Other account can read owner rows';
  end if;
  update public.articomm_library set is_bookmarked = true where clerk_user_id = 'articomm_rls_probe_a';
  if found then raise exception 'Other account can update owner rows'; end if;
  delete from public.articomm_library where clerk_user_id = 'articomm_rls_probe_a';
  if found then raise exception 'Other account can delete owner rows'; end if;
  begin
    insert into public.articomm_library (clerk_user_id, metadata, resume, classification)
    values ('articomm_rls_probe_a', '{}', '{}', '{}');
    raise exception 'Other account can insert owner rows';
  exception when insufficient_privilege then
    null;
  end;
end $$;

select set_config('request.jwt.claims', '{"sub":"articomm_rls_probe_a","role":"authenticated"}', true);
do $$
begin
  if not exists (select 1 from public.articomm_library
                 where id = 'c15cb454-ea75-41d4-b6fd-e9129df9e949' and not is_bookmarked) then
    raise exception 'Owner row missing or changed after cross-account attempts';
  end if;
  update public.articomm_library set is_bookmarked = true
  where id = 'c15cb454-ea75-41d4-b6fd-e9129df9e949';
  if not found then raise exception 'Owner cannot update'; end if;
  delete from public.articomm_library where id = 'c15cb454-ea75-41d4-b6fd-e9129df9e949';
  if not found then raise exception 'Owner cannot delete'; end if;
end $$;

reset role;
set local role anon;
do $$
begin
  if has_table_privilege(current_user, 'public.articomm_library', 'SELECT')
    or has_table_privilege(current_user, 'public.articomm_library', 'INSERT')
    or has_table_privilege(current_user, 'public.articomm_library', 'UPDATE')
    or has_table_privilege(current_user, 'public.articomm_library', 'DELETE') then
    raise exception 'Anonymous role has Library access';
  end if;
end $$;
rollback;
