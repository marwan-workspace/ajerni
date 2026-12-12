begin;
do $$
begin
  if has_function_privilege('anon','public.ajerni_market_snapshot()', 'EXECUTE')
     or has_function_privilege('authenticated','public.ajerni_market_snapshot()', 'EXECUTE')
     or has_table_privilege('authenticated','ajerni_internal.market_snapshots','SELECT')
     or has_table_privilege('service_role','ajerni_internal.market_snapshots','INSERT')
     or not has_function_privilege('service_role','public.ajerni_market_snapshot()', 'EXECUTE')
  then raise exception 'market permissions'; end if;
end $$;
insert into ajerni_internal.market_snapshots (revision,document,active)
values (repeat('a',64),'{"schema":1,"models":{}}',true);
do $$
begin
  begin
    insert into ajerni_internal.market_snapshots (revision,document,active)
    values (repeat('b',64),'{"schema":1,"models":{}}',true);
    raise exception 'multiple active market snapshots';
  exception when unique_violation then null;
  end;
end $$;
set local role service_role;
do $$
begin
  if public.ajerni_market_snapshot()->>'revision' is distinct from repeat('a',64)
    then raise exception 'market evidence unavailable'; end if;
end $$;
rollback;
