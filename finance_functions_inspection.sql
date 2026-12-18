-- Read only: retrieve existing finance RPC contracts and triggers.
select p.proname, pg_get_function_identity_arguments(p.oid) as arguments,
pg_get_functiondef(p.oid) as definition
from pg_proc p join pg_namespace n on n.oid=p.pronamespace
where n.nspname='public' and p.prokind='f'
  and (p.proname ~* 'fee|payment|invoice|expense|membership|parent|profile')
order by p.proname;
