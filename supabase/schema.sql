create table if not exists public.finance_transactions (
  user_id uuid not null references auth.users (id) on delete cascade,
  id text not null,
  type text not null check (type in ('income', 'expense')),
  title text not null,
  category text not null,
  amount numeric(14, 2) not null check (amount > 0),
  occurred_on date not null,
  payment_method text not null,
  created_at timestamptz not null default now(),
  primary key (user_id, id)
);

create index if not exists finance_transactions_user_date_idx
  on public.finance_transactions (user_id, occurred_on desc);

alter table public.finance_transactions enable row level security;

drop policy if exists "Users manage their own finance transactions"
  on public.finance_transactions;
create policy "Users manage their own finance transactions"
  on public.finance_transactions
  for all
  to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create table if not exists public.category_budgets (
  user_id uuid not null references auth.users (id) on delete cascade,
  category text not null,
  amount numeric(14, 2) not null check (amount >= 0),
  updated_at timestamptz not null default now(),
  primary key (user_id, category)
);

revoke all on public.finance_transactions from anon;
revoke all on public.category_budgets from anon;
grant select, insert, update, delete
  on public.finance_transactions, public.category_budgets
  to authenticated;

alter table public.category_budgets enable row level security;

drop policy if exists "Users manage their own category budgets"
  on public.category_budgets;
create policy "Users manage their own category budgets"
  on public.category_budgets
  for all
  to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create table if not exists public.monthly_savings (
  user_id uuid not null references auth.users (id) on delete cascade,
  month_start date not null check (extract(day from month_start) = 1),
  amount numeric(14, 2) not null check (amount >= 0),
  updated_at timestamptz not null default now(),
  primary key (user_id, month_start)
);

revoke all on public.monthly_savings from anon;
grant select, insert, update, delete on public.monthly_savings to authenticated;

alter table public.monthly_savings enable row level security;

drop policy if exists "Users manage their own monthly savings"
  on public.monthly_savings;
create policy "Users manage their own monthly savings"
  on public.monthly_savings
  for all
  to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);
