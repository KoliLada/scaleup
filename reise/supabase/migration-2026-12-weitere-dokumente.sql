-- Migration 2026-12: weitere Dokumente pro Modul
alter table public.modules add column if not exists extra_docs jsonb not null default '[]';

drop function if exists public.my_journey();
create or replace function public.my_journey()
returns table (
  id uuid, number int, title text, intro text, release_date date, open boolean,
  pdf_path text, pdf_name text, audio_path text, audio_name text, questions jsonb, extra_docs jsonb,
  status text, answers jsonb, feedback jsonb, submitted_at timestamptz, feedback_at timestamptz
)
language sql stable security definer set search_path = public as $$
  select m.id, m.number, m.title,
         case when o.is_open then m.intro end,
         o.rd, o.is_open,
         case when o.is_open then m.pdf_path end,
         case when o.is_open then m.pdf_name end,
         case when o.is_open then m.audio_path end,
         case when o.is_open then m.audio_name end,
         case when o.is_open then m.questions else '[]'::jsonb end,
         case when o.is_open then m.extra_docs else '[]'::jsonb end,
         s.status, s.answers, s.feedback, s.submitted_at, s.feedback_at
    from modules m
    cross join lateral (
      select public.release_date_for(auth.uid(), m.id) as rd,
             public.module_open(auth.uid(), m.id) as is_open
    ) o
    left join submissions s on s.user_id = auth.uid() and s.module_id = m.id
   where exists (select 1 from profiles where id = auth.uid() and approved)
   order by m.number;
$$;

-- Darf die angemeldete Person diese Datei lesen? (nur Dateien freigeschalteter Module)
create or replace function public.can_read_file(p_name text) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from modules m
     where (m.pdf_path = p_name or m.audio_path = p_name
            or exists (select 1 from jsonb_array_elements(m.extra_docs) d where d ->> 'path' = p_name))
       and public.module_open(auth.uid(), m.id)
  );
$$;

