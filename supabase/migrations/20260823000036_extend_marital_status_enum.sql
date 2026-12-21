-- ============================================================
-- 000036: extend marital_status enum + marriage_date check
-- ============================================================

alter type public.marital_status add value if not exists 'widower';

alter type public.marital_status add value if not exists 'widow';

alter type public.marital_status add value if not exists 'engaged';

alter type public.marital_status add value if not exists 'engaged_female';

-- marriage_date only allowed when married; must be null for all other statuses
alter table public.children
  drop constraint if exists children_marriage_date_matches_status;

alter table public.children
  add constraint children_marriage_date_matches_status
  check (
    marital_status = 'married'
    or marriage_date is null
  );
