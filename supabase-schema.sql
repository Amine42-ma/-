-- AI Learner v12: shared knowledge with moderation-first publishing.
-- Run this in Supabase SQL Editor. Never put a service_role key in the app.
create extension if not exists pgcrypto;

create table if not exists public.shared_knowledge (
  id uuid primary key default gen_random_uuid(),
  topic text not null check (char_length(topic) between 1 and 180),
  content text not null check (char_length(content) between 12 and 1800),
  confidence numeric(4,3) not null default 0.700 check (confidence >= 0 and confidence <= 1),
  review_count integer not null default 1 check (review_count between 1 and 20),
  status text not null default 'pending' check (status in ('pending','approved','rejected')),
  content_hash text generated always as (md5(lower(trim(content)))) stored,
  created_at timestamptz not null default now()
);

create unique index if not exists shared_knowledge_content_hash_uq
  on public.shared_knowledge(content_hash);
create index if not exists shared_knowledge_status_created_idx
  on public.shared_knowledge(status, created_at desc);

alter table public.shared_knowledge enable row level security;
revoke all on public.shared_knowledge from anon, authenticated;
grant select, insert on public.shared_knowledge to anon, authenticated;

-- Everyone can read only approved facts.
drop policy if exists "read approved shared knowledge" on public.shared_knowledge;
create policy "read approved shared knowledge"
  on public.shared_knowledge for select
  to anon, authenticated
  using (status = 'approved');

-- Anyone using the public app key may submit only pending facts.
-- They cannot approve, edit, or delete anything.
drop policy if exists "submit pending knowledge only" on public.shared_knowledge;
create policy "submit pending knowledge only"
  on public.shared_knowledge for insert
  to anon, authenticated
  with check (
    status = 'pending'
    and char_length(topic) between 1 and 180
    and char_length(content) between 12 and 1800
    and confidence >= 0 and confidence <= 1
    and review_count between 1 and 20
  );

-- Moderation: approve/reject rows manually from Supabase Dashboard using an owner/admin account.
-- Do not add public UPDATE/DELETE policies.
