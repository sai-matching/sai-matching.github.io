-- =====================================================================
-- 사이(SAI) 20대 매칭 · Supabase PostgreSQL 초기 스키마 (무료 플랜 기준)
-- Supabase Dashboard > SQL Editor에 그대로 붙여 넣고 Run 하시면 됩니다.
-- =====================================================================

-- 1. 신청자 테이블
create table if not exists public.applicants (
  id text primary key,
  nick text not null,
  gender text not null check (gender in ('M', 'F')),
  age integer not null check (age >= 18 and age <= 39),
  school text not null,
  major text not null,
  mode text not null check (mode in ('1:1', '2:2', '3:3')),
  avoid_major boolean not null default true,
  avoid_school boolean not null default false,
  bio text not null default '',
  scores integer[] not null check (array_length(scores, 1) = 8),
  is_demo boolean not null default false,
  created_at timestamptz not null default now()
);

-- 2. 매칭 회차 테이블
create table if not exists public.matching_rounds (
  id text primary key,
  round_no integer not null,
  run_mode text not null default 'ALL',
  no_repeat boolean not null default true,
  avoid_major boolean not null default true,
  avoid_school boolean not null default false,
  unmatched_count integer not null default 0,
  unmatched_nicks text[] not null default '{}',
  created_at timestamptz not null default now()
);

-- 3. 매칭 결과 그룹 테이블 (1:1 / 2:2 / 3:3)
create table if not exists public.matches (
  id text primary key,
  round_id text not null references public.matching_rounds(id) on delete cascade,
  mode text not null check (mode in ('1:1', '2:2', '3:3')),
  score integer not null,
  keywords text[] not null default '{}',
  member_ids text[] not null,
  members_snapshot jsonb not null,
  accepted_ids text[] not null default '{}',
  created_at timestamptz not null default now()
);

-- 4. 중복 매칭 방지용 과거 매칭 쌍 기록
create table if not exists public.pair_history (
  pair_key text primary key,
  round_no integer not null,
  created_at timestamptz not null default now()
);

-- 인덱스
create index if not exists idx_applicants_mode on public.applicants(mode);
create index if not exists idx_applicants_gender on public.applicants(gender);
create index if not exists idx_matches_round on public.matches(round_id);

-- =====================================================================
-- RLS (Row Level Security) 설정 - 오픈 베타 / 프로토타입용
-- ⚠️ 주의: 실제 개인정보(실명·연락처·학번 등)를 받기 전에는 반드시
--    Supabase Auth 로그인 기반으로 정책을 좁히고, 운영자 전용 매칭 실행은
--    Edge Function / service_role로 분리해야 합니다.
-- =====================================================================
alter table public.applicants enable row level security;
alter table public.matching_rounds enable row level security;
alter table public.matches enable row level security;
alter table public.pair_history enable row level security;

-- 테이블 권한 부여 (새 Supabase 프로젝트 기본 보안 설정 대응)
grant usage on schema public to anon, authenticated;
grant select, insert, update, delete on table
  public.applicants,
  public.matching_rounds,
  public.matches,
  public.pair_history
to anon, authenticated;

-- 프로토타입 단계 공개 읽기/쓰기 정책 (닉네임·성향만 다루는 데모용)
drop policy if exists "sai_applicants_all" on public.applicants;
create policy "sai_applicants_all" on public.applicants
  for all to anon, authenticated using (true) with check (true);

drop policy if exists "sai_rounds_all" on public.matching_rounds;
create policy "sai_rounds_all" on public.matching_rounds
  for all to anon, authenticated using (true) with check (true);

drop policy if exists "sai_matches_all" on public.matches;
create policy "sai_matches_all" on public.matches
  for all to anon, authenticated using (true) with check (true);

drop policy if exists "sai_history_all" on public.pair_history;
create policy "sai_history_all" on public.pair_history
  for all to anon, authenticated using (true) with check (true);

