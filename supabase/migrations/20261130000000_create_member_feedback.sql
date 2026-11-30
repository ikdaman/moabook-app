begin;

create table if not exists public.feedback (
  member_id uuid not null,
  request_id uuid not null,
  body text not null check (
    char_length(body) between 1 and 2000 and body ~ '[^[:space:]]'
  ),
  app_version text not null check (char_length(app_version) between 1 and 64),
  created_at timestamptz not null default now(),
  reply text check (
    reply is null or (char_length(reply) between 1 and 4000 and reply ~ '[^[:space:]]')
  ),
  primary key (member_id, request_id)
);

alter table public.feedback enable row level security;
revoke all on table public.feedback from public, anon, authenticated;
grant select, insert on table public.feedback to service_role;

create index if not exists feedback_member_created_at_idx
  on public.feedback (member_id, created_at desc, request_id desc);

commit;
