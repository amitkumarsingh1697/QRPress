-- QRPress SaaS — Supabase (PostgreSQL) schema
-- Multi-tenant by organisation ("workspace"). Every tenant-owned row carries
-- org_id and is protected by Row Level Security so a user can only ever see
-- data for organisations they are a member of.
--
-- Apply with:  supabase db push   (from the repo root, after `supabase init`)
-- or paste into the Supabase SQL editor.

create extension if not exists pgcrypto;

-- -------------------------------------------------------------------------- --
-- Helpers
-- -------------------------------------------------------------------------- --

create or replace function public.touch_updated_at()
returns trigger language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

-- SECURITY DEFINER so policies on memberships itself don't recurse.
create or replace function public.is_org_member(org uuid)
returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.memberships m
    where m.org_id = org and m.user_id = auth.uid()
  );
$$;

create or replace function public.org_role(org uuid)
returns text
language sql stable security definer set search_path = public as $$
  select m.role from public.memberships m
  where m.org_id = org and m.user_id = auth.uid()
  limit 1;
$$;

-- -------------------------------------------------------------------------- --
-- Core tenant tables
-- -------------------------------------------------------------------------- --

create table public.organizations (
  id          uuid primary key default gen_random_uuid(),
  name        text not null,
  industry    text not null default 'Retail',
  plan        text not null default 'free'
              check (plan in ('free', 'pro', 'team')),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

create table public.profiles (
  id           uuid primary key references auth.users (id) on delete cascade,
  display_name text,
  avatar_url   text,
  created_at   timestamptz not null default now()
);

create table public.memberships (
  org_id    uuid not null references public.organizations (id) on delete cascade,
  user_id   uuid not null references public.profiles (id) on delete cascade,
  role      text not null default 'viewer'
            check (role in ('owner', 'admin', 'designer', 'printer', 'viewer')),
  created_at timestamptz not null default now(),
  primary key (org_id, user_id)
);

create table public.brand_profiles (
  org_id           uuid primary key references public.organizations (id) on delete cascade,
  brand_name       text not null default '',
  website          text not null default '',
  primary_color    integer not null default 2654206,   -- 0xFF0F766E & 0xFFFFFF-ish ARGB
  foreground_color integer not null default 4278190080, -- 0xFF000000
  background_color integer not null default 4294967295, -- 0xFFFFFFFF
  updated_at       timestamptz not null default now()
);

-- -------------------------------------------------------------------------- --
-- QR assets, templates, print jobs
-- -------------------------------------------------------------------------- --

create table public.qr_assets (
  id               uuid primary key default gen_random_uuid(),
  org_id           uuid not null references public.organizations (id) on delete cascade,
  created_by       uuid references public.profiles (id),
  type             text not null,           -- text|url|wifi|contact|phone|sms|email
  payload          text not null,
  caption          text not null default '',
  fields           jsonb not null default '{}'::jsonb,
  foreground_color integer not null default 4278190080,
  background_color integer not null default 4294967295,
  error_level      text not null default 'm' check (error_level in ('l','m','q','h')),
  template_id      text,
  logo_path        text,                    -- Supabase Storage object path (org-scoped bucket)
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now()
);
create index qr_assets_org_created_idx on public.qr_assets (org_id, created_at desc);

-- org_id NULL = global template shipped with QRPress.
create table public.qr_templates (
  id          text primary key,
  org_id      uuid references public.organizations (id) on delete cascade,
  name        text not null,
  category    text not null default 'Retail',
  required_plan text not null default 'free' check (required_plan in ('free','pro','team')),
  definition  jsonb not null default '{}'::jsonb,  -- type, fields, caption, colours…
  created_at  timestamptz not null default now()
);

create table public.print_jobs (
  id           uuid primary key default gen_random_uuid(),
  org_id       uuid not null references public.organizations (id) on delete cascade,
  created_by   uuid references public.profiles (id),
  destination  text not null check (destination in ('system','bluetooth','wifi')),
  item_count   integer not null default 0,
  status       text not null default 'queued'
               check (status in ('queued','printing','done','failed')),
  metadata     jsonb not null default '{}'::jsonb,
  created_at   timestamptz not null default now()
);
create index print_jobs_org_created_idx on public.print_jobs (org_id, created_at desc);

-- -------------------------------------------------------------------------- --
-- Usage analytics, API keys, webhooks, subscriptions
-- -------------------------------------------------------------------------- --

create table public.usage_events (
  id          uuid primary key default gen_random_uuid(),
  org_id      uuid not null references public.organizations (id) on delete cascade,
  event_type  text not null,  -- qr_created|qr_printed|png_saved|qr_shared|batch_created|…
  metadata    jsonb not null default '{}'::jsonb,
  created_at  timestamptz not null default now()
);
create index usage_events_org_type_idx on public.usage_events (org_id, event_type, created_at desc);

create table public.api_keys (
  id          uuid primary key default gen_random_uuid(),
  org_id      uuid not null references public.organizations (id) on delete cascade,
  label       text not null default 'Production key',
  key_prefix  text not null,          -- e.g. 'qp_live_ab12cd' (safe to display)
  key_hash    text not null unique,   -- sha256(full key) — never store the raw key
  last_used_at timestamptz,
  revoked_at  timestamptz,
  created_at  timestamptz not null default now()
);

create table public.webhook_endpoints (
  id          uuid primary key default gen_random_uuid(),
  org_id      uuid not null references public.organizations (id) on delete cascade,
  url         text not null,
  events      text[] not null default '{}',
  signing_secret text not null default encode(gen_random_bytes(24), 'hex'),
  active      boolean not null default true,
  created_at  timestamptz not null default now()
);

-- Written ONLY by the Stripe webhook (service role). Clients can read.
create table public.subscriptions (
  org_id                 uuid primary key references public.organizations (id) on delete cascade,
  stripe_customer_id     text,
  stripe_subscription_id text,
  plan                   text not null default 'free' check (plan in ('free','pro','team')),
  status                 text not null default 'active',
  current_period_end     timestamptz,
  updated_at             timestamptz not null default now()
);

-- -------------------------------------------------------------------------- --
-- updated_at triggers
-- -------------------------------------------------------------------------- --

create trigger organizations_touch before update on public.organizations
  for each row execute function public.touch_updated_at();
create trigger brand_profiles_touch before update on public.brand_profiles
  for each row execute function public.touch_updated_at();
create trigger qr_assets_touch before update on public.qr_assets
  for each row execute function public.touch_updated_at();
create trigger subscriptions_touch before update on public.subscriptions
  for each row execute function public.touch_updated_at();

-- -------------------------------------------------------------------------- --
-- Row Level Security
-- -------------------------------------------------------------------------- --

alter table public.organizations    enable row level security;
alter table public.profiles         enable row level security;
alter table public.memberships      enable row level security;
alter table public.brand_profiles   enable row level security;
alter table public.qr_assets        enable row level security;
alter table public.qr_templates     enable row level security;
alter table public.print_jobs       enable row level security;
alter table public.usage_events     enable row level security;
alter table public.api_keys         enable row level security;
alter table public.webhook_endpoints enable row level security;
alter table public.subscriptions    enable row level security;

-- organizations: members can read; admins/owners can rename.
create policy org_read on public.organizations
  for select using (public.is_org_member(id));
create policy org_update on public.organizations
  for update using (public.org_role(id) in ('owner','admin'))
  with check (public.org_role(id) in ('owner','admin'));

-- profiles: you can read anyone in your orgs; you can edit yourself.
create policy profile_read on public.profiles
  for select using (
    id = auth.uid()
    or exists (select 1 from public.memberships m where m.user_id = profiles.id
               and public.is_org_member(m.org_id))
  );
create policy profile_update_self on public.profiles
  for update using (id = auth.uid()) with check (id = auth.uid());
create policy profile_insert_self on public.profiles
  for insert with check (id = auth.uid());

-- memberships: members can list their org; owner/admin manage.
create policy membership_read on public.memberships
  for select using (public.is_org_member(org_id));
create policy membership_write on public.memberships
  for all using (public.org_role(org_id) in ('owner','admin'))
  with check (public.org_role(org_id) in ('owner','admin'));

-- brand profiles
create policy brand_read on public.brand_profiles
  for select using (public.is_org_member(org_id));
create policy brand_write on public.brand_profiles
  for all using (public.org_role(org_id) in ('owner','admin','designer'))
  with check (public.org_role(org_id) in ('owner','admin','designer'));

-- qr assets: members read; creators (not viewers) write.
create policy asset_read on public.qr_assets
  for select using (public.is_org_member(org_id));
create policy asset_write on public.qr_assets
  for all using (public.org_role(org_id) in ('owner','admin','designer','printer'))
  with check (public.org_role(org_id) in ('owner','admin','designer','printer'));

-- templates: global templates are readable by everyone signed in.
create policy template_read on public.qr_templates
  for select using (org_id is null or public.is_org_member(org_id));
create policy template_write on public.qr_templates
  for all using (org_id is not null and public.org_role(org_id) in ('owner','admin'))
  with check (org_id is not null and public.org_role(org_id) in ('owner','admin'));

-- print jobs: members read; printer-capable roles create/update.
create policy job_read on public.print_jobs
  for select using (public.is_org_member(org_id));
create policy job_write on public.print_jobs
  for all using (public.org_role(org_id) in ('owner','admin','printer'))
  with check (public.org_role(org_id) in ('owner','admin','printer'));

-- usage events: append-only for members; read for admins/owners.
create policy usage_insert on public.usage_events
  for insert with check (public.is_org_member(org_id));
create policy usage_read on public.usage_events
  for select using (public.org_role(org_id) in ('owner','admin'));

-- api keys & webhooks: owner/admin only.
create policy apikeys_admin on public.api_keys
  for all using (public.org_role(org_id) in ('owner','admin'))
  with check (public.org_role(org_id) in ('owner','admin'));
create policy webhooks_admin on public.webhook_endpoints
  for all using (public.org_role(org_id) in ('owner','admin'))
  with check (public.org_role(org_id) in ('owner','admin'));

-- subscriptions: members read their plan; writes are service-role only
-- (Stripe webhook), so no insert/update policy for authenticated clients.
create policy subscription_read on public.subscriptions
  for select using (public.is_org_member(org_id));

-- -------------------------------------------------------------------------- --
-- Monthly creation counter (plan enforcement helper)
-- -------------------------------------------------------------------------- --

create or replace function public.creations_this_month(org uuid)
returns integer
language sql stable security definer set search_path = public as $$
  select count(*)::int from public.usage_events
  where org_id = org
    and event_type = 'qr_created'
    and created_at >= date_trunc('month', now());
$$;

-- Storage: create a private bucket `org-assets` and add org-scoped policies:
--   (storage.objects) org_id = (storage.foldername(name))[1]
--   select/insert/update/delete where is_org_member((foldername(name))[1]::uuid)
