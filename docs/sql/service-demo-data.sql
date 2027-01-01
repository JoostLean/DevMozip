-- 배포 서버용 예시 데이터 (PostgreSQL). 회원 6명, 프로젝트 8개, 게시글 10개와 댓글·좋아요·팔로우·리뷰를 넣는다.
-- 수동 적용용이며 애플리케이션이 자동으로 실행하지 않는다. 실행 여부는 사용자가 정한다.
-- 먼저 필요한 것: 백엔드가 만든 테이블, review-keywords.sql, review-keyword-selections.sql.
--
-- 예시 회원은 비밀번호와 카카오 연결이 없어 아무도 로그인할 수 없다. 관리자·프리미엄 권한도 주지 않는다.
-- 이메일은 모두 @devmozip.test 다. 실제로 쓸 수 없는 주소라 메일이 전달되지 않으며, 예시 데이터를 찾는 기준으로 쓴다.
-- 날짜는 실행한 날(한국 시간)을 기준으로 계산한다. 이미 있는 행은 건너뛰므로 다시 실행해도 중복되지 않는다.
-- 실제 회원이 같은 닉네임이나 태그를 쓰고 있으면 오류가 나고 전체가 취소된다.
BEGIN;
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '30s';
SET LOCAL TIME ZONE 'Asia/Seoul';

-- 회원
INSERT INTO public.users (email, nickname, tag, role, status, trust_score, collaboration_status, summary, career, contact_hours,
                          job_categories, skills, interests, introduction, introduction_format, is_private)
SELECT v.email, v.nickname, v.tag, 'USER', 'ACTIVE', 36.50, v.collaboration, v.summary, v.career, v.hours,
       v.jobs::jsonb, v.skills::jsonb, v.interests::jsonb, v.introduction || E'\n\n서비스를 소개하기 위해 만든 예시 프로필입니다.', 'text', FALSE
FROM (VALUES
  ('haneul@devmozip.test', '김하늘', 'haneul_demo', 'AVAILABLE', '사용자 흐름을 먼저 생각하는 프론트엔드 개발자', '3년 차', '평일 19:00 - 22:00',
   '["프론트엔드 개발자"]', '["React", "TypeScript", "Figma"]', '["생산성", "커뮤니티"]', '화면을 만들기 전에 사용자가 어떤 순서로 움직이는지 먼저 그려 봅니다.'),
  ('seojun@devmozip.test', '이서준', 'seojun_demo', 'AVAILABLE', '안정적인 API와 데이터 모델링을 좋아하는 백엔드 개발자', '4년 차', '평일 20:00 - 23:00',
   '["백엔드 개발자"]', '["Java", "Spring Boot"]', '["핀테크", "AI"]', '오래 유지할 수 있는 API 설계와 데이터 모델링에 관심이 많습니다.'),
  ('yuna@devmozip.test', '이유나', 'yuna_demo', 'AVAILABLE', '사용자가 좋아하는 인터페이스를 함께 만들어요.', '3년 차', '주말 10:00 - 18:00',
   '["프론트엔드 개발자", "디자이너"]', '["React", "TypeScript", "Figma"]', '["생산성", "커뮤니티"]', '디자인과 개발 사이에서 팀의 대화를 이어 주는 역할을 좋아합니다.'),
  ('minjun@devmozip.test', '박민준', 'minjun_demo', 'OPEN_TO_OFFERS', '견고한 구조와 유연한 협업을 중요하게 생각합니다.', '4년 차', '평일 21:00 - 23:00',
   '["백엔드 개발자"]', '["Java", "Spring Boot", "Python"]', '["핀테크", "생산성"]', '문서로 기준을 맞추고 작은 단위로 자주 배포하는 방식을 선호합니다.'),
  ('seoyeon@devmozip.test', '최서연', 'seoyeon_demo', 'AVAILABLE', '일상에 도움이 되는 AI 서비스를 만들고 싶어요.', '2년 차', '평일 19:00 - 22:00',
   '["AI 엔지니어"]', '["Python", "TypeScript"]', '["AI", "교육"]', '학습을 도와주는 AI 기능을 작게 만들어 보고 사용자 반응을 확인합니다.'),
  ('jiho@devmozip.test', '정지호', 'jiho_demo', 'BUSY', '작은 아이디어를 빠르게 제품으로 만드는 개발자', '3년 차', '주말 13:00 - 20:00',
   '["풀스택 개발자"]', '["Node.js", "React", "TypeScript"]', '["커뮤니티", "교육"]', '아이디어를 일주일 안에 눌러 볼 수 있는 화면으로 만드는 것을 좋아합니다.')
) AS v(email, nickname, tag, collaboration, summary, career, hours, jobs, skills, interests, introduction)
WHERE NOT EXISTS (SELECT 1 FROM public.users u WHERE u.email = v.email);

