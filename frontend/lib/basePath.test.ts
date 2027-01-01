import { readdirSync, readFileSync } from 'node:fs';
import path from 'node:path';
import { afterEach, describe, expect, it, vi } from 'vitest';
import nextConfig from '@/next.config';
import { BASE_PATH, apiFetch, withBasePath } from './basePath';

const ROOT = path.resolve(import.meta.dirname, '..');
// 백엔드(BACKEND_URL)를 직접 부르는 서버 코드와 apiFetch 자신만 fetch를 그대로 쓴다.
const SERVER_FETCH = ['app/api/health/route.ts', 'app/images/[filename]/route.ts', 'lib/auth/backend.ts', 'lib/auth/refresh.ts', 'lib/basePath.ts'];
const sources = ['app', 'components', 'lib'].flatMap(folder => readdirSync(path.join(ROOT, folder), { recursive: true, encoding: 'utf8' })
    .map(name => `${folder}/${name.replaceAll('\\', '/')}`)
    .filter(name => /\.tsx?$/.test(name) && !/\.test\.tsx?$/.test(name)));
const matching = (pattern: RegExp) => sources.filter(name => pattern.test(readFileSync(path.join(ROOT, name), 'utf8')));

afterEach(() => { vi.unstubAllGlobals(); vi.unstubAllEnvs(); vi.resetModules(); });

describe('사이트 하위 경로', () => {
    it('Next 설정과 같은 값을 쓴다', () => {
        expect(nextConfig.basePath).toBe(BASE_PATH);
    });
    it('사이트 안의 절대 경로에만 붙인다', () => {
        expect(withBasePath('/')).toBe('/devmozip');
        expect(withBasePath('/login?next=%2F')).toBe('/devmozip/login?next=%2F');
        expect(withBasePath('/images/feed_1.png')).toBe('/devmozip/images/feed_1.png');
        for (const value of ['https://cdn.test/a.png', '//cdn.test/a.png', 'data:image/png;base64,AA', 'blob:https://site.test/1', '#main', ''])
            expect(withBasePath(value)).toBe(value);
    });
    it('로컬 개발(next dev)에서는 하위 경로를 붙이지 않는다', async () => {
        vi.stubEnv('NODE_ENV', 'development');
        vi.resetModules();
        const local = await import('./basePath');
        expect(local.BASE_PATH).toBe('');
        expect((await import('@/next.config')).default.basePath).toBe('');
        expect(local.withBasePath('/')).toBe('/');
        expect(local.withBasePath('/login?next=%2F')).toBe('/login?next=%2F');
        expect(local.withBasePath('/images/feed_1.png')).toBe('/images/feed_1.png');
    });
    it('BFF 요청의 경로만 바꾸고 옵션은 그대로 넘긴다', async () => {
        const fetcher = vi.fn().mockResolvedValue(new Response('{}'));
        vi.stubGlobal('fetch', fetcher);
        const init = { method: 'POST', body: '{}' };
        await apiFetch('/api/files', init);
        expect(fetcher).toHaveBeenCalledWith('/devmozip/api/files', init);
    });
    it('운영 쿠키는 하위 경로로 제한하고 개발 쿠키는 백엔드 WebSocket에도 보낸다', async () => {
        vi.stubEnv('NODE_ENV', 'production');
        vi.resetModules();
        expect((await import('./auth/cookies')).cookieOptions).toMatchObject({ path: '/devmozip', secure: true, httpOnly: true });
        vi.stubEnv('NODE_ENV', 'development');
        vi.resetModules();
        expect((await import('./auth/cookies')).cookieOptions.path).toBe('/');
    });
});

// Next가 하위 경로를 자동으로 붙이지 않는 곳에 접두어 없는 경로가 다시 들어오는 것을 막는다.
describe('하위 경로 누락 검사', () => {
    it('브라우저 코드는 fetch 대신 apiFetch를 쓴다', () => {
        expect(matching(/(?<![\w.])fetch\(/).sort()).toEqual([...SERVER_FETCH].sort());
    });
    it('이미지 주소와 문서 이동에 절대 경로를 그대로 쓰지 않는다', () => {
        expect(matching(/\bsrc=(?:"|\{['"`])\//)).toEqual([]);
        expect(matching(/location\.(?:assign|replace)\(['"`]\/|location\.href\s*=\s*['"`]\//)).toEqual([]);
        expect(matching(/Location: ?['"`]\//)).toEqual([]);
    });
});
