begin;
create extension if not exists pgtap with schema extensions;
select plan(14);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000000a', 'a@example.com'),
  ('00000000-0000-0000-0000-00000000000b', 'b@example.com');

set local role authenticated;
set local "request.jwt.claims" =
  '{"sub":"00000000-0000-0000-0000-00000000000a","role":"authenticated"}';

select throws_ok($$ update public.users set date_of_birth = '1990-01-01' $$, '42501', null, 'dob write denied');
select throws_ok($$ update public.users set signup_country = 'US' $$, '42501', null, 'country write denied');
select throws_ok($$ update public.users set tos_accepted_at = now() $$, '42501', null, 'tos write denied');
select throws_ok($$ update public.users set confirmed_age = true $$, '42501', null, 'age flag write denied');
select throws_ok($$ update public.users set role = 'admin' $$, '42501', null, 'role write denied');
select throws_ok($$ select date_of_birth from public.users $$, '42501', null, 'dob read denied');
select throws_ok($$ select email from public.users $$, '42501', null, 'email read denied');

select lives_ok($$ update public.users set bio = 'mine'
  where id = '00000000-0000-0000-0000-00000000000a' $$, 'own bio update runs');
update public.users set bio = 'hacked' where id = '00000000-0000-0000-0000-00000000000b';

select throws_ok($$ insert into public.places default values $$, '42501', null, 'places write denied');
select throws_ok($$ insert into public.datasets default values $$, '42501', null, 'datasets write denied');

reset role;
select is((select bio from public.users where id = '00000000-0000-0000-0000-00000000000a'),
  'mine', 'control: own bio changed');
select isnt((select bio from public.users where id = '00000000-0000-0000-0000-00000000000b'),
  'hacked', 'B bio unchanged');

update public.users set role = 'admin' where id = '00000000-0000-0000-0000-00000000000a';
set local role authenticated;

select lives_ok($$ insert into public.datasets (name, geojson_url)
  values ('t', 'https://example.com/t.geojson') $$, 'control: admin can write datasets');
select is((select count(*)::int from public.datasets where name = 't'), 1, 'admin row exists');

reset role;

select * from finish();
rollback;