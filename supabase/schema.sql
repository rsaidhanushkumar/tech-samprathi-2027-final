-- Run in Supabase SQL Editor. Keep the service-role key server-side only.
create extension if not exists pgcrypto;

create table if not exists public.site_admins (
  user_id uuid primary key references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);

create table if not exists public.paper_registrations (
  id uuid primary key default gen_random_uuid(),
  registration_id text not null unique,
  college text not null,
  team_name text not null,
  leader_name text not null,
  leader_roll text not null,
  leader_department text not null,
  leader_year text not null,
  leader_mobile text not null,
  leader_email text not null,
  member2_name text not null,
  member2_roll text not null,
  member2_college text not null,
  member2_department text not null,
  member2_year text not null,
  member2_mobile text,
  utr text not null unique,
  proof_path text not null,
  payment_status text not null default 'Pending Verification' check (payment_status in ('Pending Verification','Verified','Rejected')),
  created_at timestamptz not null default now(),
  verified_at timestamptz
);

create sequence if not exists public.paper_registration_seq start 1;

alter table public.site_admins enable row level security;
alter table public.paper_registrations enable row level security;

-- Only listed administrators can read/manage registrations.
drop policy if exists "Admins read registrations" on public.paper_registrations;
create policy "Admins read registrations" on public.paper_registrations for select to authenticated
using (exists (select 1 from public.site_admins a where a.user_id = auth.uid()));

drop policy if exists "Admins update registrations" on public.paper_registrations;
create policy "Admins update registrations" on public.paper_registrations for update to authenticated
using (exists (select 1 from public.site_admins a where a.user_id = auth.uid()))
with check (exists (select 1 from public.site_admins a where a.user_id = auth.uid()));

drop policy if exists "Admins delete registrations" on public.paper_registrations;
create policy "Admins delete registrations" on public.paper_registrations for delete to authenticated
using (exists (select 1 from public.site_admins a where a.user_id = auth.uid()));

-- Public registration is performed only through the validating RPC below.
revoke all on public.paper_registrations from anon, authenticated;
grant select, update, delete on public.paper_registrations to authenticated;

create or replace function public.submit_paper_registration(registration jsonb)
returns table(registration_id text)
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  new_id text;
  p text;
begin
  if registration is null then raise exception 'Registration details are required'; end if;
  if coalesce(length(trim(registration->>'team_name')),0) < 2 then raise exception 'Team name is required'; end if;
  if coalesce(length(trim(registration->>'leader_name')),0) < 2 then raise exception 'Team leader name is required'; end if;
  if coalesce(length(trim(registration->>'leader_email')),0) < 5 then raise exception 'Valid leader email is required'; end if;
  if coalesce(length(trim(registration->>'leader_mobile')),0) <> 10 then raise exception 'Valid 10-digit leader mobile number is required'; end if;
  if coalesce(length(trim(registration->>'member2_name')),0) < 2 then raise exception 'Second participant details are required'; end if;
  if coalesce(length(trim(registration->>'utr')),0) < 6 then raise exception 'UPI transaction ID / UTR is required'; end if;
  if coalesce(length(trim(registration->>'proof_path')),0) < 5 then raise exception 'Payment screenshot is required'; end if;
  p := registration->>'proof_path';
  if p !~ '^[A-Za-z0-9._-]+$' then raise exception 'Invalid payment proof file path'; end if;
  new_id := 'TS27-' || lpad(nextval('public.paper_registration_seq')::text, 5, '0');
  insert into public.paper_registrations (
    registration_id,college,team_name,leader_name,leader_roll,leader_department,leader_year,leader_mobile,leader_email,
    member2_name,member2_roll,member2_college,member2_department,member2_year,member2_mobile,utr,proof_path
  ) values (
    new_id,trim(registration->>'college'),trim(registration->>'team_name'),trim(registration->>'leader_name'),trim(registration->>'leader_roll'),
    trim(registration->>'leader_department'),trim(registration->>'leader_year'),trim(registration->>'leader_mobile'),lower(trim(registration->>'leader_email')),
    trim(registration->>'member2_name'),trim(registration->>'member2_roll'),trim(registration->>'member2_college'),trim(registration->>'member2_department'),
    trim(registration->>'member2_year'),nullif(trim(registration->>'member2_mobile'),''),trim(registration->>'utr'),p
  );
  return query select new_id;
end;
$$;
revoke all on function public.submit_paper_registration(jsonb) from public;
grant execute on function public.submit_paper_registration(jsonb) to anon, authenticated;

-- Private payment evidence bucket. Public may upload a random filename; only admins may view/delete it.
insert into storage.buckets (id,name,public,file_size_limit,allowed_mime_types)
values ('payment-proofs','payment-proofs',false,5242880,array['image/jpeg','image/png','image/webp','application/pdf'])
on conflict (id) do update set public=false,file_size_limit=5242880,allowed_mime_types=array['image/jpeg','image/png','image/webp','application/pdf'];

drop policy if exists "Public upload payment proof" on storage.objects;
create policy "Public upload payment proof" on storage.objects for insert to anon, authenticated
with check (bucket_id = 'payment-proofs' and name ~ '^[A-Za-z0-9._-]+$' and (metadata->>'size')::bigint <= 5242880);

drop policy if exists "Admins view payment proof" on storage.objects;
create policy "Admins view payment proof" on storage.objects for select to authenticated
using (bucket_id = 'payment-proofs' and exists (select 1 from public.site_admins a where a.user_id = auth.uid()));

drop policy if exists "Admins delete payment proof" on storage.objects;
create policy "Admins delete payment proof" on storage.objects for delete to authenticated
using (bucket_id = 'payment-proofs' and exists (select 1 from public.site_admins a where a.user_id = auth.uid()));

drop policy if exists "Admins can read own admin row" on public.site_admins;
create policy "Admins can read own admin row" on public.site_admins for select to authenticated
using (user_id = auth.uid());
