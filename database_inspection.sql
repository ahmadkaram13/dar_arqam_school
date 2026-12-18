-- Read-only: run in Supabase SQL Editor and share the result (schema only).
select 'columns' as section, coalesce(jsonb_agg(to_jsonb(c) order by c.table_name,c.ordinal_position),'[]'::jsonb) as details
from information_schema.columns c where c.table_schema='public'
union all
select 'policies',coalesce(jsonb_agg(to_jsonb(p)),'[]'::jsonb) from pg_policies p where schemaname='public'
union all
select 'constraints',coalesce(jsonb_agg(jsonb_build_object('table',t.relname,'name',c.conname,'definition',pg_get_constraintdef(c.oid))),'[]'::jsonb)
from pg_constraint c join pg_class t on t.oid=c.conrelid join pg_namespace n on n.oid=t.relnamespace where n.nspname='public'
union all
select 'rls',coalesce(jsonb_agg(jsonb_build_object('table',c.relname,'enabled',c.relrowsecurity)),'[]'::jsonb) from pg_class c join pg_namespace n on n.oid=c.relnamespace where n.nspname='public' and c.relkind in ('r','p');
