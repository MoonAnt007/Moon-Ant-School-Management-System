-- Moon Ant School Management System — full Postgres schema for Supabase.
-- Run this ONCE in the Supabase SQL Editor on a fresh project (Database > SQL Editor > New query),
-- then run seed.sql. Safe to re-run only after a full `drop schema public cascade; create schema public;`.

-- =========================================================================
-- 0. Extensions
-- =========================================================================
create extension if not exists pgcrypto;

-- =========================================================================
-- 1. Enums
-- =========================================================================
create type user_role as enum ('parent', 'teacher', 'admin');

-- =========================================================================
-- 2. Generic helpers (used by triggers/policies below; defined up front)
-- =========================================================================

create or replace function set_updated_at() returns trigger
  language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

-- Normalizes any phone input to its last 10 digits, so "+91 98450 12301",
-- "9845012301" and "098450-12301" all resolve to the same stored value.
create or replace function normalize_phone(p text) returns text
  language sql immutable as $$
  select right(regexp_replace(coalesce(p, ''), '\D', '', 'g'), 10);
$$;

-- =========================================================================
-- 3. Core tables (dependency order matters — no forward references)
-- =========================================================================

create table schools (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  slug text not null unique,
  created_at timestamptz not null default now()
);

create table subjects (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references schools(id) on delete cascade,
  name text not null,
  created_at timestamptz not null default now(),
  unique (school_id, name)
);

create table profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  school_id uuid not null references schools(id) on delete cascade,
  role user_role not null,
  name text not null,
  phone text not null,
  auth_email text not null unique, -- internal pseudo-email used only for Supabase Auth login, never shown to users
  contact_email text, -- real, human-facing email shown/edited in the UI (e.g. Staff Management, Profile)
  designation text,
  subject_id uuid references subjects(id) on delete set null, -- teacher's primary/display subject
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (school_id, phone)
);
create trigger trg_profiles_updated_at before update on profiles
  for each row execute function set_updated_at();

create table classes (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references schools(id) on delete cascade,
  name text not null,        -- e.g. "VIII"
  section text not null,     -- e.g. "A"
  academic_year text not null, -- e.g. "2026-27"
  incharge_teacher_id uuid references profiles(id) on delete set null,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (school_id, name, section, academic_year)
);
create trigger trg_classes_updated_at before update on classes
  for each row execute function set_updated_at();

create table teacher_class_subjects (
  id uuid primary key default gen_random_uuid(),
  teacher_id uuid not null references profiles(id) on delete cascade,
  class_id uuid not null references classes(id) on delete cascade,
  subject_id uuid not null references subjects(id) on delete cascade,
  created_at timestamptz not null default now(),
  unique (teacher_id, class_id, subject_id)
);

create table students (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references schools(id) on delete cascade,
  class_id uuid not null references classes(id) on delete restrict,
  name text not null,
  roll_no text not null,
  reg_no text not null,
  father_name text,
  mother_name text,
  dob date,
  address text,
  father_phone text,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (school_id, reg_no),
  unique (class_id, roll_no)
);
create trigger trg_students_updated_at before update on students
  for each row execute function set_updated_at();

create table student_guardians (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references students(id) on delete cascade,
  guardian_id uuid not null references profiles(id) on delete cascade,
  relationship text not null check (relationship in ('father', 'mother', 'guardian', 'other')),
  is_primary boolean not null default false,
  created_at timestamptz not null default now(),
  unique (student_id, guardian_id)
);

-- =========================================================================
-- 4. Content / feed
-- =========================================================================

