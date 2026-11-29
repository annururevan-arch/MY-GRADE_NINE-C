-- MY GRADE NINE C — BTA nyata (Supabase)
-- Jalankan sekali di Supabase SQL Editor sebagai pemilik proyek.
-- Mengandalkan public.profiles(id, role, student_no) dan Supabase Auth.
begin;

create or replace function public.bta_is_teacher()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.profiles p
    where p.id = auth.uid()
      and p.role = 'guru'
      and coalesce(p.is_active, true) = true
  );
$$;

create or replace function public.bta_my_student_no()
returns integer
language sql
stable
security definer
set search_path = public
as $$
  select p.student_no
  from public.profiles p
  where p.id = auth.uid()
    and p.role in ('siswa', 'bendahara')
    and coalesce(p.is_active, true) = true
  limit 1;
$$;

revoke all on function public.bta_is_teacher() from public;
revoke all on function public.bta_my_student_no() from public;
grant execute on function public.bta_is_teacher() to authenticated;
grant execute on function public.bta_my_student_no() to authenticated;

create table if not exists public.bta_daily_records (
  id uuid primary key default gen_random_uuid(),
  student_no integer not null,
  activity_date date not null,
  duha_done boolean not null default false,
  quran_reading_done boolean not null default false,
  memorization_done boolean not null default false,
  quran_surah text,
  quran_last_ayah integer,
  memorization_surah text,
  teacher_note text,
  created_by uuid not null default auth.uid(),
  updated_by uuid not null default auth.uid(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint bta_daily_student_date_unique unique (student_no, activity_date),
  constraint bta_daily_ayah_positive check (quran_last_ayah is null or quran_last_ayah > 0)
);

create table if not exists public.bta_exam_records (
  id uuid primary key default gen_random_uuid(),
  student_no integer not null,
  exam_type text not null check (exam_type in (
    'salat_wajib','salat_jenazah','wudhu','tayamum',
    'quran_reading','hafalan_al_ala','hafalan_spin'
  )),
  exam_date date not null,
  completed boolean not null default false,
  score numeric(5,2),
  spin_surah text,
  teacher_note text,
  created_by uuid not null default auth.uid(),
  updated_by uuid not null default auth.uid(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint bta_exam_student_type_date_unique unique (student_no, exam_type, exam_date),
  constraint bta_exam_score_range check (score is null or (score >= 0 and score <= 100))
);

create table if not exists public.bta_audit_log (
  id bigint generated always as identity primary key,
  student_no integer not null,
  record_type text not null check (record_type in ('daily','exam')),
  record_id uuid not null,
  action text not null check (action in ('INSERT','UPDATE')),
  old_data jsonb,
  new_data jsonb,
  changed_by uuid default auth.uid(),
  changed_at timestamptz not null default now()
);

create index if not exists bta_daily_date_idx on public.bta_daily_records(activity_date desc);
create index if not exists bta_exam_date_idx on public.bta_exam_records(exam_date desc);
create index if not exists bta_audit_student_time_idx on public.bta_audit_log(student_no, changed_at desc);

create or replace function public.bta_touch_and_audit()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_student_no integer;
  v_record_id uuid;
  v_old jsonb;
  v_new jsonb;
  v_type text := tg_argv[0];
begin
  if tg_op = 'UPDATE' then
    new.updated_at := now();
    new.updated_by := auth.uid();
    v_student_no := new.student_no;
    v_record_id := new.id;
    v_old := to_jsonb(old);
    v_new := to_jsonb(new);
  else
    v_student_no := new.student_no;
    v_record_id := new.id;
    v_new := to_jsonb(new);
  end if;

  insert into public.bta_audit_log(student_no, record_type, record_id, action, old_data, new_data, changed_by)
  values (v_student_no, v_type, v_record_id, tg_op, v_old, v_new, auth.uid());

  if tg_op = 'DELETE' then
    return old;
  end if;
  return new;
end;
$$;

drop trigger if exists bta_daily_audit on public.bta_daily_records;
create trigger bta_daily_audit
before insert or update on public.bta_daily_records
for each row execute function public.bta_touch_and_audit('daily');

drop trigger if exists bta_exam_audit on public.bta_exam_records;
create trigger bta_exam_audit
before insert or update on public.bta_exam_records
for each row execute function public.bta_touch_and_audit('exam');

alter table public.bta_daily_records enable row level security;
alter table public.bta_exam_records enable row level security;
alter table public.bta_audit_log enable row level security;

drop policy if exists bta_daily_teacher_read on public.bta_daily_records;
create policy bta_daily_teacher_read on public.bta_daily_records
for select to authenticated using (public.bta_is_teacher());
drop policy if exists bta_daily_student_read on public.bta_daily_records;
create policy bta_daily_student_read on public.bta_daily_records
for select to authenticated using (student_no = public.bta_my_student_no());
drop policy if exists bta_daily_teacher_insert on public.bta_daily_records;
create policy bta_daily_teacher_insert on public.bta_daily_records
for insert to authenticated with check (public.bta_is_teacher());
drop policy if exists bta_daily_teacher_update on public.bta_daily_records;
create policy bta_daily_teacher_update on public.bta_daily_records
for update to authenticated using (public.bta_is_teacher()) with check (public.bta_is_teacher());

drop policy if exists bta_exam_teacher_read on public.bta_exam_records;
create policy bta_exam_teacher_read on public.bta_exam_records
for select to authenticated using (public.bta_is_teacher());
drop policy if exists bta_exam_student_read on public.bta_exam_records;
create policy bta_exam_student_read on public.bta_exam_records
for select to authenticated using (student_no = public.bta_my_student_no());
drop policy if exists bta_exam_teacher_insert on public.bta_exam_records;
create policy bta_exam_teacher_insert on public.bta_exam_records
for insert to authenticated with check (public.bta_is_teacher());
drop policy if exists bta_exam_teacher_update on public.bta_exam_records;
create policy bta_exam_teacher_update on public.bta_exam_records
for update to authenticated using (public.bta_is_teacher()) with check (public.bta_is_teacher());

drop policy if exists bta_audit_teacher_read on public.bta_audit_log;
create policy bta_audit_teacher_read on public.bta_audit_log
for select to authenticated using (public.bta_is_teacher());
drop policy if exists bta_audit_student_read on public.bta_audit_log;
create policy bta_audit_student_read on public.bta_audit_log
for select to authenticated using (student_no = public.bta_my_student_no());

grant select, insert, update on public.bta_daily_records to authenticated;
grant select, insert, update on public.bta_exam_records to authenticated;
grant select on public.bta_audit_log to authenticated;
grant usage, select on sequence public.bta_audit_log_id_seq to authenticated;

commit;
