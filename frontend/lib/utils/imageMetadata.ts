// 편집 프로그램·카메라가 이미지에 넣은 설명 정보(XMP 등)를 뺀다.
// 배포 주소(is-a.dev)의 Cloudflare 보안 규칙이 이 정보 때문에 업로드를 403으로 막는 경우를 줄인다.
// 이 정보가 없어도 이미지 데이터가 규칙에 걸리면 막힐 수 있다(docs/profile-local-images.md).
// 다시 압축하지 않고 해당 구역만 빼므로 화질은 그대로다. 사진 방향(EXIF)과 색상 정보(ICC)는 남긴다.

const text = (bytes: Uint8Array, start: number, length: number) => String.fromCharCode(...bytes.subarray(start, start + length));

function join(parts: Uint8Array[]) {
    const result = new Uint8Array(parts.reduce((sum, part) => sum + part.length, 0));
    let offset = 0;
    for (const part of parts) { result.set(part, offset); offset += part.length; }
    return result;
}

function keepJpegSegment(bytes: Uint8Array, marker: number, start: number) {
    if (marker === 0xe1) return text(bytes, start, 6) === 'Exif\0\0';
    if (marker === 0xe2) return text(bytes, start, 12) === 'ICC_PROFILE\0';
    if (marker === 0xfe) return false; // 주석
    // APP0(JFIF)와 APP14(Adobe 색상 변환)는 화면 표시에 필요하다.
    return marker < 0xe0 || marker > 0xef || marker === 0xe0 || marker === 0xee;
}

function stripJpeg(bytes: Uint8Array) {
    const parts = [bytes.subarray(0, 2)];
    let at = 2;
    while (at + 4 <= bytes.length) {
        if (bytes[at] !== 0xff) return null;
        const marker = bytes[at + 1];
        if (marker === 0xff) { at += 1; continue; }
        const end = at + 2 + (bytes[at + 2] << 8 | bytes[at + 3]);
        if (end < at + 4 || end > bytes.length) return null;
        if (keepJpegSegment(bytes, marker, at + 4)) parts.push(bytes.subarray(at, end));
        at = end;
        if (marker !== 0xda) continue;
        // 압축된 화소 구간. FF00과 재시작 표시(FFD0~D7)는 화소 데이터의 일부다.
        const start = at;
        while (at + 1 < bytes.length && (bytes[at] !== 0xff || bytes[at + 1] === 0 || bytes[at + 1] >= 0xd0 && bytes[at + 1] <= 0xd7)) at += 1;
        if (at + 1 >= bytes.length) return null;
        parts.push(bytes.subarray(start, at));
        // 이미지 끝. 뒤에 붙은 보조 이미지에도 같은 정보가 있을 수 있어 여기서 마친다.
        if (bytes[at + 1] === 0xd9) { parts.push(bytes.subarray(at, at + 2)); return join(parts); }
    }
    return null;
}

const PNG_TEXT = ['tEXt', 'zTXt', 'iTXt', 'caBX'];
function stripPng(bytes: Uint8Array) {
    const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
    const parts = [bytes.subarray(0, 8)];
    let at = 8;
    while (at + 12 <= bytes.length) {
        const end = at + 12 + view.getUint32(at);
        if (end > bytes.length) return null;
        const type = text(bytes, at + 4, 4);
        if (!PNG_TEXT.includes(type)) parts.push(bytes.subarray(at, end));
        if (type === 'IEND') return join(parts);
        at = end;
    }
    return null;
}

function stripWebp(bytes: Uint8Array) {
    const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
    const fileEnd = 8 + view.getUint32(4, true);
    if (fileEnd > bytes.length) return null;
    const parts = [bytes.subarray(0, 12)];
    let at = 12;
    while (at + 8 <= fileEnd) {
        const size = view.getUint32(at + 4, true);
        const end = at + 8 + size + size % 2;
        if (end > fileEnd) return null;
        if (text(bytes, at, 4) !== 'XMP ') parts.push(bytes.subarray(at, end));
        at = end;
    }
    if (at !== fileEnd) return null;
    const result = join(parts);
    new DataView(result.buffer).setUint32(4, result.length - 8, true);
    // VP8X 머리말의 "XMP 있음" 표시를 끈다.
    if (text(result, 12, 4) === 'VP8X') result[20] &= ~0x04;
    return result;
}

function stripGif(bytes: Uint8Array) {
    const colors = (flags: number) => flags & 0x80 ? 3 * 2 ** ((flags & 7) + 1) : 0;
    // 길이가 앞에 붙은 묶음이 0이 나올 때까지 이어진다.
    const blocksEnd = (start: number) => {
        let at = start;
        while (at < bytes.length && bytes[at] !== 0) at += bytes[at] + 1;
        return at + 1;
    };
    let at = 13 + colors(bytes[10]);
    const parts = [bytes.subarray(0, at)];
    while (at < bytes.length) {
        // 움직이는 이미지의 끝
        if (bytes[at] === 0x3b) { parts.push(bytes.subarray(at, at + 1)); return join(parts); }
        let end: number, keep = true;
        if (bytes[at] === 0x21) {
            end = blocksEnd(at + 2);
            keep = bytes[at + 1] !== 0xfe && !(bytes[at + 1] === 0xff && text(bytes, at + 3, 11) === 'XMP DataXMP');
        } else if (bytes[at] === 0x2c) end = blocksEnd(at + 11 + colors(bytes[at + 9]));
        else return null;
        if (end > bytes.length) return null;
        if (keep) parts.push(bytes.subarray(at, end));
        at = end;
    }
    return null;
}

/** 형식을 알 수 없거나 구조가 깨진 파일은 원본을 그대로 돌려준다. 형식 검사는 서버가 한다. */
export async function stripImageMetadata(file: File): Promise<File> {
    const buffer = await file.arrayBuffer().catch(() => null);
    if (!buffer) return file; // 읽지 못하는 파일의 오류는 이전처럼 전송 단계에서 안내한다.
    const bytes = new Uint8Array(buffer);
    let result: Uint8Array<ArrayBuffer> | null = null;
    if (bytes[0] === 0xff && bytes[1] === 0xd8) result = stripJpeg(bytes);
    else if (text(bytes, 0, 8) === '\x89PNG\r\n\x1a\n') result = stripPng(bytes);
    else if (bytes.length >= 12 && text(bytes, 0, 4) === 'RIFF' && text(bytes, 8, 4) === 'WEBP') result = stripWebp(bytes);
    else if (bytes.length >= 13 && /^GIF8[79]a$/.test(text(bytes, 0, 6))) result = stripGif(bytes);
    return result && result.length < bytes.length ? new File([result], file.name, { type: file.type, lastModified: file.lastModified }) : file;
}
