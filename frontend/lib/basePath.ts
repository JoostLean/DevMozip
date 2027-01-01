/**
 * 사이트가 놓이는 하위 경로. next.config.ts의 basePath와 같은 값이며 빌드할 때 정해진다.
 * 배포본(next build)은 /devmozip, 로컬 개발(next dev)은 하위 경로 없이 실행한다.
 * next/link·useRouter·서버 액션은 Next가 자동으로 붙인다. fetch, 이미지 src, 일반 a 태그, window.location,
 * Location 헤더에는 붙지 않으므로 아래 함수를 쓴다. DB와 화면 상태에는 접두어 없는 경로(/images/..., /projects/...)를 둔다.
 */
export const BASE_PATH = process.env.NODE_ENV === 'development' ? '' : '/devmozip';

/** 사이트 안의 절대 경로에만 접두어를 붙인다. 외부 주소와 data:·blob: 주소는 그대로 둔다. */
export function withBasePath(path: string): string {
    if (!path.startsWith('/') || path.startsWith('//')) return path;
    return path === '/' ? BASE_PATH || '/' : BASE_PATH + path;
}

/** 브라우저에서 이 사이트의 BFF(/api/...)를 부른다. */
export function apiFetch(path: string, init?: RequestInit): Promise<Response> {
    return fetch(withBasePath(path), init);
}