-- 프로젝트. 날짜는 오늘 기준 일수다. 모집 중 4개, 모집 완료 1개, 진행 중 1개, 완료 2개
INSERT INTO public.projects (host_member_id, title, summary, description, goal, recruitment_slots, tech_stacks, interests, image_url,
                             is_public, is_restricted, status, view_count, recruitment_start, recruitment_end, development_start, development_end,
                             completed_at, created_at, updated_at)
SELECT u.id, v.title, v.summary, v.description, v.goal, v.slots::jsonb, v.stacks::jsonb, v.interests::jsonb, v.image,
       TRUE, FALSE, v.status, v.views, CURRENT_DATE + v.r_start, CURRENT_DATE + v.r_end, CURRENT_DATE + v.d_start, CURRENT_DATE + v.d_end,
       CASE WHEN v.status = 'COMPLETED' THEN (CURRENT_DATE + v.d_end) + TIME '18:00' END,
       (CURRENT_DATE + v.r_start) + TIME '10:00', (CURRENT_DATE + v.r_start) + TIME '10:00'
FROM (VALUES
  ('minjun@devmozip.test', 'CodeAtlas — 팀의 지식 지도', '함께 정리하고 탐색하는 팀 개발 지식 베이스',
   E'흩어진 개발 문서를 한곳에 모으고, 서로 연결된 지식을 지도처럼 탐색하는 서비스입니다.\n\n매주 한 번 온라인으로 모여 진행 상황을 공유하고, 모든 변경은 코드 리뷰를 거칩니다.',
   '문서 등록, 연결, 검색까지 되는 첫 버전을 만들어 팀에서 직접 사용합니다.',
   '[{"roleCode": "BACKEND", "capacity": 2, "minimumYears": 1}, {"roleCode": "FRONTEND", "capacity": 1, "minimumYears": 1}]',
   '["Java", "Spring Boot", "React"]', '["생산성"]', '/portfolio-cover.svg', 'RECRUITMENT_COMPLETED', 128, -35, -5, 3, 90),
  ('seoyeon@devmozip.test', 'SkillNest — 매주 배우는 개발 루틴', 'AI 피드백과 스터디로 이어지는 팀 학습 루틴',
   E'일주일 단위로 학습 목표를 정하고 AI 피드백을 받는 학습 서비스입니다.\n\n지금은 과제 제출과 피드백 화면을 만들고 있습니다.',
   '4주 동안 팀원이 직접 사용하며 꾸준히 학습할 수 있는지 확인합니다.',
   '[{"roleCode": "AI_ENGINEER", "capacity": 1, "minimumYears": 1}, {"roleCode": "FULLSTACK", "capacity": 1, "minimumYears": 0}]',
   '["Python", "React", "TypeScript"]', '["교육", "AI"]', '/portfolio-cover.svg', 'IN_PROGRESS', 205, -60, -32, -30, 45),
  ('yuna@devmozip.test', 'DevLog — 함께 남기는 개발 회고', 'DevMozip에서 만난 동료들과 만든 개발 기록 서비스',
   E'프로젝트를 하며 배운 점을 짧게 남기고 팀과 나누는 회고 서비스입니다.\n\n작성, 임시 저장, 공유 기능을 완성하고 프로젝트를 마쳤습니다.',
   '누구나 5분 안에 오늘의 회고를 남길 수 있는 화면을 완성합니다.',
   '[{"roleCode": "FRONTEND", "capacity": 1, "minimumYears": 1}, {"roleCode": "BACKEND", "capacity": 2, "minimumYears": 1}]',
   '["React", "TypeScript", "Spring Boot"]', '["커뮤니티"]', '/portfolio-demos/devlog-dashboard.svg', 'COMPLETED', 342, -130, -110, -108, -20),
  ('seoyeon@devmozip.test', 'StudyBridge — 학습을 잇는 스터디', 'DevMozip 팀원들과 완성한 학습 도우미 프로젝트',
   E'스터디원이 서로의 질문에 답하고 AI가 부족한 설명을 채워 주는 학습 도우미입니다.\n\n팀원 두 명이 석 달 동안 만들었습니다.',
   '질문 등록부터 답변 요약까지 이어지는 흐름을 완성합니다.',
   '[{"roleCode": "FRONTEND", "capacity": 1, "minimumYears": 0}]',
   '["Python", "React"]', '["교육", "AI"]', '/portfolio-cover.svg', 'COMPLETED', 187, -220, -200, -198, -100),
  ('yuna@devmozip.test', 'Flowmate — 우리의 집중을 연결하다', '사이드 프로젝트 팀을 위한 가벼운 일정·태스크 관리 서비스',
   E'퇴근 후 모이는 팀이 서로의 가능한 시간을 확인하고 할 일을 나누는 서비스입니다.\n\n기획과 기본 화면 설계는 끝났고, 함께 구현할 분을 찾습니다.',
   '할 일 등록, 담당자 지정, 주간 일정 보기까지 되는 첫 버전을 공개합니다.',
   '[{"roleCode": "FRONTEND", "capacity": 2, "minimumYears": 0}, {"roleCode": "BACKEND", "capacity": 2, "minimumYears": 1}]',
   '["React", "TypeScript", "Java"]', '["생산성"]', '/portfolio-cover.svg', 'RECRUITING', 96, -7, 21, 25, 115),
  ('seojun@devmozip.test', 'Pocket — 작게 시작하는 자산 관리', '사회초년생이 쉽게 이해하고 실천하는 개인 금융 대시보드',
   E'지출을 세 가지로만 나누어 부담 없이 시작하는 자산 관리 서비스입니다.\n\n금융 용어를 쉬운 말로 바꾸는 작업을 함께할 디자이너도 환영합니다.',
   '지출 입력과 월별 요약 화면을 만들고 주변 사용자 10명에게 의견을 듣습니다.',
   '[{"roleCode": "BACKEND", "capacity": 2, "minimumYears": 1}, {"roleCode": "DESIGNER", "capacity": 1, "minimumYears": 0}]',
   '["Java", "Spring Boot", "Figma"]', '["핀테크"]', '/portfolio-cover.svg', 'RECRUITING', 154, -10, 18, 20, 120),
  ('seoyeon@devmozip.test', 'LearnLoop — 함께 배우는 작은 습관', 'AI 학습 피드백과 스터디 커뮤니티로 매일 조금씩 성장해요.',
   E'하루 10분 학습 기록에 AI가 짧은 피드백을 남겨 주는 서비스입니다.\n\n경력과 관계없이 꾸준히 참여할 수 있는 분이면 좋습니다.',
   '학습 기록과 피드백 기능을 완성하고 2주 동안 직접 사용해 봅니다.',
   '[{"roleCode": "AI_ENGINEER", "capacity": 1, "minimumYears": 0}, {"roleCode": "FRONTEND", "capacity": 2, "minimumYears": 0}]',
   '["Python", "React", "TypeScript"]', '["교육", "AI"]', '/portfolio-cover.svg', 'RECRUITING', 73, -4, 28, 30, 120),
  ('jiho@devmozip.test', 'DevGarden — 개발자의 성장 정원', '코드 리뷰와 회고를 공유하는 개발자 커뮤니티',
   E'서로의 코드를 읽고 배운 점을 남기면 정원이 자라는 커뮤니티입니다.\n\n작은 기능부터 하나씩 공개하며 만들 계획입니다.',
   '리뷰 요청과 답변, 성장 기록 화면까지 갖춘 첫 버전을 만듭니다.',
   '[{"roleCode": "FRONTEND", "capacity": 2, "minimumYears": 0}, {"roleCode": "BACKEND", "capacity": 1, "minimumYears": 0}]',
   '["Node.js", "React"]', '["커뮤니티"]', '/portfolio-cover.svg', 'RECRUITING', 61, -2, 30, 33, 100)
) AS v(host, title, summary, description, goal, slots, stacks, interests, image, status, views, r_start, r_end, d_start, d_end)
JOIN public.users u ON u.email = v.host
WHERE NOT EXISTS (SELECT 1 FROM public.projects p WHERE p.host_member_id = u.id AND p.title = v.title);

