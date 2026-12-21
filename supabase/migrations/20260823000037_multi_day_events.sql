-- ============================================================
-- 000037: optional end_date for multi-day general events
-- ============================================================

alter table public.notifications
  add column if not exists end_date date null;

alter table public.notifications
  drop constraint if exists notifications_end_date_on_or_after_start;

alter table public.notifications
  add constraint notifications_end_date_on_or_after_start
  check (end_date is null or end_date >= notification_date);

comment on column public.notifications.end_date is
  'Optional last day of a multi-day general event; null means single-day (notification_date only).';

create or replace function public.get_dashboard()
returns json
language sql
stable
as $$
  with local_today as (
    select (timezone('Africa/Cairo', now()))::date as d
  ),
  event_window as (
    select
      t.d as window_start,
      (t.d + interval '6 days')::date as window_end
    from local_today t
  )
  select json_build_object(
    'children_count', (
      select count(*)::integer
      from public.children c
      where c.father_id = auth.uid()
    ),
    'children_needing_confession_count', (
      select count(*)::integer
      from public.get_confession_reminders() r
    ),
    'birthdays_this_week_count', (
      select count(*)::integer
      from local_today t
      cross join generate_series(t.d - 1, t.d + 1, interval '1 day') as d(day)
      cross join lateral public.get_birthdays(d.day::date) b
    ),
    'general_events_this_week_count', (
      select count(*)::integer
      from public.notifications n
      cross join event_window w
      where n.father_id = auth.uid()
        and n.type = 'GENERAL'
        and n.notification_date <= w.window_end
        and coalesce(n.end_date, n.notification_date) >= w.window_start
    ),
    'birthdays_yesterday', (
      select coalesce(json_agg(b), '[]'::json)
      from local_today t
      cross join lateral public.get_birthdays(t.d - 1) b
    ),
    'birthdays_today', (
      select coalesce(json_agg(b), '[]'::json)
      from local_today t
      cross join lateral public.get_birthdays(t.d) b
    ),
    'birthdays_tomorrow', (
      select coalesce(json_agg(b), '[]'::json)
      from local_today t
      cross join lateral public.get_birthdays(t.d + 1) b
    ),
    'confession_reminders', (
      select coalesce(json_agg(r), '[]'::json)
      from public.get_confession_reminders() r
    ),
    'general_events_this_week', (
      select coalesce(
        json_agg(n order by n.notification_date asc, n.event_time asc nulls last, n.created_at desc),
        '[]'::json
      )
      from (
        select
          n.id,
          n.father_id,
          p.full_name as father_name,
          n.child_id,
          c.name as child_name,
          n.type,
          n.title,
          n.message,
          n.notification_date,
          n.end_date,
          n.event_time,
          n.status,
          n.is_read,
          n.created_at
        from public.notifications n
        join public.profiles p on p.id = n.father_id
        left join public.children c on c.id = n.child_id
        cross join event_window w
        where n.father_id = auth.uid()
          and n.type = 'GENERAL'
          and n.notification_date <= w.window_end
          and coalesce(n.end_date, n.notification_date) >= w.window_start
        order by n.notification_date asc, n.event_time asc nulls last, n.created_at desc
      ) n
    )
  );
$$;