#!/usr/bin/env python3
"""interleave_asm.py - turn plane-after-plane graphics in a 68000 source file
into INTERLEAVED graphics (row 0 plane 0, row 0 plane 1, ...), so the blitter
can draw all planes in one blit (engine/blit.s, engine/bobs.s).

Works on blocks of dc.b / dc.w lines that follow a label, in place.

  interleave_asm.py FILE LABEL MODE [options]

MODE
  tiles    the block is a row of equal pictures, each plane after plane:
           --bytes B (per row) --rows R --planes P
  masked   each picture = mask rows, then the planes (planes are converted,
           the mask is repeated for every plane): --bytes --rows --planes
  lzpic    an LZ packed full screen (LzUnpack format: dc.l size, then
           n<128: n+1 literals, $80|n: copy n+3 from offset hi,lo):
           --bytes 40 --rows 256 --planes 5

A line '; interleaved: LABEL' is added above the label, and a block that has
it already is left alone, so running it twice does no harm.
Created By Mark Stronks, Stronkie Soft (c) 2026.
"""
import argparse, re, struct, sys


def lzpack(data):
    out = bytearray(struct.pack('>I', len(data)))
    i, n = 0, len(data)
    lits = bytearray()
    heads = {}

    def flush():
        nonlocal lits
        while lits:
            chunk = lits[:128]
            out.append(len(chunk) - 1)
            out.extend(chunk)
            lits = lits[128:]
    while i < n:
        best_len, best_off = 0, 0
        if i + 3 <= n:
            cands = heads.get(bytes(data[i:i + 3]), [])
            for j in reversed(cands[-48:]):
                off = i - j
                if off > 65535:
                    break
                l = 3
                while l < 130 and i + l < n and data[j + l] == data[i + l]:
                    l += 1
                if l > best_len:
                    best_len, best_off = l, off
                    if l == 130:
                        break
        if best_len >= 3:
            flush()
            out.append(0x80 | (best_len - 3))
            out.append(best_off >> 8)
            out.append(best_off & 255)
            for k in range(best_len):
                if i + k + 3 <= n:
                    heads.setdefault(bytes(data[i + k:i + k + 3]), []).append(i + k)
            i += best_len
        else:
            lits.append(data[i])
            if i + 3 <= n:
                heads.setdefault(bytes(data[i:i + 3]), []).append(i)
            i += 1
    flush()
    return bytes(out)


def lzunpack(p):
    size = struct.unpack('>I', p[:4])[0]
    out = bytearray()
    i = 4
    while len(out) < size:
        c = p[i]
        i += 1
        if c & 0x80:
            l = (c & 0x7f) + 3
            off = (p[i] << 8) | p[i + 1]
            i += 2
            for k in range(l):
                out.append(out[-off])
        else:
            out += p[i:i + c + 1]
            i += c + 1
    return bytes(out[:size])


def planar_to_inter(data, b, rows, planes):
    out = bytearray()
    ps = b * rows
    for y in range(rows):
        for p in range(planes):
            out += data[p * ps + y * b:p * ps + y * b + b]
    return bytes(out)


def parse_val(t):
    t = t.strip()
    if t.startswith('$'):
        return int(t[1:], 16)
    if t.startswith('0x'):
        return int(t, 16)
    return int(t)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('file')
    ap.add_argument('label')
    ap.add_argument('mode', choices=['tiles', 'masked', 'lzpic'])
    ap.add_argument('--bytes', type=int, default=2)
    ap.add_argument('--rows', type=int, default=16)
    ap.add_argument('--planes', type=int, default=5)
    a = ap.parse_args()
    lines = open(a.file).read().split('\n')
    li = next((k for k, l in enumerate(lines)
               if re.match(r'^%s:?(\s|$)' % re.escape(a.label), l)), None)
    if li is None:
        sys.exit('label %s not found' % a.label)
    if li > 0 and lines[li - 1].strip() == '; interleaved: %s' % a.label:
        print('%s: already interleaved' % a.label)
        return
    # collect data lines (the label line may hold data too)
    data = bytearray()
    size = None
    k = li
    first = True
    end = li
    while k < len(lines):
        l = lines[k]
        body = l
        if first:
            body = re.sub(r'^%s:?' % re.escape(a.label), '', l)
            first = False
        elif re.match(r'^[A-Za-z_.]', l):
            break
        m = re.match(r'^\s*dc\.([bwl])\s+(.*?)(;.*)?$', body)
        if not m:
            if body.strip() == '' or body.strip().startswith(';'):
                if data:
                    break
                k += 1
                continue
            break
        w = {'b': 1, 'w': 2, 'l': 4}[m.group(1)]
        for t in m.group(2).split(','):
            if t.strip():
                data += parse_val(t).to_bytes(w, 'big')
        end = k
        k += 1
    if a.mode == 'tiles':
        n = a.bytes * a.rows * a.planes
        if len(data) % n:
            sys.exit('%s: %d bytes is not a whole number of %d byte pictures' % (a.label, len(data), n))
        out = b''.join(planar_to_inter(data[i:i + n], a.bytes, a.rows, a.planes)
                       for i in range(0, len(data), n))
    elif a.mode == 'masked':
        ms = a.bytes * a.rows
        n = ms * (a.planes + 1)
        if len(data) % n:
            sys.exit('%s: %d bytes is not a whole number of %d byte pictures' % (a.label, len(data), n))
        out = bytearray()
        for i in range(0, len(data), n):
            mask = data[i:i + ms]
            out += planar_to_inter(mask * a.planes, a.bytes, a.rows, a.planes)
            out += planar_to_inter(data[i + ms:i + n], a.bytes, a.rows, a.planes)
        out = bytes(out)
    else:
        raw = lzunpack(bytes(data))
        need = a.bytes * a.rows * a.planes
        if len(raw) != need:
            sys.exit('%s: unpacked %d bytes, expected %d' % (a.label, len(raw), need))
        inter = planar_to_inter(raw, a.bytes, a.rows, a.planes)
        out = lzpack(inter)
        assert lzunpack(out) == inter
    new = ['; interleaved: %s' % a.label, '%s:' % a.label]
    for i in range(0, len(out), 32):
        new.append('\tdc.b\t' + ','.join('$%02x' % v for v in out[i:i + 32]))
    lines[li:end + 1] = new
    open(a.file, 'w').write('\n'.join(lines))
    print('%s: %d -> %d bytes (%s)' % (a.label, len(data), len(out), a.mode))


if __name__ == '__main__':
    main()