-- 프로젝트 주최자
INSERT INTO public.project_members (project_id, user_id, role, job_role, status, joined_at, created_at, updated_at)
SELECT p.id, u.id, 'HOST', NULL, 'ACTIVE', p.created_at, p.created_at, p.created_at
FROM public.projects p
JOIN public.users u ON u.id = p.host_member_id AND u.email LIKE '%@devmozip.test'
ON CONFLICT (project_id, user_id) DO NOTHING;

-- 프로젝트 참여자
INSERT INTO public.project_members (project_id, user_id, role, job_role, status, joined_at, created_at, updated_at)
SELECT p.id, u.id, 'PARTICIPANT', v.job_role, 'ACTIVE', p.created_at + INTERVAL '2 days', p.created_at + INTERVAL '2 days', p.created_at + INTERVAL '2 days'
FROM (VALUES
  ('CodeAtlas — 팀의 지식 지도', 'seojun@devmozip.test', 'BACKEND'),
  ('CodeAtlas — 팀의 지식 지도', 'jiho@devmozip.test', 'FRONTEND'),
  ('SkillNest — 매주 배우는 개발 루틴', 'jiho@devmozip.test', 'FULLSTACK'),
  ('DevLog — 함께 남기는 개발 회고', 'haneul@devmozip.test', 'FRONTEND'),
  ('DevLog — 함께 남기는 개발 회고', 'seojun@devmozip.test', 'BACKEND'),
  ('DevLog — 함께 남기는 개발 회고', 'minjun@devmozip.test', 'BACKEND'),
  ('StudyBridge — 학습을 잇는 스터디', 'haneul@devmozip.test', 'FRONTEND'),
  ('Flowmate — 우리의 집중을 연결하다', 'haneul@devmozip.test', 'FRONTEND')
) AS v(title, email, job_role)
JOIN public.users u ON u.email = v.email
JOIN public.projects p ON p.title = v.title
JOIN public.users h ON h.id = p.host_member_id AND h.email LIKE '%@devmozip.test'
ON CONFLICT (project_id, user_id) DO NOTHING;

