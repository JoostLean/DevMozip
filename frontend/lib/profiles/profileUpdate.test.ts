import { afterEach, describe, expect, it, vi } from 'vitest';
import { changeOwnImage } from './profileUpdate';

const saved = { profileImage: '/images/profile_1_20270101000000.jpg', bannerImage: null };
afterEach(() => vi.unstubAllGlobals());

describe('프로필 이미지 전송', () => {
    it('이미지 설명 정보를 뺀 파일을 보낸다', async () => {
        const fetcher = vi.fn().mockResolvedValue(Response.json(saved));
        vi.stubGlobal('fetch', fetcher);
        const comment = [0xff, 0xfe, 0, 4, 1, 2];
        const pixels = [0xff, 0xda, 0, 3, 1, 10, 0xff, 0xd9];
        const file = new File([new Uint8Array([0xff, 0xd8, ...comment, ...pixels])], 'me.jpg', { type: 'image/jpeg' });
        await expect(changeOwnImage('profile', file)).resolves.toEqual(saved);
        const [path, init] = fetcher.mock.calls[0];
        expect(path).toContain('/api/profiles/me/images/profile');
        expect(init.method).toBe('PUT');
        const sent = init.body.get('file') as File;
        expect(sent).toMatchObject({ name: 'me.jpg', type: 'image/jpeg' });
        expect([...new Uint8Array(await sent.arrayBuffer())]).toEqual([0xff, 0xd8, ...pixels]);
    });
    it('삭제는 본문 없이 보낸다', async () => {
        const fetcher = vi.fn().mockResolvedValue(Response.json({ profileImage: null, bannerImage: null }));
        vi.stubGlobal('fetch', fetcher);
        await changeOwnImage('banner', null);
        expect(fetcher.mock.calls[0][1]).toMatchObject({ method: 'DELETE' });
        expect(fetcher.mock.calls[0][1].body).toBeUndefined();
    });
});
