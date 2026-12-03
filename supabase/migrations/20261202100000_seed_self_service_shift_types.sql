insert into public.shift_types (code,name,weight,is_active)
values
 ('PAGI','Jaga Pagi',1,true),
 ('SIANG','Jaga Siang',1,true),
 ('MALAM','Jaga Malam',1,true),
 ('ONCALL','On Call',1,true)
on conflict (code) do update set name=excluded.name, is_active=true;