-- 완료한 프로젝트의 리뷰. 모두 제출이 끝난 상태이며 token_hash는 쓸 수 있는 리뷰 링크가 아니다
INSERT INTO public.reviews (project_id, reviewer_member_id, reviewee_member_id, status, token_hash, expires_at, rating, submitted_at, created_at, updated_at)
SELECT p.id, a.id, b.id, 'SUBMITTED', 'demo-' || p.id || '-' || a.id || '-' || b.id, p.completed_at + INTERVAL '30 days', v.rating,
       p.completed_at + INTERVAL '2 days', p.completed_at, p.completed_at + INTERVAL '2 days'
FROM (VALUES
  ('DevLog — 함께 남기는 개발 회고', 'yuna@devmozip.test', 'haneul@devmozip.test', 5),
  ('DevLog — 함께 남기는 개발 회고', 'minjun@devmozip.test', 'haneul@devmozip.test', 4),
  ('DevLog — 함께 남기는 개발 회고', 'yuna@devmozip.test', 'seojun@devmozip.test', 5),
  ('DevLog — 함께 남기는 개발 회고', 'seojun@devmozip.test', 'yuna@devmozip.test', 5),
  ('DevLog — 함께 남기는 개발 회고', 'haneul@devmozip.test', 'minjun@devmozip.test', 4),
  ('StudyBridge — 학습을 잇는 스터디', 'haneul@devmozip.test', 'seoyeon@devmozip.test', 5),
  ('StudyBridge — 학습을 잇는 스터디', 'seoyeon@devmozip.test', 'haneul@devmozip.test', 5)
) AS v(title, reviewer, reviewee, rating)
JOIN public.projects p ON p.title = v.title
JOIN public.users h ON h.id = p.host_member_id AND h.email LIKE '%@devmozip.test'
JOIN public.users ua ON ua.email = v.reviewer
JOIN public.users ub ON ub.email = v.reviewee
JOIN public.project_members a ON a.project_id = p.id AND a.user_id = ua.id
JOIN public.project_members b ON b.project_id = p.id AND b.user_id = ub.id
ON CONFLICT (project_id, reviewer_member_id, reviewee_member_id) DO NOTHING;