-- =====================================================================
-- 기본 예시 신청자 14명 시드 데이터 (원할 때 실행)
-- =====================================================================
insert into public.applicants (id, nick, gender, age, school, major, mode, avoid_major, avoid_school, bio, scores, is_demo)
values
  ('d1', '라떼한잔', 'M', 24, '고려대학교', '경영학과', '1:1', true, false, '사진 찍으러 다니고 전시회 보는 걸 좋아해요.', array[4,4,2,3,3,4,3,4], true),
  ('d2', '구름산책', 'F', 23, '연세대학교', '심리학과', '1:1', true, false, '서로 편하게 얘기 통하는 사람을 찾고 있어요.', array[4,3,2,3,3,4,3,4], true),
  ('d3', '창원러너', 'M', 25, '창원대학교', '기계공학과', '1:1', true, true, '주 3회 러닝하고 맛집 지도 채우는 중입니다.', array[5,4,4,4,5,2,3,2], true),
  ('d4', '민트티', 'F', 23, '부산대학교', '간호학과', '1:1', true, true, '새로운 취미 같이 시도해 볼 밝은 분 환영해요.', array[4,4,4,4,4,3,3,2], true),
  ('d5', '고양이집사', 'M', 22, '중앙대학교', '미디어학과', '2:2', true, false, '영화랑 음악 얘기 좋아하고 유머 코드 맞는 모임 원해요.', array[3,5,3,4,4,4,2,3], true),
  ('d6', '느린우체통', 'M', 23, '경희대학교', '경제학과', '2:2', true, false, '조용한 이자카야나 LP바 가는 걸 좋아합니다.', array[3,3,2,3,2,4,3,3], true),
  ('d7', '초코소금빵', 'F', 22, '성균관대학교', '국문학과', '2:2', true, false, '빵지순례랑 보드게임 좋아해요. 2:2 편할 것 같아요!', array[4,4,3,4,4,5,3,3], true),
  ('d8', '밤하늘별', 'F', 23, '연세대학교', '통계학과', '2:2', true, false, '데이터 전공이라 알고리즘 매칭 궁금해서 신청했어요.', array[3,3,2,3,3,4,3,4], true),
  ('d9', '캠퍼스기타', 'M', 24, '부산대학교', '전자공학과', '3:3', true, false, '밴드 동아리 출신이고 얘기 잘 들어주는 편이에요.', array[4,4,5,3,5,4,3,3], true),
  ('d10', '아침토스트', 'M', 22, '경북대학교', '행정학과', '3:3', true, false, '보드게임이랑 방탈출 좋아합니다.', array[3,5,4,4,4,3,2,3], true),
  ('d11', '소나기우산', 'M', 23, '중앙대학교', '사회학과', '3:3', true, false, '편한 분위기에서 다양한 전공 친구 만나고 싶어요.', array[4,4,3,3,4,4,3,5], true),
  ('d12', '오렌지주스', 'F', 22, '고려대학교', '식품영양학과', '3:3', true, false, '에너지 밝은 편이라 여럿이 모이는 3:3 기대돼요!', array[4,5,5,4,5,4,3,3], true),
  ('d13', '유자차한모금', 'F', 23, '경희대학교', '관광학과', '3:3', true, false, '여행 계획 짜고 얘기 나누는 거 좋아해요.', array[4,4,4,3,4,4,4,3], true),
  ('d14', '도서관토끼', 'F', 24, '창원대학교', '영어영문학과', '3:3', true, false, '다정하고 예의 바른 대화가 제일 중요하다고 생각해요.', array[3,3,3,3,3,5,3,4], true)
on conflict (id) do nothing;


-- (선택) 키/몸무게/얼굴상/사진 전용 컬럼 추가용 SQL (현재는 bio 메타데이터로도 즉시 동작합니다)
-- alter table public.applicants
--   add column if not exists height_cm int,
--   add column if not exists weight_kg int,
--   add column if not exists my_face text,
--   add column if not exists want_faces text[],
--   add column if not exists photo_data text;


-- [선택 · 매칭 완료(Y) 표시 및 7일 뒤 자동 삭제]
alter table public.applicants
  add column if not exists matched_flag text not null default 'N',
  add column if not exists matched_at timestamptz;

-- Supabase SQL Editor에서 pg_cron 확장 사용 시 매일 새벽 4시 7일 경과 매칭(Y) 자동 삭제
-- create extension if not exists pg_cron;
-- select cron.schedule(
--   'delete-matched-after-7days',
--   '0 19 * * *', -- UTC 19:00 = KST 04:00
--   $$delete from public.applicants where matched_flag = 'Y' and matched_at <= now() - interval '7 days';$$
-- );
