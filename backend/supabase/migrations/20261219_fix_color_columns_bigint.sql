-- ARGB32 colour values (alpha byte set) overflow signed integer.
-- Widen colour columns to bigint. Safe on empty or populated tables.

alter table public.brand_profiles
  alter column primary_color type bigint,
  alter column foreground_color type bigint,
  alter column background_color type bigint;

alter table public.qr_assets
  alter column foreground_color type bigint,
  alter column background_color type bigint;