INSERT INTO public.review_keyword_selections (review_id, keyword_id, created_at, updated_at)
SELECT r.id, k.id, r.submitted_at, r.submitted_at
FROM (VALUES
  ('yuna@devmozip.test', 'haneul@devmozip.test', '소통이 원활해요'),
  ('yuna@devmozip.test', 'haneul@devmozip.test', '함께 성장해요'),
  ('minjun@devmozip.test', 'haneul@devmozip.test', '약속을 잘 지켜요'),
  ('yuna@devmozip.test', 'seojun@devmozip.test', '문제 해결이 뛰어나요'),
  ('yuna@devmozip.test', 'seojun@devmozip.test', '문서를 알기 쉽게 정리해요'),
  ('seojun@devmozip.test', 'yuna@devmozip.test', '피드백이 구체적이에요'),
  ('haneul@devmozip.test', 'minjun@devmozip.test', '코드를 깔끔하게 작성해요'),
  ('haneul@devmozip.test', 'seoyeon@devmozip.test', '지식을 아낌없이 공유해요'),
  ('seoyeon@devmozip.test', 'haneul@devmozip.test', '책임감 있게 완수해요')
) AS v(reviewer, reviewee, keyword)
JOIN public.review_keywords k ON k.name = v.keyword
JOIN public.users ua ON ua.email = v.reviewer
JOIN public.users ub ON ub.email = v.reviewee
JOIN public.project_members a ON a.user_id = ua.id
JOIN public.project_members b ON b.user_id = ub.id AND b.project_id = a.project_id
JOIN public.reviews r ON r.reviewer_member_id = a.id AND r.reviewee_member_id = b.id AND r.token_hash LIKE 'demo-%'
ON CONFLICT (review_id, keyword_id) DO NOTHING;

-- 게시글
INSERT INTO public.posts (author_id, original_post_id, type, category, title, content, tech_stacks, interests, image_urls, view_count, visibility, created_at, updated_at)
SELECT u.id, NULL, 'POST', v.category, v.title, v.content, v.stacks::jsonb, v.interests::jsonb, '[]'::jsonb, v.views, 'VISIBLE',
       LOCALTIMESTAMP(0) - v.ago, LOCALTIMESTAMP(0) - v.ago
