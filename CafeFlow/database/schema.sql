-- CafeFlow V1 schema. Run in Supabase SQL Editor.
create extension if not exists pgcrypto;
create type public.app_role as enum ('owner','supervisor','employee');
create type public.task_status as enum ('pending','in_progress','completed','cancelled');
create table public.businesses(id uuid primary key default gen_random_uuid(),name text not null,currency text not null default 'AED',default_language text not null default 'en',created_at timestamptz not null default now());
create table public.branches(id uuid primary key default gen_random_uuid(),business_id uuid not null references public.businesses(id) on delete cascade,name text not null,address text,created_at timestamptz not null default now());
create table public.profiles(id uuid primary key references auth.users(id) on delete cascade,business_id uuid references public.businesses(id),branch_id uuid references public.branches(id),full_name text not null default '',email text,phone text,role public.app_role not null default 'employee',preferred_language text not null default 'en',active boolean not null default true,created_at timestamptz not null default now());
create table public.tasks(id uuid primary key default gen_random_uuid(),business_id uuid references public.businesses(id),branch_id uuid references public.branches(id),title text not null,description text,assignee_id uuid references public.profiles(id),assignee_name text,created_by uuid references public.profiles(id),priority text not null default 'normal' check(priority in('low','normal','high')),status public.task_status not null default 'pending',due_at timestamptz,completed_at timestamptz,assignment_mode text not null default 'manual',created_at timestamptz not null default now());
create table public.task_history(id uuid primary key default gen_random_uuid(),task_id uuid not null references public.tasks(id) on delete cascade,changed_by uuid references public.profiles(id),old_status text,new_status text,notes text,created_at timestamptz not null default now());
create table public.inventory(id uuid primary key default gen_random_uuid(),business_id uuid references public.businesses(id),branch_id uuid references public.branches(id),name text not null,quantity numeric not null default 0,unit text not null default 'pcs',minimum_quantity numeric not null default 0,supplier_id uuid,updated_at timestamptz not null default now());
create table public.suppliers(id uuid primary key default gen_random_uuid(),business_id uuid references public.businesses(id),branch_id uuid references public.branches(id),name text not null,phone text,email text,notes text,created_at timestamptz not null default now());
alter table public.inventory add constraint inventory_supplier_fk foreign key(supplier_id) references public.suppliers(id) on delete set null;
create table public.supplier_orders(id uuid primary key default gen_random_uuid(),business_id uuid references public.businesses(id),branch_id uuid references public.branches(id),supplier_id uuid references public.suppliers(id),supplier_name text,item_summary text not null,quantity numeric not null default 1,estimated_cost numeric,ordered_by uuid references public.profiles(id),created_by uuid references public.profiles(id),status text not null default 'ordered' check(status in('pending','ordered','confirmed','received','cancelled')),expected_delivery_at timestamptz,received_at timestamptz,created_at timestamptz not null default now());
create table public.notifications(id uuid primary key default gen_random_uuid(),business_id uuid references public.businesses(id),branch_id uuid references public.branches(id),user_id uuid not null references public.profiles(id) on delete cascade,title text not null,body text not null,type text not null default 'info',read_at timestamptz,created_at timestamptz not null default now());
create table public.notification_preferences(user_id uuid primary key references public.profiles(id) on delete cascade,app_push boolean not null default true,sound boolean not null default true,whatsapp boolean not null default false,sms boolean not null default false,phone_verified boolean not null default false,updated_at timestamptz not null default now());
create table public.push_subscriptions(id uuid primary key default gen_random_uuid(),user_id uuid not null references public.profiles(id) on delete cascade,endpoint text not null,p256dh text not null,auth text not null,created_at timestamptz not null default now(),unique(user_id,endpoint));
create table public.ai_reports(id uuid primary key default gen_random_uuid(),business_id uuid references public.businesses(id),branch_id uuid references public.branches(id),report_type text not null,summary text not null,created_at timestamptz not null default now());
create table public.audit_logs(id uuid primary key default gen_random_uuid(),business_id uuid references public.businesses(id),branch_id uuid references public.branches(id),actor_id uuid references public.profiles(id),action text not null,entity_type text not null,entity_id uuid,details jsonb not null default '{}',created_at timestamptz not null default now());

create or replace function public.current_business_id() returns uuid language sql stable security definer set search_path=public as $$ select business_id from public.profiles where id=auth.uid() $$;
create or replace function public.current_branch_id() returns uuid language sql stable security definer set search_path=public as $$ select branch_id from public.profiles where id=auth.uid() $$;
create or replace function public.current_role() returns public.app_role language sql stable security definer set search_path=public as $$ select role from public.profiles where id=auth.uid() $$;
create or replace function public.is_manager() returns boolean language sql stable security definer set search_path=public as $$ select coalesce(public.current_role() in ('owner','supervisor'),false) $$;

-- Create a profile row when a new Auth user signs up. Business/branch/role are assigned by an owner.
create or replace function public.handle_new_user() returns trigger language plpgsql security definer set search_path=public as $$
begin insert into public.profiles(id,email,full_name) values(new.id,new.email,coalesce(new.raw_user_meta_data->>'full_name','')); return new; end; $$;
create trigger on_auth_user_created after insert on auth.users for each row execute procedure public.handle_new_user();

