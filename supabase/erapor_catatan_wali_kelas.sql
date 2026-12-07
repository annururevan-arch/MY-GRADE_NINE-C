-- E-Rapor: Catatan Wali Kelas
-- Jalankan sekali di Supabase SQL Editor pada project MY GRADE NINE C.
-- Akses tabel catatan dibatasi hanya untuk akun profiles.role = 'guru'.

create or replace function public.is_active_guru()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.profiles p
    where p.id = auth.uid()
      and p.role = 'guru'
      and coalesce(p.is_active, true) = true
  );
$$;

revoke all on function public.is_active_guru() from public;
grant execute on function public.is_active_guru() to authenticated;

-- Guru perlu memilih siswa dari daftar profil. Siswa tetap hanya dapat membaca profilnya sendiri.
drop policy if exists "Guru can view student profiles for e-rapor" on public.profiles;
create policy "Guru can view student profiles for e-rapor"
on public.profiles
for select
to authenticated
using (id = auth.uid() or public.is_active_guru());

create table if not exists public.report_card_notes (
  id uuid primary key default gen_random_uuid(),
  student_profile_id uuid not null references public.profiles(id) on delete cascade,
  teacher_id uuid not null references auth.users(id) on delete restrict,
  academic_year text not null,
  semester text not null check (semester in ('ganjil', 'genap')),
  overall_rating text not null check (overall_rating in ('Sangat Baik', 'Baik', 'Perlu Bimbingan')),
  strengths text[] not null default '{}',
  improvements text[] not null default '{}',
  note_mode text not null default 'auto' check (note_mode in ('auto', 'manual')),
  note_text text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint report_card_notes_student_period_unique
    unique (student_profile_id, academic_year, semester)
);

create index if not exists report_card_notes_period_idx
  on public.report_card_notes (academic_year, semester);

alter table public.report_card_notes enable row level security;

revoke all on table public.report_card_notes from anon, authenticated;
grant select, insert, update, delete on table public.report_card_notes to authenticated;

drop policy if exists "Only active guru can manage e-rapor notes" on public.report_card_notes;
create policy "Only active guru can manage e-rapor notes"
on public.report_card_notes
for all
to authenticated
using (public.is_active_guru())
with check (public.is_active_guru() and teacher_id = auth.uid());

-- Pastikan timestamp pembaruan selalu mengikuti perubahan data.
create or replace function public.set_report_card_notes_updated_at()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists report_card_notes_updated_at on public.report_card_notes;
create trigger report_card_notes_updated_at
before update on public.report_card_notes
for each row execute function public.set_report_card_notes_updated_at();