FROM (VALUES
  ('yuna@devmozip.test', 'INFO', 'React 컴포넌트, 어디까지 분리하시나요?',
   E'최근 사이드 프로젝트를 진행하며 정리한 컴포넌트 설계 기준을 공유합니다.\n\n1. 두 곳 이상에서 쓰일 때 분리하기\n2. 상태를 가진 부분과 보여 주는 부분 나누기\n3. 이름만 보고 역할을 알 수 없으면 다시 합치기\n\n재사용성과 가독성 사이에서 고민하고 있다면 함께 이야기해요.',
   '["React", "TypeScript"]', '["생산성"]', 180, INTERVAL '5 hours'),
  ('minjun@devmozip.test', 'FEEDBACK', '첫 API 설계 문서, 피드백 부탁드려요',
   E'팀 프로젝트의 API 명세를 작성하고 있어요.\n\n목록 응답에 전체 개수를 항상 넣을지, 오류 응답에 코드와 문구를 모두 담을지 고민 중입니다. 일관된 응답 구조와 에러 처리에 대한 경험을 듣고 싶습니다.',
   '["Java", "Spring Boot"]', '["생산성"]', 217, INTERVAL '1 day 2 hours'),
  ('seoyeon@devmozip.test', 'PROMO', '매일 10분, AI와 함께 공부하는 루틴',
   E'작은 학습 도우미의 프로토타입을 완성했어요.\n\n오늘 배운 내용을 적으면 AI가 짧은 질문을 돌려주는 방식입니다. LearnLoop 프로젝트에서 함께 다듬어 갈 분도 찾고 있어요.',
   '["Python"]', '["AI", "교육"]', 254, INTERVAL '2 days 3 hours'),
  ('jiho@devmozip.test', 'COMMUNITY', '이번 주말엔 어떤 걸 만들고 계신가요?',
   '퇴근 후 조금씩 만들던 서비스를 드디어 친구들에게 보여줬어요. 여러분의 작은 성취도 궁금합니다!',
   '[]', '["커뮤니티"]', 291, INTERVAL '3 days 1 hour'),
  ('haneul@devmozip.test', 'INFO', 'TypeScript로 폼 상태 안전하게 다루기',
   E'복잡해지는 입력 폼에서 놓치기 쉬운 타입과 검증 패턴을 정리해봤습니다.\n\n- 입력 중인 값과 제출할 값의 타입을 나누기\n- 검증 결과를 문자열이 아닌 필드별 객체로 다루기\n- 서버 오류도 같은 구조로 보여 주기',
   '["TypeScript", "React"]', '["생산성"]', 328, INTERVAL '4 days 6 hours'),
  ('minjun@devmozip.test', 'COMMUNITY', '좋은 협업은 작은 약속에서 시작하더라고요',
   '주간 회고 15분을 도입하고 달라진 팀의 이야기를 기록해요. 잘된 일 하나, 아쉬운 일 하나, 다음 주에 바꿀 일 하나만 나눕니다.',
   '[]', '["커뮤니티", "생산성"]', 365, INTERVAL '6 days 2 hours'),
  ('haneul@devmozip.test', 'COMMUNITY', '첫 협업 프로젝트를 마치고 배운 것들',
   E'DevLog를 마무리하며 함께한 동료들에게 감사 인사를 전합니다.\n\n작은 약속을 꾸준히 지키는 것이 가장 큰 힘이 되었어요.',
   '[]', '["커뮤니티"]', 402, INTERVAL '9 days 4 hours'),
  ('seojun@devmozip.test', 'INFO', '팀 API 설계에서 먼저 합의한 세 가지',
   E'이름 짓기, 오류 처리, 변경을 기록하는 방법.\n\n문서로 작은 기준을 맞춰두니 협업이 훨씬 편해졌습니다.',
   '["Java", "Spring Boot"]', '["생산성"]', 439, INTERVAL '12 days 5 hours')
) AS v(email, category, title, content, stacks, interests, views, ago)
JOIN public.users u ON u.email = v.email
WHERE NOT EXISTS (SELECT 1 FROM public.posts p WHERE p.author_id = u.id AND p.type = 'POST' AND p.title = v.title);

-- 퍼간 글. 카테고리는 원본을 따르고 제목·태그·이미지는 비운다
INSERT INTO public.posts (author_id, original_post_id, type, category, title, content, tech_stacks, interests, image_urls, view_count, visibility, created_at, updated_at)
SELECT u.id, o.id, 'REPOST', o.category, NULL, v.opinion, '[]'::jsonb, '[]'::jsonb, '[]'::jsonb, 0, 'VISIBLE',
       LOCALTIMESTAMP(0) - v.ago, LOCALTIMESTAMP(0) - v.ago
