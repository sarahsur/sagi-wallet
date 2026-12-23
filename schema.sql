-- Run in Supabase SQL Editor
create table accounts(
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users on delete cascade,
  name text not null,
  type text not null default 'bank',          -- bank | ewallet | cash
  balance numeric(14,2) not null default 0,
  is_savings boolean not null default false,
  created_at timestamptz default now());
create table transactions(
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users on delete cascade,
  account_id uuid references accounts on delete cascade,
  kind text not null check (kind in ('expense','income','transfer')),
  amount numeric(14,2) not null check (amount > 0),
  category text, note text,
  created_at timestamptz default now());
alter table accounts enable row level security;
alter table transactions enable row level security;
create policy own_acc on accounts for all using (auth.uid()=user_id) with check (auth.uid()=user_id);
create policy own_tx on transactions for all using (auth.uid()=user_id) with check (auth.uid()=user_id);

-- Atomic auto-deduction (PRD 4.2)
create function add_expense(p_account uuid, p_amount numeric, p_category text, p_note text)
returns void language plpgsql as $$
begin
  update accounts set balance = balance - p_amount where id = p_account;
  insert into transactions(account_id,kind,amount,category,note) values(p_account,'expense',p_amount,p_category,p_note);
end $$;

-- Top-up / split bill payment received (PRD 4.1, 4.3)
create function top_up(p_account uuid, p_amount numeric, p_note text)
returns void language plpgsql as $$
begin
  update accounts set balance = balance + p_amount where id = p_account;
  insert into transactions(account_id,kind,amount,category,note) values(p_account,'income',p_amount,'Top-up',p_note);
end $$;

-- Internal transfer between portals
create function transfer_funds(p_from uuid, p_to uuid, p_amount numeric)
returns void language plpgsql as $$
begin
  update accounts set balance = balance - p_amount where id = p_from;
  update accounts set balance = balance + p_amount where id = p_to;
  insert into transactions(account_id,kind,amount,category,note) values(p_from,'transfer',p_amount,'Transfer','Transfer out');
end $$;
