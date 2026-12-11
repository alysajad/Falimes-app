-- Invite the exact approved email in Supabase Auth first; then replace this placeholder.
do $$
declare account_id uuid; approved_email text := 'REPLACE_WITH_ADMIN_EMAIL'; begin
 if approved_email='REPLACE_WITH_ADMIN_EMAIL' then raise exception 'Set the approved administrator email first.'; end if;
 select id into account_id from auth.users where lower(email)=lower(approved_email);
 if account_id is null then raise exception 'Invite this email in Supabase Auth first.'; end if;
 insert into public.profiles(id,full_name,email,role) values(account_id,'Falimees Administrator',approved_email,'admin') on conflict(id) do nothing;
 if not exists(select 1 from public.profiles where id=account_id and role='admin') then raise exception 'Existing non-admin membership needs an access review.'; end if;
end $$;
