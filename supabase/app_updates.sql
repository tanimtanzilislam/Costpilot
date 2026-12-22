create table if not exists public.app_versions (
  id smallint primary key default 1 check (id = 1),
  latest_version text not null,
  version_code integer not null check (version_code > 0),
  apk_url text not null check (
    apk_url like
      'https://awoxirbvdqburzosgryt.supabase.co/storage/v1/object/public/costpilot-apk/%.apk'
  ),
  force_update boolean not null default false,
  release_notes text not null default '',
  updated_at timestamptz not null default now()
);

alter table public.app_versions enable row level security;

revoke all on public.app_versions from public, anon, authenticated;
grant select on public.app_versions to anon, authenticated;

drop policy if exists "Anyone can read the current app version"
  on public.app_versions;
create policy "Anyone can read the current app version"
  on public.app_versions
  for select
  to anon, authenticated
  using (true);
