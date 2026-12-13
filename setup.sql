create table profiles(id uuid primary key references auth.users on delete cascade, phone text, name text, coins int default 5, is_admin boolean default false, blocked boolean default false);
create table items(id bigserial primary key, data jsonb not null, txt text);
alter table profiles enable row level security;
alter table items enable row level security;
create function is_admin() returns boolean language sql security definer set search_path=public as $$ select coalesce((select is_admin from profiles where id=auth.uid()),false) $$;
create policy p_sel on profiles for select using (id=auth.uid() or is_admin());
create policy i_admin on items for all using (is_admin()) with check (is_admin());
create function handle_new_user() returns trigger language plpgsql security definer set search_path=public as $$
begin insert into profiles(id,phone,name,coins,is_admin) values(new.id, split_part(new.email,'@',1), coalesce(new.raw_user_meta_data->>'name',''), 5, (select count(*)=0 from profiles)); return new; end $$;
create trigger on_signup after insert on auth.users for each row execute function handle_new_user();
create function search_items(q text) returns table(id bigint, data jsonb) language plpgsql security definer set search_path=public as $$
declare c int; b boolean; a boolean;
begin select coins,blocked,is_admin into c,b,a from profiles where id=auth.uid();
 if c is null then raise exception 'login'; end if;
 if b then raise exception 'blocked'; end if;
 if not a then if c<1 then raise exception 'no_coins'; end if; update profiles set coins=coins-1 where id=auth.uid(); end if;
 return query select i.id,i.data from items i where i.txt ilike '%'||replace(replace(q,'%',''),'_','')||'%' limit 50;
end $$;
create function add_coins(uid uuid, n int) returns void language plpgsql security definer set search_path=public as $$
begin if not is_admin() then raise exception 'no'; end if; update profiles set coins=greatest(0,coins+n) where id=uid; end $$;
create function set_blocked(uid uuid, b boolean) returns void language plpgsql security definer set search_path=public as $$
begin if not is_admin() then raise exception 'no'; end if; update profiles set blocked=b where id=uid and not is_admin; end $$;