alter table public.businesses enable row level security; alter table public.branches enable row level security;
alter table public.profiles enable row level security; alter table public.tasks enable row level security;
alter table public.task_history enable row level security; alter table public.inventory enable row level security;
alter table public.suppliers enable row level security; alter table public.supplier_orders enable row level security;
alter table public.notifications enable row level security; alter table public.notification_preferences enable row level security;
alter table public.push_subscriptions enable row level security; alter table public.ai_reports enable row level security;
alter table public.audit_logs enable row level security;

create policy "business members read business" on public.businesses for select using(id=public.current_business_id());
create policy "branch members read branches" on public.branches for select using(business_id=public.current_business_id());
create policy "profiles same business read" on public.profiles for select using(business_id=public.current_business_id() or id=auth.uid());
create policy "owners manage profiles" on public.profiles for update using(public.current_role()='owner') with check(public.current_role()='owner');
create policy "profiles update own contact" on public.profiles for update using(id=auth.uid()) with check(id=auth.uid());
create policy "tasks branch read" on public.tasks for select using(business_id=public.current_business_id());
create policy "managers create tasks" on public.tasks for insert with check(business_id=public.current_business_id() and public.is_manager());
create policy "employees update assigned tasks" on public.tasks for update using(business_id=public.current_business_id() and (public.is_manager() or assignee_id=auth.uid())) with check(business_id=public.current_business_id());
create policy "task history read" on public.task_history for select using(exists(select 1 from public.tasks t where t.id=task_id and t.business_id=public.current_business_id()));
create policy "task history insert" on public.task_history for insert with check(changed_by=auth.uid());
create policy "inventory read" on public.inventory for select using(business_id=public.current_business_id());
create policy "inventory managers write" on public.inventory for all using(public.is_manager() and business_id=public.current_business_id()) with check(public.is_manager() and business_id=public.current_business_id());
create policy "suppliers read" on public.suppliers for select using(business_id=public.current_business_id());
create policy "managers manage suppliers" on public.suppliers for all using(public.is_manager() and business_id=public.current_business_id()) with check(public.is_manager() and business_id=public.current_business_id());
create policy "supplier orders read" on public.supplier_orders for select using(business_id=public.current_business_id());
create policy "employees create supplier orders" on public.supplier_orders for insert with check(business_id=public.current_business_id() and created_by=auth.uid());
create policy "managers update supplier orders" on public.supplier_orders for update using(public.is_manager() and business_id=public.current_business_id()) with check(business_id=public.current_business_id());
create policy "own notifications read" on public.notifications for select using(user_id=auth.uid());
create policy "own notifications update" on public.notifications for update using(user_id=auth.uid()) with check(user_id=auth.uid());
create policy "system insert notifications" on public.notifications for insert with check(user_id=auth.uid() or public.is_manager());
create policy "own preferences" on public.notification_preferences for all using(user_id=auth.uid()) with check(user_id=auth.uid());
create policy "own push subscriptions" on public.push_subscriptions for all using(user_id=auth.uid()) with check(user_id=auth.uid());
create policy "manager reports" on public.ai_reports for select using(business_id=public.current_business_id() and public.is_manager());
create policy "audit read managers" on public.audit_logs for select using(business_id=public.current_business_id() and public.is_manager());
create policy "audit insert own" on public.audit_logs for insert with check(actor_id=auth.uid());

-- Initial business/branch must be created by an administrator after the first Auth signup.
-- Then set the first user's business_id, branch_id and role='owner' in profiles.

-- Prevent employees from promoting themselves or changing business/branch membership.
create or replace function public.guard_profile_privileges() returns trigger language plpgsql security definer set search_path=public as $$
begin
  if auth.uid() is not null and not public.is_manager() then
    if new.role is distinct from old.role or new.business_id is distinct from old.business_id or new.branch_id is distinct from old.branch_id or new.active is distinct from old.active then
      raise exception 'Only an owner or supervisor can change account permissions or branch membership';
    end if;
  end if;
  return new;
end; $$;
create trigger protect_profile_privileges before update on public.profiles for each row execute procedure public.guard_profile_privileges();

-- Employees may update task progress, but not reassign tasks or alter business/deadline details.
create or replace function public.guard_task_updates() returns trigger language plpgsql security definer set search_path=public as $$
begin
  if auth.uid() is not null and not public.is_manager() then
    if old.assignee_id <> auth.uid() then raise exception 'You can only update tasks assigned to you'; end if;
    if new.title is distinct from old.title or new.description is distinct from old.description or new.assignee_id is distinct from old.assignee_id or new.created_by is distinct from old.created_by or new.priority is distinct from old.priority or new.due_at is distinct from old.due_at or new.business_id is distinct from old.business_id or new.branch_id is distinct from old.branch_id then
      raise exception 'Employees may only update task progress';
    end if;
  end if;
  return new;
end; $$;
create trigger protect_task_updates before update on public.tasks for each row execute procedure public.guard_task_updates();

-- Replace broad read policies with role-aware access.
drop policy if exists "profiles same business read" on public.profiles;
create policy "managers read branch profiles; employees read own" on public.profiles for select using((public.is_manager() and business_id=public.current_business_id()) or id=auth.uid());
drop policy if exists "tasks branch read" on public.tasks;
create policy "managers read all tasks; employees read assigned" on public.tasks for select using(business_id=public.current_business_id() and (public.is_manager() or assignee_id=auth.uid()));
