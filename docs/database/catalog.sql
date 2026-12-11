-- Read catalogue metadata only. No tenant rows, secret values or document bytes.
begin transaction isolation level repeatable read read only;
set local search_path = pg_catalog;
with tables as (
  select c.oid, c.relname as name, n.nspname as schema, c.relrowsecurity as rls,
         c.relforcerowsecurity as forced
  from pg_class c join pg_namespace n on n.oid = c.relnamespace
  where c.relkind in ('r','p') and n.nspname in ('public','ajerni_internal')
), fields as (
  select t.name, a.attnum, a.attname as field, format_type(a.atttypid,a.atttypmod) as type,
         a.attnotnull as required, pg_get_expr(d.adbin,d.adrelid) as default_sql,
         a.attidentity as identity_kind, a.attgenerated as generated_kind
  from tables t join pg_attribute a on a.attrelid=t.oid
  left join pg_attrdef d on (d.adrelid,d.adnum)=(a.attrelid,a.attnum)
  where a.attnum>0 and not a.attisdropped
), constraints as (
  select t.name, c.conname as label, c.contype as kind,
         pg_get_constraintdef(c.oid,true) as definition, p.relname as parent,
         ns.nspname as parent_schema,
         array(select a.attname from unnest(c.conkey) with ordinality k(num,i)
               join pg_attribute a on a.attrelid=t.oid and a.attnum=k.num order by k.i) as cols
  from tables t join pg_constraint c on c.conrelid=t.oid
  left join pg_class p on p.oid=c.confrelid
  left join pg_namespace ns on ns.oid=p.relnamespace
), grants as (
  select t.name, r.role, x.op,
         has_schema_privilege(r.role,t.schema,'USAGE') as schema_usage,
         has_table_privilege(r.role,t.oid,x.op) as full_table,
         array(select f.field from fields f where f.name=t.name and
          case when x.op='DELETE' then false else has_column_privilege(r.role,t.oid,f.attnum,x.op) end order by f.attnum) as cols
  from tables t cross join (values('anon'),('authenticated'),('service_role')) r(role)
  cross join (values('SELECT'),('INSERT'),('UPDATE'),('DELETE')) x(op)
), policies as (
  select * from pg_policies where schemaname in ('public','ajerni_internal','storage')
), indexes as (
  select t.name, pg_get_indexdef(i.indexrelid) as definition,
         i.indisunique and i.indpred is null and i.indexprs is null as unique_all,
         array(select a.attname from unnest(i.indkey) with ordinality k(num,idx)
         join pg_attribute a on a.attrelid=t.oid and a.attnum=k.num where idx<=i.indnkeyatts order by idx) as cols
  from tables t join pg_index i on i.indrelid=t.oid and i.indisvalid
), triggers as (
  select t.name, g.tgname as label, pg_get_triggerdef(g.oid,true) as definition
  from tables t join pg_trigger g on g.tgrelid=t.oid and not g.tgisinternal
), enumerations as (
  select n.nspname||'.'||t.typname as type, array_agg(e.enumlabel order by e.enumsortorder) as labels
  from pg_enum e join pg_type t on t.oid=e.enumtypid join pg_namespace n on n.oid=t.typnamespace
  where n.nspname in ('public','ajerni_internal') group by n.nspname,t.typname
), routines as (
  select n.nspname as schema, p.proname as name, oidvectortypes(p.proargtypes) as args, p.prosecdef as definer,
         array(select role from (values('anon'),('authenticated'),('service_role')) r(role)
          where has_schema_privilege(role,n.nspname,'USAGE') and has_function_privilege(role,p.oid,'EXECUTE')) as roles
  from pg_proc p join pg_namespace n on p.pronamespace=n.oid
  where n.nspname in ('public','ajerni_internal') and p.prokind='f'
   and not exists(select 1 from pg_depend d where d.classid='pg_proc'::regclass and d.objid=p.oid and d.deptype='e')
)
select json_build_object(
 'tables',(select json_agg((to_jsonb(t)-'oid') order by name) from tables t),
 'fields',(select json_agg(f order by name,attnum) from fields f),
 'constraints',(select json_agg(c order by name,label) from constraints c),
 'grants',(select json_agg(g order by name,role,op) from grants g),
 'policies',(select json_agg(p order by schemaname,tablename,policyname) from policies p),
 'indexes',(select json_agg(i order by name,definition) from indexes i),
 'triggers',(select json_agg(g order by name,label) from triggers g),
 'enums',(select json_agg(e order by type) from enumerations e),
 'routines',(select json_agg(r order by schema,name,args) from routines r),
 'versions',(select json_agg(version order by version) from supabase_migrations.schema_migrations)
);
commit;
