import { describe, expect, it } from 'vitest';
import { stripPdfMetadata } from './pdfMetadata';

const XMP = '<?xpacket begin="" id="W5M0MpCehiHzreSzNTczkc9d"?><x:xmpmeta xmlns:x="adobe:ns:meta/"><a/></x:xmpmeta><?xpacket end="w"?>';
const stream = (data: string) => `<</Length ${data.length}>>stream\n${data}\nendstream\n`;
const pdf = (content: string) => new File([Buffer.from(content, 'latin1')], '이력서.pdf', { type: 'application/pdf', lastModified: 1000 });
const textOf = async (file: File) => Buffer.from(await file.arrayBuffer()).toString('latin1');
const blank = (value: string) => ' '.repeat(value.length);

describe('PDF 설명 정보 제거', () => {
    it('설명 정보를 모두 같은 길이의 공백으로 덮고 나머지는 그대로 둔다', async () => {
        const bare = '<x:xmpmeta xmlns:x="adobe:ns:meta/"><b/></x:xmpmeta>';
        const build = (first: string, second: string) => `%PDF-1.7\n%\xe2\xe3\xcf\xd3\x80\x9f\n${stream(first)}${stream('\x00\xff\x81 page <b>')}${stream(second)}%%EOF\n`;
        const result = await stripPdfMetadata(pdf(build(XMP, bare)));
        expect(await textOf(result)).toBe(build(blank(XMP), blank(bare)));
        expect(result).toMatchObject({ name: '이력서.pdf', type: 'application/pdf', lastModified: 1000 });
    });
    it('닫히지 않은 설명 정보 때문에 다른 구역을 지우지 않는다', async () => {
        const broken = stream('<?xpacket begin="" ?>');
        const result = await stripPdfMetadata(pdf(`%PDF-1.7\n${broken}${stream('page')}${stream(XMP)}%%EOF\n`));
        expect(await textOf(result)).toBe(`%PDF-1.7\n${broken}${stream('page')}${stream(blank(XMP))}%%EOF\n`);
    });
    it.each([
        ['전자서명된 PDF', `%PDF-1.7\n<</Type/Sig/ByteRange [0 10 20 30]>>\n${stream(XMP)}%%EOF\n`],
        ['설명 정보가 없는 PDF', `%PDF-1.7\n${stream('page')}%%EOF\n`],
        ['PDF가 아닌 파일', XMP],
        ['빈 파일', ''],
    ])('%s은 원본을 그대로 보낸다', async (_name, content) => {
        const input = pdf(content);
        expect(await stripPdfMetadata(input)).toBe(input);
    });
});
