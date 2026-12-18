-- QRPress migration: admin flag + signup provisioning + admin RLS policies.
-- Apply AFTER schema.sql (or instead of the updated schema.sql on an
-- existing project): Supabase Dashboard → SQL Editor → Run, or
-- `supabase db push` if this folder is linked as your migrations dir.

alter table public.profiles
  add column if not exists email text,
  add column if not exists is_admin boolean not null default false,
  add column if not exists last_seen_at timestamptz;

-- Backfill email from auth.users for existing profiles.
update public.profiles p
set email = u.email
from auth.users u
where u.id = p.id and p.email is null;

create or replace function public.is_admin()
returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.profiles p
    where p.id = auth.uid() and p.is_admin
  );
$$;

create or replace function public.handle_new_user()
returns trigger
language plpgsql security definer set search_path = public as $$
declare
  new_org uuid;
begin
  insert into public.profiles (id, display_name, email)
  values (
    new.id,
    coalesce(new.raw_user_meta_data ->> 'display_name',
             split_part(coalesce(new.email, 'user'), '@', 1)),
    new.email
  )
  on conflict (id) do nothing;

  insert into public.organizations (name, industry, plan)
  values ('My Store', 'Retail', 'free')
  returning id into new_org;

  insert into public.memberships (org_id, user_id, role)
  values (new_org, new.id, 'owner');
  insert into public.brand_profiles (org_id) values (new_org)
  on conflict (org_id) do nothing;
  insert into public.subscriptions (org_id, plan, status)
  values (new_org, 'free', 'active')
  on conflict (org_id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Admin read/update policies (idempotent re-runs).
drop policy if exists admin_read_profiles on public.profiles;
drop policy if exists admin_update_profiles on public.profiles;
drop policy if exists admin_read_organizations on public.organizations;
drop policy if exists admin_update_organizations on public.organizations;
drop policy if exists admin_read_memberships on public.memberships;
drop policy if exists admin_read_assets on public.qr_assets;
drop policy if exists admin_read_jobs on public.print_jobs;
drop policy if exists admin_read_usage on public.usage_events;
drop policy if exists admin_read_subscriptions on public.subscriptions;
drop policy if exists admin_read_brands on public.brand_profiles;

create policy admin_read_profiles on public.profiles
  for select to authenticated using (public.is_admin());
create policy admin_update_profiles on public.profiles
  for update to authenticated using (public.is_admin())
  with check (public.is_admin());
create policy admin_read_organizations on public.organizations
  for select to authenticated using (public.is_admin());
create policy admin_update_organizations on public.organizations
  for update to authenticated using (public.is_admin())
  with check (public.is_admin());
create policy admin_read_memberships on public.memberships
  for select to authenticated using (public.is_admin());
create policy admin_read_assets on public.qr_assets
  for select to authenticated using (public.is_admin());
create policy admin_read_jobs on public.print_jobs
  for select to authenticated using (public.is_admin());
create policy admin_read_usage on public.usage_events
  for select to authenticated using (public.is_admin());
create policy admin_read_subscriptions on public.subscriptions
  for select to authenticated using (public.is_admin());
create policy admin_read_brands on public.brand_profiles
  for select to authenticated using (public.is_admin());

grant select, insert, update, delete on all tables in schema public
  to authenticated;
grant select on public.qr_templates to anon;

-- Make YOURself admin (run once, with your admin user's email):
--   update public.profiles set is_admin = true
--   where email = 'you@example.com';
