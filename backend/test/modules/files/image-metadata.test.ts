import { describe, expect, it } from 'vitest';
import { stripImageMetadata } from '../../../src/modules/files/image-metadata.js';

const u16 = (n: number) => Buffer.from([n >> 8, n & 0xff]);
const segment = (marker: number, body: Buffer) => Buffer.concat([Buffer.from([0xff, marker]), u16(body.length + 2), body]);
const SOI = Buffer.from([0xff, 0xd8]);
const EOI = Buffer.from([0xff, 0xd9]);
const JFIF = segment(0xe0, Buffer.from('JFIF\0'));
const ICC = segment(0xe2, Buffer.from('ICC_PROFILE\0\x01\x01icc', 'latin1'));
const DQT = segment(0xdb, Buffer.from([0, 1, 2]));
/** Entropy data with a stuffed 0xff, a restart marker and a fill byte, then a second progressive scan. */
const SCANS = Buffer.concat([
  segment(0xda, Buffer.from([1])),
  Buffer.from([0x11, 0xff, 0x00, 0x22, 0xff, 0xd0, 0x33]),
  segment(0xda, Buffer.from([2])),
  Buffer.from([0x44, 0xff]),
]);

/** An EXIF APP1 with an orientation and a pointer to GPS data, in either byte order. */
function exif(orientation: number | null, little = false) {
  const w16 = (n: number) => (little ? Buffer.from([n & 0xff, n >> 8]) : u16(n));
  const w32 = (n: number) => (little ? Buffer.concat([w16(n & 0xffff), w16(n >>> 16)]) : Buffer.concat([w16(n >>> 16), w16(n & 0xffff)]));
  const entry = (tag: number, type: number, value: Buffer) => Buffer.concat([w16(tag), w16(type), w32(1), value]);
  const entries = [entry(0x8825, 4, w32(100))];
  if (orientation !== null) entries.push(entry(0x0112, 3, Buffer.concat([w16(orientation), w16(0)])));
  const tiff = Buffer.concat([Buffer.from(little ? 'II' : 'MM'), w16(42), w32(8), w16(entries.length), ...entries, w32(0), Buffer.from('GPSDATA')]);
  return segment(0xe1, Buffer.concat([Buffer.from('Exif\0\0'), tiff]));
}

const jpeg = (...parts: Buffer[]) => Buffer.concat([SOI, ...parts]);
/** The only EXIF that may stay: one entry, the orientation. */
const orientationOnly = (value: number) =>
  segment(
    0xe1,
    Buffer.concat([Buffer.from('Exif\0\0MM\0*\0\0\0\x08\0\x01\x01\x12\0\x03\0\0\0\x01\0', 'latin1'), Buffer.from([value, 0, 0, 0, 0, 0, 0])]),
  );