FROM (VALUES
  ('seojun@devmozip.test', 'yuna@devmozip.test', 'React 컴포넌트, 어디까지 분리하시나요?', '협업 중에도 참고하기 좋은 기준이네요!', INTERVAL '2 hours'),
  ('haneul@devmozip.test', 'minjun@devmozip.test', '첫 API 설계 문서, 피드백 부탁드려요', '서로의 관점을 나누는 리뷰를 응원합니다.', INTERVAL '20 hours')
) AS v(email, original_author, original_title, opinion, ago)
JOIN public.users u ON u.email = v.email
JOIN public.users oa ON oa.email = v.original_author
JOIN public.posts o ON o.author_id = oa.id AND o.type = 'POST' AND o.title = v.original_title AND o.deleted_at IS NULL
WHERE NOT EXISTS (SELECT 1 FROM public.posts r WHERE r.author_id = u.id AND r.original_post_id = o.id);

-- 댓글
INSERT INTO public.comments (post_id, author_id, content, created_at, updated_at)
SELECT p.id, u.id, v.content, p.created_at + v.later, p.created_at + v.later
FROM (VALUES
  ('React 컴포넌트, 어디까지 분리하시나요?', 'haneul@devmozip.test', '저는 두 번까지는 복사하고 세 번째에 분리해요. 기준을 정해 두니 리뷰가 빨라졌어요.', INTERVAL '40 minutes'),
  ('React 컴포넌트, 어디까지 분리하시나요?', 'jiho@devmozip.test', '이름만 보고 역할을 알 수 없으면 다시 합친다는 기준이 좋네요.', INTERVAL '2 hours'),
  ('첫 API 설계 문서, 피드백 부탁드려요', 'seojun@devmozip.test', '오류 응답은 코드와 문구를 모두 담는 쪽을 추천해요. 화면에서 구분하기 편합니다.', INTERVAL '3 hours'),
  ('첫 API 설계 문서, 피드백 부탁드려요', 'yuna@devmozip.test', '목록에서 전체 개수가 필요한 화면이 얼마나 되는지 먼저 확인해 보면 좋겠어요.', INTERVAL '5 hours'),
  ('매일 10분, AI와 함께 공부하는 루틴', 'haneul@devmozip.test', '질문을 돌려주는 방식이 재미있어요. 써 보고 의견 남길게요!', INTERVAL '4 hours'),
  ('이번 주말엔 어떤 걸 만들고 계신가요?', 'minjun@devmozip.test', '미뤄 둔 테스트 코드를 채우고 있습니다. 은근히 뿌듯하네요.', INTERVAL '6 hours'),
  ('좋은 협업은 작은 약속에서 시작하더라고요', 'yuna@devmozip.test', '세 가지만 나누니 부담이 없겠어요. 저희 팀도 해 볼게요.', INTERVAL '8 hours'),
  ('첫 협업 프로젝트를 마치고 배운 것들', 'yuna@devmozip.test', '함께해서 즐거웠어요. 다음 프로젝트에서도 만나요!', INTERVAL '1 hour')
) AS v(title, email, content, later)
JOIN public.users u ON u.email = v.email
JOIN public.posts p ON p.title = v.title AND p.type = 'POST'
JOIN public.users pa ON pa.id = p.author_id AND pa.email LIKE '%@devmozip.test'
WHERE NOT EXISTS (SELECT 1 FROM public.comments c WHERE c.post_id = p.id AND c.author_id = u.id AND c.content = v.content);

