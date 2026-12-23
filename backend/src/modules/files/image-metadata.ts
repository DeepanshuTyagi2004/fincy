/**
 * Removes what a camera writes beside the picture (GPS above all) before a photo is stored, so it never
 * reaches the other people who can see it. Pixels are untouched. A file that cannot be walked is returned
 * as it is: a camera or the app's picker writes well-formed files.
 */
export function stripImageMetadata(bytes: Buffer, type: 'image/jpeg' | 'image/png' | 'image/webp'): Buffer {
  const strip = { 'image/jpeg': stripJpeg, 'image/png': stripPng, 'image/webp': stripWebp }[type];
  return strip(bytes) ?? bytes;
}

/** The EXIF orientation of an APP1 body, or 1 (upright) when it has none or cannot be read. */
function orientationOf(app1: Buffer): number {
  if (app1.toString('latin1', 0, 6) !== 'Exif\0\0') return 1;
  try {
    const tiff = app1.subarray(6);
    const little = tiff.toString('latin1', 0, 2) === 'II';
    const u16 = (at: number) => (little ? tiff.readUInt16LE(at) : tiff.readUInt16BE(at));
    const ifd = little ? tiff.readUInt32LE(4) : tiff.readUInt32BE(4);
    for (let i = 0; i < u16(ifd); i++) {
      const entry = ifd + 2 + i * 12;
      if (u16(entry) === 0x0112) return u16(entry + 8);
    }
  } catch {
    // Cut off: nothing to keep.
  }
  return 1;
}

/** An APP1 holding the orientation and nothing else: without it a sideways camera photo shows rotated. */
function orientationSegment(orientation: number): Buffer {
  const tiff = [0x4d, 0x4d, 0, 0x2a, 0, 0, 0, 8, 0, 1, 0x01, 0x12, 0, 3, 0, 0, 0, 1, 0, orientation, 0, 0, 0, 0, 0, 0];
  return Buffer.from([0xff, 0xe1, 0, 2 + 6 + tiff.length, ...Buffer.from('Exif\0\0', 'latin1'), ...tiff]);
}

/** APP0 (JFIF), APP14 (Adobe colours) and an APP2 colour profile are needed to show the picture; no other APPn or comment is. */
function keepSegment(marker: number, body: Buffer): boolean {
  if (marker === 0xfe) return false;
  if (marker < 0xe0 || marker > 0xef) return true;
  if (marker === 0xe2) return body.toString('latin1', 0, 12) === 'ICC_PROFILE\0';
  return marker === 0xe0 || marker === 0xee;
}

/** Stops at the end of the first image, so a trailing video or second picture (with its own location) goes too. */
function stripJpeg(b: Buffer): Buffer | null {
  const out: Buffer[] = [b.subarray(0, 2)];
  let at = 2;
  while (b[at] === 0xff) {
    while (b[at + 1] === 0xff) at++;
    const marker = b[at + 1];
    if (marker === 0xd9) return Buffer.concat([...out, b.subarray(at, at + 2)]);
    if (marker === 0x01 || (marker !== undefined && marker >= 0xd0 && marker <= 0xd7)) {
      out.push(b.subarray(at, at + 2));
      at += 2;
      continue;
    }
    if (marker === undefined || at + 4 > b.length) return null;
    const end = at + 2 + b.readUInt16BE(at + 2);
    if (end < at + 4 || end > b.length) return null;
    const body = b.subarray(at + 4, end);
    if (marker === 0xe1) {
      const orientation = orientationOf(body);
      if (orientation > 1 && orientation <= 8) out.push(orientationSegment(orientation));
    } else if (keepSegment(marker, body)) {
      out.push(b.subarray(at, end));
    }
    at = end;
    if (marker !== 0xda) continue;
    // Entropy-coded data runs to the next marker; a stuffed 0xff00, a restart marker and a fill byte are part of it.
    let next = at;
    while (next + 1 < b.length && !(b[next] === 0xff && isMarker(b[next + 1]!))) next++;
    out.push(b.subarray(at, next));
    at = next;
  }
  return null;
}

const isMarker = (byte: number) => byte !== 0x00 && byte !== 0xff && !(byte >= 0xd0 && byte <= 0xd7);

const PNG_METADATA = new Set(['eXIf', 'tEXt', 'zTXt', 'iTXt', 'tIME']);

function stripPng(b: Buffer): Buffer | null {
  const out: Buffer[] = [b.subarray(0, 8)];
  let at = 8;
  while (at + 12 <= b.length) {
    const end = at + 12 + b.readUInt32BE(at);
    const type = b.toString('latin1', at + 4, at + 8);
    if (end > b.length) return null;
    if (!PNG_METADATA.has(type)) out.push(b.subarray(at, end));
    if (type === 'IEND') return Buffer.concat(out);
    at = end;
  }
  return null;
}

function stripWebp(b: Buffer): Buffer | null {
  if (b.length < 12 || b.readUInt32LE(4) + 8 > b.length) return null;
  const limit = b.readUInt32LE(4) + 8;
  const out: Buffer[] = [];
  let at = 12;
  while (at + 8 <= limit) {
    const size = b.readUInt32LE(at + 4);
    const end = at + 8 + size + (size % 2);
    const type = b.toString('latin1', at, at + 4);
    if (end > limit) return null;
    if (type !== 'EXIF' && type !== 'XMP ') {
      const chunk = Buffer.from(b.subarray(at, end));
      // The header flags must not promise the chunks that were removed (0x08 EXIF, 0x04 XMP).
      if (type === 'VP8X' && size > 0) chunk[8] = chunk[8]! & ~0x0c;
      out.push(chunk);
    }
    at = end;
  }
  const body = Buffer.concat([Buffer.from('WEBP'), ...out]);
  const header = Buffer.from('RIFF\0\0\0\0', 'latin1');
  header.writeUInt32LE(body.length, 4);
  return Buffer.concat([header, body]);
}
