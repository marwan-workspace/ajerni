begin;
do $$
begin
 if has_function_privilege('authenticated','public.ajerni_reserve_copilot_call(uuid)','EXECUTE')
 or has_function_privilege('anon','public.ajerni_reserve_copilot_call(uuid)','EXECUTE')
 or has_table_privilege('authenticated','ajerni_internal.copilot_budgets','SELECT')
 then raise exception 'client access to private limits'; end if;
end $$;
set local role service_role;
do $$
declare actor uuid := gen_random_uuid();
begin
 for i in 1..12 loop
 if not public.ajerni_reserve_copilot_call(actor) then raise exception 'early denial'; end if;
 end loop;
 if public.ajerni_reserve_copilot_call(actor) then raise exception 'actor quota missing'; end if;
 for i in 1..88 loop
 if not public.ajerni_reserve_copilot_call(gen_random_uuid()) then raise exception 'shared quota counted rejected attempts'; end if;
 end loop;
 if public.ajerni_reserve_copilot_call(gen_random_uuid()) then raise exception 'no global limit'; end if;
end $$;
rollback;