-- 게시글 좋아요
INSERT INTO public.likes (user_id, post_id, created_at, updated_at)
SELECT u.id, p.id, p.created_at + INTERVAL '30 minutes', p.created_at + INTERVAL '30 minutes'
FROM (VALUES
  ('React 컴포넌트, 어디까지 분리하시나요?', ARRAY['haneul', 'seojun', 'jiho']),
  ('첫 API 설계 문서, 피드백 부탁드려요', ARRAY['seojun', 'haneul']),
  ('매일 10분, AI와 함께 공부하는 루틴', ARRAY['haneul', 'yuna', 'jiho', 'minjun']),
  ('이번 주말엔 어떤 걸 만들고 계신가요?', ARRAY['minjun', 'seoyeon']),
  ('TypeScript로 폼 상태 안전하게 다루기', ARRAY['yuna', 'jiho', 'seoyeon']),
  ('좋은 협업은 작은 약속에서 시작하더라고요', ARRAY['yuna', 'haneul', 'seojun']),
  ('첫 협업 프로젝트를 마치고 배운 것들', ARRAY['yuna', 'seojun', 'minjun']),
  ('팀 API 설계에서 먼저 합의한 세 가지', ARRAY['minjun'])
) AS v(title, people)
JOIN public.users u ON u.email IN (SELECT name || '@devmozip.test' FROM unnest(v.people) AS name)
JOIN public.posts p ON p.title = v.title AND p.type = 'POST'
JOIN public.users pa ON pa.id = p.author_id AND pa.email LIKE '%@devmozip.test'
ON CONFLICT (user_id, post_id) DO NOTHING;

-- 프로젝트 좋아요
INSERT INTO public.likes (user_id, project_id, created_at, updated_at)
SELECT u.id, p.id, p.created_at + INTERVAL '1 day', p.created_at + INTERVAL '1 day'
FROM (VALUES
  ('Flowmate — 우리의 집중을 연결하다', ARRAY['seojun', 'jiho', 'minjun']),
  ('Pocket — 작게 시작하는 자산 관리', ARRAY['minjun', 'haneul']),
  ('LearnLoop — 함께 배우는 작은 습관', ARRAY['jiho', 'haneul', 'yuna']),
  ('DevGarden — 개발자의 성장 정원', ARRAY['yuna']),
  ('DevLog — 함께 남기는 개발 회고', ARRAY['seoyeon', 'jiho'])
) AS v(title, people)
JOIN public.users u ON u.email IN (SELECT name || '@devmozip.test' FROM unnest(v.people) AS name)
JOIN public.projects p ON p.title = v.title
JOIN public.users h ON h.id = p.host_member_id AND h.email LIKE '%@devmozip.test'
ON CONFLICT (user_id, project_id) DO NOTHING;

-- 팔로우
INSERT INTO public.follows (follower_id, following_id, activity_notification_enabled, created_at)
SELECT a.id, b.id, FALSE, LOCALTIMESTAMP(0) - INTERVAL '10 days'
FROM (VALUES
  ('haneul', 'yuna'), ('haneul', 'seojun'), ('haneul', 'seoyeon'),
  ('seojun', 'yuna'), ('seojun', 'minjun'),
  ('yuna', 'haneul'), ('yuna', 'minjun'),
  ('minjun', 'seojun'), ('minjun', 'yuna'),
  ('seoyeon', 'jiho'), ('seoyeon', 'haneul'),
  ('jiho', 'yuna'), ('jiho', 'seoyeon')
) AS v(follower, following)
JOIN public.users a ON a.email = v.follower || '@devmozip.test'
JOIN public.users b ON b.email = v.following || '@devmozip.test'
ON CONFLICT (follower_id, following_id) DO NOTHING;

-- 넣은 결과. 회원 6, 프로젝트 8, 게시글 10(퍼간 글 2 포함), 댓글 8, 리뷰 7이면 정상이다
SELECT (SELECT count(*) FROM public.users WHERE email LIKE '%@devmozip.test') AS users,
       (SELECT count(*) FROM public.projects p JOIN public.users u ON u.id = p.host_member_id WHERE u.email LIKE '%@devmozip.test') AS projects,
       (SELECT count(*) FROM public.posts p JOIN public.users u ON u.id = p.author_id WHERE u.email LIKE '%@devmozip.test') AS posts,
       (SELECT count(*) FROM public.comments c JOIN public.users u ON u.id = c.author_id WHERE u.email LIKE '%@devmozip.test') AS comments,
       (SELECT count(*) FROM public.reviews WHERE token_hash LIKE 'demo-%') AS reviews;
COMMIT;
