// PDF 안의 설명 정보(XMP)를 지운다. 이유와 한계는 imageMetadata.ts와 같다.
// PDF는 내부 위치를 숫자로 기록하므로 빼지 않고 같은 길이의 공백으로 덮는다. 본문·이미지·제목은 바뀌지 않는다.

const PACKETS = [['<?xpacket begin', '<?xpacket end'], ['<x:xmpmeta', '</x:xmpmeta']];

/** 전자서명된 PDF는 1바이트만 바뀌어도 서명이 깨지므로 원본을 그대로 돌려준다. */
export async function stripPdfMetadata(file: File): Promise<File> {
    const buffer = await file.arrayBuffer().catch(() => null);
    if (!buffer) return file;
    const bytes = new Uint8Array(buffer);
    // 이 인코딩은 1바이트가 글자 1개라 글자 위치가 바이트 위치와 같다.
    const content = new TextDecoder('latin1').decode(bytes);
    if (!content.startsWith('%PDF-') || /\/ByteRange\s*\[/.test(content)) return file;
    let changed = false;
    for (const [open, close] of PACKETS) {
        for (let start = content.indexOf(open); start >= 0; start = content.indexOf(open, start + 1)) {
            const closing = content.indexOf(close, start);
            const end = closing < 0 ? 0 : content.indexOf('>', closing) + 1;
            if (!end) break;
            // 닫히지 않은 정보가 다음 구역까지 이어지면 다른 내용을 지울 수 있어 건너뛴다.
            const streamEnd = content.indexOf('endstream', start);
            if (streamEnd >= 0 && streamEnd < end) continue;
            bytes.fill(0x20, start, end);
            changed = true;
        }
    }
    return changed ? new File([bytes], file.name, { type: file.type, lastModified: file.lastModified }) : file;
}
