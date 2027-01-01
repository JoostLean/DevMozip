import { describe, expect, it } from 'vitest';
import { stripImageMetadata } from './imageMetadata';

const XMP = '<?xpacket begin="" id="W5M0MpCehiHzreSzNTczkc9d"?><x:xmpmeta/><?xpacket end="w"?>';
const latin = (value: string) => [...Buffer.from(value, 'latin1')];
const u32 = (value: number) => [value >>> 24, value >>> 16 & 255, value >>> 8 & 255, value & 255];
const segment = (marker: number, data: number[]) => [0xff, marker, data.length + 2 >> 8, data.length + 2 & 255, ...data];
const pngChunk = (type: string, data: number[]) => [...u32(data.length), ...latin(type), ...data, 1, 2, 3, 4];
const webpChunk = (type: string, data: number[]) => [...latin(type), ...u32(data.length).reverse(), ...data, ...(data.length % 2 ? [0] : [])];
const webp = (chunks: number[]) => [...latin('RIFF'), ...u32(chunks.length + 4).reverse(), ...latin('WEBP'), ...chunks];
const file = (bytes: number[], type: string) => new File([new Uint8Array(bytes)], '사진.img', { type, lastModified: 1000 });
const bytesOf = async (value: File) => [...new Uint8Array(await value.arrayBuffer())];

const exif = segment(0xe1, latin('Exif\0\0MM'));
const icc = segment(0xe2, latin('ICC_PROFILE\0\x01\x01color'));
const jfif = segment(0xe0, latin('JFIF\0'));
const adobe = segment(0xee, latin('Adobe'));
const xmpSegment = segment(0xe1, latin(`http://ns.adobe.com/xap/1.0/\0${XMP}`));
// 화소 데이터 안의 FF00과 재시작 표시는 구역의 시작이 아니다.
const scan = [...segment(0xda, [1, 2, 3]), 10, 0xff, 0, 20, 0xff, 0xd0, 30];
const end = [0xff, 0xd9];

describe('이미지 설명 정보 제거', () => {
    it('JPEG에서 XMP·주석·편집 정보만 빼고 방향·색상·화소는 그대로 둔다', async () => {
        const input = file([0xff, 0xd8, ...jfif, ...exif, ...xmpSegment, ...icc, ...segment(0xed, latin('Photoshop 3.0\0')), ...segment(0xfe, latin('comment')), ...adobe, ...scan, ...end], 'image/jpeg');
        const result = await stripImageMetadata(input);
        expect(await bytesOf(result)).toEqual([0xff, 0xd8, ...jfif, ...exif, ...icc, ...adobe, ...scan, ...end]);
        expect(result).toMatchObject({ name: '사진.img', type: 'image/jpeg', lastModified: 1000 });
    });
    it('여러 번 나눠 저장한 JPEG의 화소를 모두 남기고 끝에 붙은 보조 이미지는 뺀다', async () => {
        const pixels = [...scan, ...segment(0xc4, [9, 9]), ...scan, ...end];
        const result = await stripImageMetadata(file([0xff, 0xd8, ...pixels, 0xff, 0xd8, ...xmpSegment, ...scan, ...end], 'image/jpeg'));
        expect(await bytesOf(result)).toEqual([0xff, 0xd8, ...pixels]);
    });
    it('PNG에서 글자 정보만 뺀다', async () => {
        const signature = [0x89, ...latin('PNG\r\n\x1a\n')];
        const kept = [pngChunk('IHDR', [1]), pngChunk('iCCP', [2]), pngChunk('eXIf', [3]), pngChunk('IDAT', [4, 5]), pngChunk('IEND', [])];
        const input = [...signature, ...kept[0], ...pngChunk('iTXt', latin(XMP)), ...pngChunk('tEXt', [1]), ...pngChunk('zTXt', [1]), ...kept.slice(1).flat()];
        expect(await bytesOf(await stripImageMetadata(file(input, 'image/png')))).toEqual([...signature, ...kept.flat()]);
    });
    it('WebP에서 XMP를 빼고 파일 크기와 표시를 맞춘다', async () => {
        const body = (flags: number) => [...webpChunk('VP8X', [flags, 0, 0, 0, 9, 0, 0, 9, 0, 0]), ...webpChunk('VP8 ', [1, 2, 3]), ...webpChunk('EXIF', [7, 7])];
        const result = await stripImageMetadata(file(webp([...body(0x0c), ...webpChunk('XMP ', latin(XMP))]), 'image/webp'));
        expect(await bytesOf(result)).toEqual(webp(body(0x08)));
    });
    it('GIF에서 XMP와 주석만 빼고 반복 설정과 모든 장면은 그대로 둔다', async () => {
        const head = [...latin('GIF89a'), 1, 0, 1, 0, 0x80, 0, 0, 1, 2, 3, 4, 5, 6];
        const loop = [0x21, 0xff, 11, ...latin('NETSCAPE2.0'), 3, 1, 0, 0, 0];
        const frame = [0x21, 0xf9, 4, 0, 10, 0, 0, 0, 0x2c, 0, 0, 0, 0, 1, 0, 1, 0, 0x80, 9, 9, 9, 8, 8, 8, 2, 2, 0x4c, 1, 0];
        // XMP는 길이 없이 그대로 들어가고, 뒤에 붙은 FF~00이 어디서 읽어도 끝을 찾게 한다.
        const xmp = [0x21, 0xff, 11, ...latin('XMP DataXMP'), ...latin(XMP), 1, ...Array.from({ length: 256 }, (_, i) => 255 - i), 0];
        const input = file([...head, ...loop, ...xmp, ...frame, 0x21, 0xfe, 2, 65, 66, 0, ...frame, 0x3b], 'image/gif');
        expect(await bytesOf(await stripImageMetadata(input))).toEqual([...head, ...loop, ...frame, ...frame, 0x3b]);
    });
    it.each([
        ['중간에 잘린 GIF', [...latin('GIF89a'), 1, 0, 1, 0, 0, 0, 0, 0x21, 0xfe, 9, 1]],
        ['설명 정보가 없는 JPEG', [0xff, 0xd8, ...jfif, ...scan, ...end]],
        ['중간에 잘린 JPEG', [0xff, 0xd8, ...xmpSegment, ...scan]],
        ['길이가 잘못된 JPEG', [0xff, 0xd8, 0xff, 0xe1, 0xff, 0xff, 1]],
        ['길이가 잘못된 PNG', [0x89, ...latin('PNG\r\n\x1a\n'), ...u32(999), ...latin('iTXt'), 0, 0, 0, 0]],
        ['길이가 잘못된 WebP', [...latin('RIFF'), ...u32(999).reverse(), ...latin('WEBP')]],
        ['이미지가 아닌 파일', latin('hello')],
        ['빈 파일', []],
    ])('%s은 원본을 그대로 보낸다', async (_name, bytes) => {
        const input = file(bytes, 'image/jpeg');
        expect(await stripImageMetadata(input)).toBe(input);
    });
    it('읽지 못하는 파일은 원본을 그대로 넘긴다', async () => {
        const input = file([0xff, 0xd8], 'image/jpeg');
        input.arrayBuffer = () => Promise.reject(new DOMException('read', 'NotReadableError'));
        expect(await stripImageMetadata(input)).toBe(input);
    });
});