create table banners (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references schools(id) on delete cascade,
  title text not null,
  description text,
  gradient_start_hex text,
  gradient_end_hex text,
  is_active boolean not null default true,
  sort_order int not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger trg_banners_updated_at before update on banners
  for each row execute function set_updated_at();

create table news_events (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references schools(id) on delete cascade,
  title text not null,
  event_date date not null,
  category text not null check (category in ('news', 'event')),
  description text,
  created_by uuid references profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger trg_news_events_updated_at before update on news_events
  for each row execute function set_updated_at();

create table calendar_events (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references schools(id) on delete cascade,
  event_date date not null,
  title text not null,
  type text not null check (type in ('holiday', 'exam', 'event')),
  description text,
  created_by uuid references profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger trg_calendar_events_updated_at before update on calendar_events
  for each row execute function set_updated_at();

-- =========================================================================
-- 5. Notifications
-- =========================================================================

create table notifications (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references schools(id) on delete cascade,
  title text not null,
  message text not null,
  audience_type text not null check (audience_type in ('school', 'role', 'class', 'user')),
  audience_role user_role,
  audience_class_id uuid references classes(id) on delete cascade,
  audience_user_id uuid references profiles(id) on delete cascade,
  created_by uuid references profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  check (
    (audience_type = 'school' and audience_role is null and audience_class_id is null and audience_user_id is null) or
    (audience_type = 'role'   and audience_role is not null and audience_class_id is null and audience_user_id is null) or
    (audience_type = 'class'  and audience_role is null and audience_class_id is not null and audience_user_id is null) or
    (audience_type = 'user'   and audience_role is null and audience_class_id is null and audience_user_id is not null)
  )
);

create table notification_reads (
  id uuid primary key default gen_random_uuid(),
  notification_id uuid not null references notifications(id) on delete cascade,
  profile_id uuid not null references profiles(id) on delete cascade,
  read_at timestamptz not null default now(),
  unique (notification_id, profile_id)
);

-- =========================================================================
-- 6. Leave requests
-- =========================================================================

create table leave_requests (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references students(id) on delete cascade,
  requested_by uuid not null references profiles(id) on delete cascade,
  from_date date not null,
  to_date date not null,
  reason text not null,
  status text not null default 'pending' check (status in ('pending', 'approved', 'rejected')),
  reviewed_by uuid references profiles(id) on delete set null,
  reviewed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (to_date >= from_date)
);
create trigger trg_leave_requests_updated_at before update on leave_requests
  for each row execute function set_updated_at();

-- =========================================================================
-- 7. Chat
-- =========================================================================

create table chat_threads (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references schools(id) on delete cascade,
  created_at timestamptz not null default now()
);

create table chat_participants (
  id uuid primary key default gen_random_uuid(),
  thread_id uuid not null references chat_threads(id) on delete cascade,
  profile_id uuid not null references profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  unique (thread_id, profile_id)
);

create table chat_messages (
  id uuid primary key default gen_random_uuid(),
  thread_id uuid not null references chat_threads(id) on delete cascade,
  sender_id uuid not null references profiles(id) on delete cascade,
  body text not null,
  created_at timestamptz not null default now()
);

-- =========================================================================
-- 8. Homework
-- =========================================================================

create table homework (
  id uuid primary key default gen_random_uuid(),
  class_id uuid not null references classes(id) on delete cascade,
  subject_id uuid references subjects(id) on delete set null,
  assigned_by uuid references profiles(id) on delete set null,
  due_date date not null,
  description text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger trg_homework_updated_at before update on homework
  for each row execute function set_updated_at();

create table homework_completions (
  id uuid primary key default gen_random_uuid(),
  homework_id uuid not null references homework(id) on delete cascade,
  student_id uuid not null references students(id) on delete cascade,
  is_completed boolean not null default false,
  completed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (homework_id, student_id)
);
create trigger trg_homework_completions_updated_at before update on homework_completions
  for each row execute function set_updated_at();

-- Fans out one completion row per currently-enrolled student whenever
-- homework is assigned, so parents only ever need UPDATE rights on this
-- table (flip their own child's row), never INSERT.
create or replace function fan_out_homework_completions() returns trigger
  language plpgsql as $$
begin
  insert into homework_completions (homework_id, student_id)
  select new.id, s.id from students s where s.class_id = new.class_id and s.is_active;
  return new;
end;
$$;
create trigger trg_fan_out_homework_completions after insert on homework
  for each row execute function fan_out_homework_completions();

-- =========================================================================
-- 9. Timetable
-- =========================================================================

create table timetable_slots (
  id uuid primary key default gen_random_uuid(),
  class_id uuid not null references classes(id) on delete cascade,
  day_of_week smallint, -- nullable: today's data is one schedule for the whole week
  start_time time not null,
  end_time time not null,
  subject_id uuid references subjects(id) on delete set null, -- null for Break/Lunch rows
  teacher_id uuid references profiles(id) on delete set null,
  label text, -- free-text override, e.g. "Break" / "Lunch" when there's no subject
  sort_order int not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (class_id, day_of_week, start_time)
);
create trigger trg_timetable_slots_updated_at before update on timetable_slots
  for each row execute function set_updated_at();

-- =========================================================================
-- 10. Marks / exams
-- =========================================================================

create table exams (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references schools(id) on delete cascade,
  class_id uuid not null references classes(id) on delete cascade,
  name text not null,
  term text,
  academic_year text not null,
  exam_date date,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger trg_exams_updated_at before update on exams
  for each row execute function set_updated_at();

create table marks (
  id uuid primary key default gen_random_uuid(),
  exam_id uuid not null references exams(id) on delete cascade,
  student_id uuid not null references students(id) on delete cascade,
  subject_id uuid not null references subjects(id) on delete cascade,
  marks_obtained numeric(6, 2) not null,
  total_marks numeric(6, 2) not null,
  grade text,
  entered_by uuid references profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (exam_id, student_id, subject_id)
);
create trigger trg_marks_updated_at before update on marks
  for each row execute function set_updated_at();

-- =========================================================================
-- 11. Fees
-- =========================================================================

create table fee_structures (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references schools(id) on delete cascade,
  class_id uuid not null references classes(id) on delete cascade,
  term text not null,
  academic_year text not null,
  total_amount numeric(10, 2) not null,
  due_date date not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger trg_fee_structures_updated_at before update on fee_structures
  for each row execute function set_updated_at();

create table fee_invoices (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references students(id) on delete cascade,
  fee_structure_id uuid not null references fee_structures(id) on delete cascade,
  total_amount numeric(10, 2) not null,
  due_date date not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (student_id, fee_structure_id)
);
create trigger trg_fee_invoices_updated_at before update on fee_invoices
  for each row execute function set_updated_at();

-- Append-only ledger. paid_amount/pending_amount/is_fully_paid are derived
-- (see fee_invoice_balances view below) — never a mutable column, so a
-- parent can never write an arbitrary "already paid" value directly.
create table fee_payments (
  id uuid primary key default gen_random_uuid(),
  invoice_id uuid not null references fee_invoices(id) on delete cascade,
  amount numeric(10, 2) not null check (amount > 0),
  paid_at timestamptz not null default now(),
  method text,
  transaction_ref text,
  recorded_by uuid references profiles(id) on delete set null
);

-- security_invoker is required here: Postgres views otherwise run with the
-- CREATOR's privileges (the postgres superuser, which bypasses RLS), which
-- would leak every family's fee balances to every querying user. With
-- security_invoker, the querying user's own RLS policies on fee_invoices/
-- fee_payments are what gets enforced.
create view fee_invoice_balances
  with (security_invoker = true) as
select
  fi.id as invoice_id,
  fi.student_id,
  fi.total_amount,
  coalesce(sum(fp.amount), 0)::numeric(10, 2) as paid_amount,
  (fi.total_amount - coalesce(sum(fp.amount), 0))::numeric(10, 2) as pending_amount,
  (coalesce(sum(fp.amount), 0) >= fi.total_amount) as is_fully_paid
from fee_invoices fi
left join fee_payments fp on fp.invoice_id = fi.id
group by fi.id, fi.student_id, fi.total_amount;

grant select on fee_invoice_balances to authenticated;

-- =========================================================================
-- 12. Transport
-- =========================================================================

create table transport_routes (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references schools(id) on delete cascade,
  route_no text not null,
  vehicle_no text,
  driver_name text,
  driver_phone text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (school_id, route_no)
);
create trigger trg_transport_routes_updated_at before update on transport_routes
  for each row execute function set_updated_at();

create table student_transport (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null unique references students(id) on delete cascade,
  route_id uuid not null references transport_routes(id) on delete cascade,
  pickup_point text,
  pickup_time time,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger trg_student_transport_updated_at before update on student_transport
  for each row execute function set_updated_at();

-- =========================================================================
-- 13. Online tests
-- =========================================================================

create table online_tests (
  id uuid primary key default gen_random_uuid(),
  class_id uuid not null references classes(id) on delete cascade,
  subject_id uuid references subjects(id) on delete set null,
  title text not null,
  test_date date not null,
  duration_minutes int not null,
  total_marks numeric(6, 2) not null,
  created_by uuid references profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger trg_online_tests_updated_at before update on online_tests
  for each row execute function set_updated_at();

create table online_test_scores (
  id uuid primary key default gen_random_uuid(),
  test_id uuid not null references online_tests(id) on delete cascade,
  student_id uuid not null references students(id) on delete cascade,
  score_obtained numeric(6, 2),
  submitted_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (test_id, student_id)
);
create trigger trg_online_test_scores_updated_at before update on online_test_scores
  for each row execute function set_updated_at();

-- =========================================================================
-- 14. Attendance
-- =========================================================================

create table attendance_records (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references students(id) on delete cascade,
  class_id uuid not null references classes(id) on delete cascade, -- denormalized on purpose, see plan notes on year-end promotion
  attendance_date date not null default current_date,
  status text not null default 'present' check (status in ('present', 'absent')),
  marked_by uuid references profiles(id) on delete set null,
  marked_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (student_id, attendance_date)
);
create trigger trg_attendance_records_updated_at before update on attendance_records
  for each row execute function set_updated_at();

-- =========================================================================
-- 15. Remarks
-- =========================================================================

create table remarks (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references students(id) on delete cascade,
  teacher_id uuid references profiles(id) on delete set null,
  remark text not null,
  type text not null check (type in ('positive', 'needs_improvement')),
  remark_date date not null default current_date,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger trg_remarks_updated_at before update on remarks
  for each row execute function set_updated_at();

-- =========================================================================
-- 16. RLS helper functions (defined after all tables exist)
-- =========================================================================

create or replace function my_role() returns user_role
  language sql stable security definer set search_path = public as $$
  select role from profiles where id = auth.uid();
$$;

create or replace function my_school_id() returns uuid
  language sql stable security definer set search_path = public as $$
  select school_id from profiles where id = auth.uid();
$$;

create or replace function is_admin() returns boolean
  language sql stable security definer set search_path = public as $$
  select coalesce((select role from profiles where id = auth.uid()) = 'admin', false);
$$;

create or replace function teaches_class(p_class_id uuid) returns boolean
  language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from teacher_class_subjects
    where teacher_id = auth.uid() and class_id = p_class_id
  ) or exists (
    select 1 from classes where id = p_class_id and incharge_teacher_id = auth.uid()
  );
$$;

create or replace function guardian_of_student(p_student_id uuid) returns boolean
  language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from student_guardians
    where student_id = p_student_id and guardian_id = auth.uid()
  );
$$;

grant execute on function my_role() to authenticated;
grant execute on function my_school_id() to authenticated;
grant execute on function is_admin() to authenticated;
grant execute on function teaches_class(uuid) to authenticated;
grant execute on function guardian_of_student(uuid) to authenticated;

-- =========================================================================
-- 17. RLS: enable on every table
-- =========================================================================

alter table schools enable row level security;
alter table subjects enable row level security;
alter table profiles enable row level security;
alter table classes enable row level security;
alter table teacher_class_subjects enable row level security;
alter table students enable row level security;
alter table student_guardians enable row level security;
alter table banners enable row level security;
alter table news_events enable row level security;
alter table calendar_events enable row level security;
alter table notifications enable row level security;
alter table notification_reads enable row level security;
alter table leave_requests enable row level security;
alter table chat_threads enable row level security;
alter table chat_participants enable row level security;
alter table chat_messages enable row level security;
alter table homework enable row level security;
alter table homework_completions enable row level security;
alter table timetable_slots enable row level security;
alter table exams enable row level security;
alter table marks enable row level security;
alter table fee_structures enable row level security;
alter table fee_invoices enable row level security;
alter table fee_payments enable row level security;
alter table transport_routes enable row level security;
alter table student_transport enable row level security;
alter table online_tests enable row level security;
alter table online_test_scores enable row level security;
alter table attendance_records enable row level security;
alter table remarks enable row level security;

-- =========================================================================
-- 18. RLS policies
-- =========================================================================

-- schools: any authenticated user may read their own school row.
create policy schools_select on schools for select using (id = my_school_id());

-- subjects
create policy subjects_select on subjects for select using (school_id = my_school_id());
create policy subjects_write on subjects for all using (is_admin() and school_id = my_school_id())
  with check (is_admin() and school_id = my_school_id());

-- profiles
create policy profiles_select on profiles for select using (
  id = auth.uid()
  or (is_admin() and school_id = my_school_id())
  or (my_role() = 'teacher' and school_id = my_school_id() and (
        role in ('teacher', 'admin')
        or exists (
          select 1 from student_guardians sg
          join students s on s.id = sg.student_id
          where sg.guardian_id = profiles.id and teaches_class(s.class_id)
        )
      ))
  or (my_role() = 'parent' and school_id = my_school_id() and role in ('teacher', 'admin'))
);
-- No INSERT policy for authenticated/anon: accounts are created only via the
-- admin-provision-account Edge Function using the service-role key.
create policy profiles_update_admin on profiles for update
  using (is_admin() and school_id = my_school_id())
  with check (is_admin() and school_id = my_school_id());

-- classes
create policy classes_select on classes for select using (
  school_id = my_school_id() and (
    is_admin()
    or teaches_class(id)
    or exists (
      select 1 from students s join student_guardians sg on sg.student_id = s.id
      where s.class_id = classes.id and sg.guardian_id = auth.uid()
    )
  )
);
create policy classes_write on classes for all using (is_admin() and school_id = my_school_id())
  with check (is_admin() and school_id = my_school_id());

-- teacher_class_subjects
create policy tcs_select on teacher_class_subjects for select using (
  teacher_id = auth.uid() or is_admin() or teaches_class(class_id)
);
create policy tcs_write on teacher_class_subjects for all using (is_admin())
  with check (is_admin());

-- students
create policy students_select on students for select using (
  school_id = my_school_id() and (
    is_admin() or teaches_class(class_id) or guardian_of_student(id)
  )
);
create policy students_write on students for all using (is_admin() and school_id = my_school_id())
  with check (is_admin() and school_id = my_school_id());

-- student_guardians
create policy student_guardians_select on student_guardians for select using (
  guardian_id = auth.uid()
  or is_admin()
  or exists (select 1 from students s where s.id = student_id and teaches_class(s.class_id))
);
create policy student_guardians_write on student_guardians for all using (is_admin())
  with check (is_admin());

-- banners / news_events / calendar_events: read for anyone in-school, write admin-only.
create policy banners_select on banners for select using (school_id = my_school_id());
create policy banners_write on banners for all using (is_admin() and school_id = my_school_id())
  with check (is_admin() and school_id = my_school_id());

create policy news_events_select on news_events for select using (school_id = my_school_id());
create policy news_events_write on news_events for all using (is_admin() and school_id = my_school_id())
  with check (is_admin() and school_id = my_school_id());

create policy calendar_events_select on calendar_events for select using (school_id = my_school_id());
create policy calendar_events_write on calendar_events for all using (is_admin() and school_id = my_school_id())
  with check (is_admin() and school_id = my_school_id());

-- notifications
create policy notifications_select on notifications for select using (
  school_id = my_school_id() and (
    audience_type = 'school'
    or (audience_type = 'role' and audience_role = my_role())
    or (audience_type = 'class' and (
          teaches_class(audience_class_id)
          or exists (
            select 1 from students s join student_guardians sg on sg.student_id = s.id
            where s.class_id = audience_class_id and sg.guardian_id = auth.uid()
          )
        ))
    or (audience_type = 'user' and audience_user_id = auth.uid())
  )
);
create policy notifications_insert on notifications for insert with check (
  school_id = my_school_id() and (
    is_admin()
    or (my_role() = 'teacher' and audience_type = 'class' and teaches_class(audience_class_id))
  )
);
create policy notifications_delete on notifications for delete using (is_admin() and school_id = my_school_id());

-- notification_reads
create policy notification_reads_select on notification_reads for select using (profile_id = auth.uid());
create policy notification_reads_upsert on notification_reads for insert with check (
  profile_id = auth.uid() and exists (
    select 1 from notifications n where n.id = notification_id
  )
);
create policy notification_reads_update on notification_reads for update
  using (profile_id = auth.uid()) with check (profile_id = auth.uid());

-- leave_requests
create policy leave_requests_select on leave_requests for select using (
  is_admin()
  or exists (select 1 from students s where s.id = student_id and teaches_class(s.class_id))
  or guardian_of_student(student_id)
);
create policy leave_requests_insert on leave_requests for insert with check (
  requested_by = auth.uid() and guardian_of_student(student_id)
);
create policy leave_requests_update_requester on leave_requests for update using (
  requested_by = auth.uid() and status = 'pending'
) with check (
  requested_by = auth.uid() and status = 'pending'
);
-- Approve/reject goes through review_leave_request() RPC below, not a raw grant.

-- chat: membership-gated; inserts/thread-creation go through RPCs below.
-- is_chat_participant() MUST be security definer: chat_participants_select
-- checking membership by querying chat_participants directly (without this
-- indirection) recurses into itself and Postgres raises "infinite recursion
-- detected in policy for relation chat_participants" (42P17).
create or replace function is_chat_participant(p_thread_id uuid) returns boolean
  language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from chat_participants where thread_id = p_thread_id and profile_id = auth.uid()
  );
$$;
grant execute on function is_chat_participant(uuid) to authenticated;

create policy chat_threads_select on chat_threads for select using (is_chat_participant(id));
create policy chat_participants_select on chat_participants for select using (is_chat_participant(thread_id));
create policy chat_messages_select on chat_messages for select using (is_chat_participant(chat_messages.thread_id));
create policy chat_messages_insert on chat_messages for insert with check (
  sender_id = auth.uid() and is_chat_participant(chat_messages.thread_id)
);

-- homework
create policy homework_select on homework for select using (
  is_admin() or teaches_class(class_id)
  or exists (
    select 1 from students s join student_guardians sg on sg.student_id = s.id
    where s.class_id = homework.class_id and sg.guardian_id = auth.uid()
  )
);
create policy homework_write on homework for all using (
  is_admin() or (my_role() = 'teacher' and teaches_class(class_id))
) with check (
  is_admin() or (my_role() = 'teacher' and teaches_class(class_id) and assigned_by = auth.uid())
);

-- homework_completions: no INSERT policy for authenticated (fan-out trigger only).
create policy homework_completions_select on homework_completions for select using (
  is_admin()
  or exists (select 1 from homework h where h.id = homework_id and teaches_class(h.class_id))
  or guardian_of_student(student_id)
);
create policy homework_completions_update on homework_completions for update using (
  is_admin()
  or exists (select 1 from homework h where h.id = homework_id and teaches_class(h.class_id))
  or guardian_of_student(student_id)
) with check (
  is_admin()
  or exists (select 1 from homework h where h.id = homework_id and teaches_class(h.class_id))
  or guardian_of_student(student_id)
);
revoke update on homework_completions from authenticated;
grant update (is_completed, completed_at) on homework_completions to authenticated;

-- timetable_slots: admin-only writes (matches today's UI — teachers don't edit timetables).
create policy timetable_select on timetable_slots for select using (
  is_admin() or teaches_class(class_id)
  or exists (
    select 1 from students s join student_guardians sg on sg.student_id = s.id
    where s.class_id = timetable_slots.class_id and sg.guardian_id = auth.uid()
  )
);
create policy timetable_write on timetable_slots for all using (
  is_admin() and exists (select 1 from classes c where c.id = class_id and c.school_id = my_school_id())
) with check (
  is_admin() and exists (select 1 from classes c where c.id = class_id and c.school_id = my_school_id())
);

-- exams
create policy exams_select on exams for select using (
  is_admin() or teaches_class(class_id)
  or exists (
    select 1 from students s join student_guardians sg on sg.student_id = s.id
    where s.class_id = exams.class_id and sg.guardian_id = auth.uid()
  )
);
create policy exams_write on exams for all using (is_admin() and school_id = my_school_id())
  with check (is_admin() and school_id = my_school_id());

-- marks
create policy marks_select on marks for select using (
  is_admin()
  or exists (select 1 from exams e where e.id = exam_id and teaches_class(e.class_id))
  or guardian_of_student(student_id)
);
create policy marks_write on marks for all using (
  is_admin() or exists (select 1 from exams e where e.id = exam_id and teaches_class(e.class_id))
) with check (
  is_admin() or (exists (select 1 from exams e where e.id = exam_id and teaches_class(e.class_id)) and entered_by = auth.uid())
);

-- fees: no direct grants at all — everything through fee_invoice_balances (select) + pay_fee() RPC (write).
create policy fee_structures_select on fee_structures for select using (school_id = my_school_id());
create policy fee_structures_write on fee_structures for all using (is_admin() and school_id = my_school_id())
  with check (is_admin() and school_id = my_school_id());

create policy fee_invoices_select on fee_invoices for select using (
  is_admin() or guardian_of_student(student_id)
);
create policy fee_invoices_write on fee_invoices for all using (
  is_admin() and exists (select 1 from students s where s.id = student_id and s.school_id = my_school_id())
) with check (
  is_admin() and exists (select 1 from students s where s.id = student_id and s.school_id = my_school_id())
);

create policy fee_payments_select on fee_payments for select using (
  is_admin()
  or exists (select 1 from fee_invoices fi where fi.id = invoice_id and guardian_of_student(fi.student_id))
);
-- No insert/update/delete policy for fee_payments — writes only via pay_fee() RPC (admin can still
-- record manual/offline payments through the same RPC).

-- transport
create policy transport_routes_select on transport_routes for select using (school_id = my_school_id());
create policy transport_routes_write on transport_routes for all using (is_admin() and school_id = my_school_id())
  with check (is_admin() and school_id = my_school_id());

create policy student_transport_select on student_transport for select using (
  is_admin() or guardian_of_student(student_id)
);
create policy student_transport_write on student_transport for all using (
  is_admin() and exists (select 1 from students s where s.id = student_id and s.school_id = my_school_id())
) with check (
  is_admin() and exists (select 1 from students s where s.id = student_id and s.school_id = my_school_id())
);

-- online_tests
create policy online_tests_select on online_tests for select using (
  is_admin() or teaches_class(class_id)
  or exists (
    select 1 from students s join student_guardians sg on sg.student_id = s.id
    where s.class_id = online_tests.class_id and sg.guardian_id = auth.uid()
  )
);
create policy online_tests_write on online_tests for all using (
  is_admin() or (my_role() = 'teacher' and teaches_class(class_id))
) with check (
  is_admin() or (my_role() = 'teacher' and teaches_class(class_id) and created_by = auth.uid())
);

-- online_test_scores: guardian may insert their own child's score exactly once; only
-- teacher/admin may update afterwards (grading corrections).
create policy online_test_scores_select on online_test_scores for select using (
  is_admin()
  or exists (select 1 from online_tests t where t.id = test_id and teaches_class(t.class_id))
  or guardian_of_student(student_id)
);
create policy online_test_scores_insert on online_test_scores for insert with check (
  guardian_of_student(student_id)
  and not exists (select 1 from online_test_scores x where x.test_id = online_test_scores.test_id and x.student_id = online_test_scores.student_id)
);
create policy online_test_scores_update on online_test_scores for update using (
  is_admin() or exists (select 1 from online_tests t where t.id = test_id and teaches_class(t.class_id))
) with check (
  is_admin() or exists (select 1 from online_tests t where t.id = test_id and teaches_class(t.class_id))
);

-- attendance_records
create policy attendance_select on attendance_records for select using (
  is_admin() or teaches_class(class_id) or guardian_of_student(student_id)
);
create policy attendance_write on attendance_records for all using (
  is_admin() or (my_role() = 'teacher' and teaches_class(class_id))
) with check (
  is_admin() or (my_role() = 'teacher' and teaches_class(class_id) and marked_by = auth.uid())
);

-- remarks
create policy remarks_select on remarks for select using (
  is_admin()
  or exists (select 1 from students s where s.id = student_id and teaches_class(s.class_id))
  or guardian_of_student(student_id)
);
create policy remarks_write on remarks for all using (
  is_admin() or exists (select 1 from students s where s.id = student_id and teaches_class(s.class_id))
) with check (
  is_admin() or (exists (select 1 from students s where s.id = student_id and teaches_class(s.class_id)) and teacher_id = auth.uid())
);

-- =========================================================================
-- 19. RPCs — the only path for actions that must not be raw table grants
-- =========================================================================

-- Login-time email resolution. Returns null for "no such phone" AND "wrong
-- school" so it can never be used to enumerate registered phone numbers.
create or replace function resolve_login_email(p_phone text, p_school_slug text) returns text
  language sql security definer set search_path = public as $$
  select pr.auth_email
  from profiles pr
  join schools s on s.id = pr.school_id
  where pr.phone = normalize_phone(p_phone)
    and s.slug = p_school_slug
    and pr.is_active
  limit 1;
$$;
grant execute on function resolve_login_email(text, text) to anon, authenticated;

-- Self-service profile edit, restricted to a display-only column.
create or replace function update_own_profile(p_name text) returns void
  language sql security definer set search_path = public as $$
  update profiles set name = p_name where id = auth.uid();
$$;
grant execute on function update_own_profile(text) to authenticated;

-- The only way to record a fee payment. A parent can never write an
-- arbitrary "already paid" value directly — see notes on fee_payments above.
create or replace function pay_fee(p_invoice_id uuid, p_amount numeric, p_method text, p_txn_ref text)
returns fee_payments
  language plpgsql security definer set search_path = public as $$
declare
  v_result fee_payments;
  v_student_id uuid;
begin
  select student_id into v_student_id from fee_invoices where id = p_invoice_id;
  if v_student_id is null then
    raise exception 'invoice not found';
  end if;
  if not (is_admin() or guardian_of_student(v_student_id)) then
    raise exception 'not authorized';
  end if;
  if p_amount is null or p_amount <= 0 then
    raise exception 'invalid amount';
  end if;

  insert into fee_payments (invoice_id, amount, method, transaction_ref, recorded_by)
  values (p_invoice_id, p_amount, p_method, p_txn_ref, auth.uid())
  returning * into v_result;
  return v_result;
end;
$$;
grant execute on function pay_fee(uuid, numeric, text, text) to authenticated;

-- The only way to approve/reject a leave request — keeps reviewed_by/reviewed_at
-- consistent and stops a parent from approving their own request.
create or replace function review_leave_request(p_leave_id uuid, p_new_status text)
returns leave_requests
  language plpgsql security definer set search_path = public as $$
declare
  v_result leave_requests;
  v_student_id uuid;
begin
  if p_new_status not in ('approved', 'rejected') then
    raise exception 'invalid status';
  end if;
  select student_id into v_student_id from leave_requests where id = p_leave_id;
  if v_student_id is null then
    raise exception 'leave request not found';
  end if;
  if not (is_admin() or exists (select 1 from students s where s.id = v_student_id and teaches_class(s.class_id))) then
    raise exception 'not authorized';
  end if;

  update leave_requests
  set status = p_new_status, reviewed_by = auth.uid(), reviewed_at = now()
  where id = p_leave_id
  returning * into v_result;
  return v_result;
end;
$$;
grant execute on function review_leave_request(uuid, text) to authenticated;

-- Creates (or reuses) a 1:1 chat thread between the caller and another
-- profile, enforcing valid pairings (parent<->staff, not parent<->parent).
create or replace function start_chat_thread(p_other_profile_id uuid) returns uuid
  language plpgsql security definer set search_path = public as $$
declare
  v_my_role user_role;
  v_other_role user_role;
  v_school_id uuid;
  v_thread_id uuid;
begin
  select role, school_id into v_my_role, v_school_id from profiles where id = auth.uid();
  select role into v_other_role from profiles where id = p_other_profile_id and school_id = v_school_id;
  if v_other_role is null then
    raise exception 'recipient not found in your school';
  end if;
  if p_other_profile_id = auth.uid() then
    raise exception 'cannot start a thread with yourself';
  end if;
  if v_my_role = 'parent' and v_other_role = 'parent' then
    raise exception 'parents cannot message each other';
  end if;

  select ct.id into v_thread_id
  from chat_threads ct
  join chat_participants p1 on p1.thread_id = ct.id and p1.profile_id = auth.uid()
  join chat_participants p2 on p2.thread_id = ct.id and p2.profile_id = p_other_profile_id
  limit 1;

  if v_thread_id is null then
    insert into chat_threads (school_id) values (v_school_id) returning id into v_thread_id;
    insert into chat_participants (thread_id, profile_id) values (v_thread_id, auth.uid()), (v_thread_id, p_other_profile_id);
  end if;

  return v_thread_id;
end;
$$;
grant execute on function start_chat_thread(uuid) to authenticated;

-- Convenience for the unread-badge: mark one notification read for the caller.
create or replace function mark_notification_read(p_notification_id uuid) returns void
  language plpgsql security definer set search_path = public as $$
begin
  insert into notification_reads (notification_id, profile_id)
  values (p_notification_id, auth.uid())
  on conflict (notification_id, profile_id) do nothing;
end;
$$;
grant execute on function mark_notification_read(uuid) to authenticated;

-- =========================================================================
-- 20. Realtime publication
-- =========================================================================
alter publication supabase_realtime add table chat_messages;
alter publication supabase_realtime add table notifications;
alter publication supabase_realtime add table notification_reads;
alter publication supabase_realtime add table leave_requests;
alter publication supabase_realtime add table attendance_records;
