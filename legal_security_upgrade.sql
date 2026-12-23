-- =====================================================================
-- 사이(SAI) 법적·보안 강화 SQL (Supabase SQL Editor에서 1회 실행)
-- 목적:
--   1) 외부(anon)에서 applicants 전체 SELECT/UPDATE/DELETE 차단 (유출 방지)
--   2) 친구 선신청 확인을 boolean만 반환하는 SECURITY DEFINER RPC로 분리
--   3) matching_rounds / matches / pair_history를 authenticated(관리자) 전용으로 잠금
--   4) 매칭 완료 7일 뒤 자동 삭제 + 수집 90일(3개월) 뒤 자동 삭제 스케줄
--
-- ⚠️ 실행 전 먼저:
--    Supabase Dashboard > Authentication > Users > Add user 로
--    관리자 이메일·비밀번호 계정을 1개 만들어 두세요!
--    (만든 뒤 admin.html 로그인 창에 그 이메일·비밀번호로 로그인하면 됩니다.)
-- =====================================================================

-- 0. 매칭 완료 여부 컬럼 보장
alter table public.applicants
  add column if not exists matched_flag text not null default 'N',
  add column if not exists matched_at timestamptz;

-- 1. 개인정보 노출 없는 친구 선신청 확인 RPC (true/false만 반환)
create or replace function public.check_friend_applied(
  p_nick text,
  p_age int,
  p_ig text
)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare
  v_ig text := lower(regexp_replace(coalesce(p_ig, ''), '^@+', ''));
begin
  if coalesce(p_nick, '') = '' or v_ig = '' or p_age is null then
    return false;
  end if;

  return exists (
    select 1
    from public.applicants a
    where a.nick = p_nick
      and a.age = p_age
      and (
        lower(regexp_replace(coalesce((regexp_match(a.bio, '"ig"\s*:\s*"([^"]+)"'))[1], ''), '^@+', '')) = v_ig
      )
  );
end;
$$;

revoke all on function public.check_friend_applied(text, int, text) from public;
grant execute on function public.check_friend_applied(text, int, text) to anon, authenticated;

-- 2. 기존 공개 권한 회수 및 최소 권한 재부여
revoke select, update, delete on table public.applicants from anon;
revoke select, insert, update, delete on table
  public.matching_rounds,
  public.matches,
  public.pair_history
from anon;

grant insert on table public.applicants to anon;
grant select, insert, update, delete on table
  public.applicants,
  public.matching_rounds,
  public.matches,
  public.pair_history
to authenticated;

-- 3. 기존 전체 허용 RLS 정책 제거 후 최소 권한 RLS 적용
drop policy if exists "sai_applicants_all" on public.applicants;
drop policy if exists "sai_rounds_all" on public.matching_rounds;
drop policy if exists "sai_matches_all" on public.matches;
drop policy if exists "sai_history_all" on public.pair_history;

-- 신청자(anon): INSERT만 허용 (다른 사람 정보 조회/수정/삭제 불가)
drop policy if exists "sai_applicants_anon_insert" on public.applicants;
create policy "sai_applicants_anon_insert" on public.applicants
  for insert to anon
  with check (is_demo = false and mode = '3:3');

-- 관리자(authenticated): 전체 관리 허용
drop policy if exists "sai_applicants_auth_all" on public.applicants;
create policy "sai_applicants_auth_all" on public.applicants
  for all to authenticated using (true) with check (true);

drop policy if exists "sai_rounds_auth_all" on public.matching_rounds;
create policy "sai_rounds_auth_all" on public.matching_rounds
  for all to authenticated using (true) with check (true);

drop policy if exists "sai_matches_auth_all" on public.matches;
create policy "sai_matches_auth_all" on public.matches
  for all to authenticated using (true) with check (true);

drop policy if exists "sai_history_auth_all" on public.pair_history;
create policy "sai_history_auth_all" on public.pair_history
  for all to authenticated using (true) with check (true);

-- 4. 자동 파기 스케줄 (pg_cron 사용 가능 시 매일 KST 04:00 실행)
--    - 매칭 완료(Y) 후 7일 경과 데이터 자동 삭제
--    - 미매칭 포함 수집 후 90일(3개월) 경과 데이터 자동 삭제
create extension if not exists pg_cron;

do $$
begin
  perform cron.unschedule('delete-matched-after-7days');
exception when others then null;
end $$;

do $$
begin
  perform cron.unschedule('delete-applicants-after-90days');
exception when others then null;
end $$;

select cron.schedule(
  'delete-matched-after-7days',
  '0 19 * * *',
  $$delete from public.applicants where matched_flag = 'Y' and matched_at <= now() - interval '7 days';$$
);

select cron.schedule(
  'delete-applicants-after-90days',
  '10 19 * * *',
  $$delete from public.applicants where is_demo = false and created_at <= now() - interval '90 days';$$
);