describe('jpeg', () => {
  it('drops EXIF (GPS), XMP, IPTC, comments, extra APP2 and anything after the image; keeps the picture', () => {
    const photo = jpeg(
      JFIF,
      exif(null),
      segment(0xe1, Buffer.from('http://ns.adobe.com/xap/1.0/\0GPSXMP')),
      segment(0xed, Buffer.from('IPTCGPS')),
      segment(0xfe, Buffer.from('comment GPS')),
      segment(0xe2, Buffer.from('MPF\0')),
      ICC,
      DQT,
      SCANS,
      EOI,
      Buffer.from('trailing video with GPS'),
    );
    expect(stripImageMetadata(photo, 'image/jpeg')).toEqual(jpeg(JFIF, ICC, DQT, SCANS, EOI));
  });

  it('keeps only the orientation, so a sideways camera photo is still shown upright', () => {
    for (const little of [false, true]) {
      expect(stripImageMetadata(jpeg(exif(6, little), DQT, SCANS, EOI), 'image/jpeg')).toEqual(jpeg(orientationOnly(6), DQT, SCANS, EOI));
    }
    // Upright needs no tag.
    expect(stripImageMetadata(jpeg(exif(1), DQT, EOI), 'image/jpeg')).toEqual(jpeg(DQT, EOI));
  });

  it('copes with fill bytes, restart markers outside a scan and EXIF it cannot read', () => {
    const odd = jpeg(Buffer.from([0xff]), DQT, Buffer.from([0xff, 0x01]), segment(0xe1, Buffer.from('Exif\0\0junk')), EOI);
    expect(stripImageMetadata(odd, 'image/jpeg')).toEqual(jpeg(DQT, Buffer.from([0xff, 0x01]), EOI));
  });

  it('leaves bytes it cannot walk as they are', () => {
    for (const broken of [
      jpeg(Buffer.from([0xff, 0xe0, 1, 2, 3, 4])),
      jpeg(Buffer.from([0xff, 0xe0, 0, 0])),
      jpeg(DQT, Buffer.from([0x00])),
      jpeg(DQT),
      jpeg(segment(0xda, Buffer.from([1])), Buffer.from([0x11])),
      jpeg(Buffer.from([0xff, 0xe0, 0])),
    ]) {
      expect(stripImageMetadata(broken, 'image/jpeg')).toBe(broken);
    }
  });
});

describe('png', () => {
  const SIG = Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
  const chunk = (type: string, data = 'x') => {
    const length = Buffer.alloc(4);
    length.writeUInt32BE(data.length);
    return Buffer.concat([length, Buffer.from(type + data), Buffer.from('crc!')]);
  };

  it('drops the metadata chunks and anything after the end', () => {
    const image = [chunk('IHDR'), chunk('IDAT'), chunk('IEND', '')];
    const photo = Buffer.concat([SIG, image[0]!, chunk('eXIf', 'GPS'), chunk('tEXt'), chunk('zTXt'), chunk('iTXt'), chunk('tIME'), image[1]!, image[2]!, Buffer.from('GPS')]);
    expect(stripImageMetadata(photo, 'image/png')).toEqual(Buffer.concat([SIG, ...image]));
  });

  it('leaves a cut-off file as it is', () => {
    for (const broken of [Buffer.concat([SIG, chunk('IHDR')]), Buffer.concat([SIG, Buffer.from([0, 0, 0, 99]), Buffer.from('IDATdata')])]) {
      expect(stripImageMetadata(broken, 'image/png')).toBe(broken);
    }
  });
});

describe('webp', () => {
  const chunk = (type: string, data: Buffer) => {
    const size = Buffer.alloc(4);
    size.writeUInt32LE(data.length);
    return Buffer.concat([Buffer.from(type), size, data, Buffer.alloc(data.length % 2)]);
  };
  const webp = (...chunks: Buffer[]) => {
    const body = Buffer.concat([Buffer.from('WEBP'), ...chunks]);
    const size = Buffer.alloc(4);
    size.writeUInt32LE(body.length);
    return Buffer.concat([Buffer.from('RIFF'), size, body]);
  };
  const vp8x = (flags: number) => chunk('VP8X', Buffer.from([flags, 0, 0, 0, 0, 0, 0, 0, 0, 0]));
  const pixels = chunk('VP8 ', Buffer.from('pixels!'));

  it('drops EXIF and XMP, clears their flags and fixes the size', () => {
    const photo = webp(vp8x(0x2c), pixels, chunk('EXIF', Buffer.from('GPS')), chunk('XMP ', Buffer.from('GPS2')));
    expect(stripImageMetadata(photo, 'image/webp')).toEqual(webp(vp8x(0x20), pixels));
  });

  it('leaves a cut-off file as it is', () => {
    const overlong = webp(pixels);
    overlong.writeUInt32LE(99, 16);
    for (const broken of [webp(pixels).subarray(0, 18), overlong]) {
      expect(stripImageMetadata(broken, 'image/webp')).toBe(broken);
    }
  });
});
