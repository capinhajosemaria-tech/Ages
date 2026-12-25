"""Checks .glb models before they go into the game, with numpy only (no Blender).
Run: python blender/check_glb.py <file.glb or folder> ...
One line per model: triangles (empty: without area, they cost and draw nothing), materials (each one a draw call per copy), size in metres, weight of the file.
ERROR: numbers that are not numbers, corners that don't exist, no UVs or normals. note: worth a look, often meant."""
import json, os, struct, sys
import numpy as np

TYPES = {5120: 'i1', 5121: 'u1', 5122: '<i2', 5123: '<u2', 5125: '<u4', 5126: '<f4'}
WIDTH = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}


def read(path):
    """The description of the model and a function that gives any of its lists."""
    data = open(path, 'rb').read()
    if len(data) < 20 or data[:4] != b'glTF': raise ValueError('not a .glb file')
    n = struct.unpack_from('<I', data, 12)[0]
    js, blob = json.loads(data[20:20 + n]), data[28 + n:]

    def array(i):
        a = js['accessors'][i]; view = js['bufferViews'][a['bufferView']]
        kind, w = np.dtype(TYPES[a['componentType']]), WIDTH[a['type']]
        step = view.get('byteStride') or kind.itemsize * w
        start = view.get('byteOffset', 0) + a.get('byteOffset', 0)
        out = np.ndarray((a['count'], w), kind, blob, start, (step, kind.itemsize))
        return out[:, 0] if w == 1 else out
    return js, array


def check(path):
    """[line, errors, notes] of one model."""
    js, array = read(path)
    errors, notes, tris, thin, mats = [], [], 0, 0, set()
    low, high = np.full(3, np.inf), np.full(3, -np.inf)
    for mesh in js.get('meshes', []):
        for i, part in enumerate(mesh['primitives']):
            name = js['materials'][part['material']].get('name', '?') if 'material' in part else 'none'
            mats.add(name); at = part['attributes']; where = '%s (%s)' % (name, mesh.get('name', i))
            if part.get('mode', 4) != 4: notes.append('%s is not made of triangles' % where); continue
            v = array(at['POSITION']).astype(float)
            f = (array(part['indices']) if 'indices' in part else np.arange(len(v))).astype(np.int64)
            if len(f) == 0: errors.append('%s is empty' % where); continue
            if len(f) % 3 or f.max() >= len(v): errors.append('%s points at corners that do not exist' % where); continue
            for kind in ('POSITION', 'NORMAL', 'TEXCOORD_0'):
                if kind not in at: errors.append('%s has no %s' % (where, kind))
                elif not np.isfinite(array(at[kind])).all(): errors.append('%s has broken numbers in %s' % (where, kind))
            low, high = np.fmin(low, v.min(0)), np.fmax(high, v.max(0))
            a, b, c = (v[f[k::3]] for k in range(3))
            seen = np.linalg.norm(np.cross(b - a, c - a), axis=1) >= 1e-10
            tris += len(a); thin += int((~seen).sum())
            if 'NORMAL' in at:
                used = np.unique(f.reshape(-1, 3)[seen])  # corners of empty triangles are never drawn
                bad = int((abs(np.linalg.norm(array(at['NORMAL'])[used], axis=1) - 1) > .05).sum())
                if bad: notes.append('%s: %d normals are not of length 1' % (where, bad))
    if not tris: errors.append('no triangles')
    size = ' x '.join('%.1f' % s for s in high - low) if tris else '-'
    line = '%-28s %7d triangles (%2d%% empty) %3d materials  %s m  %d KB' % (os.path.basename(path), tris, 100 * thin // max(tris, 1), len(mats), size, os.path.getsize(path) // 1024)
    return line, errors, notes


def main(args):
    files = []
    for a in args:
        if os.path.isdir(a): files += sorted(os.path.join(d, f) for d, _, fs in os.walk(a) for f in fs if f.endswith('.glb'))
        else: files.append(a)
    if not files: print(__doc__); return 2
    failed = 0
    for path in files:
        try: line, errors, notes = check(path)
        except (OSError, ValueError, KeyError, IndexError, TypeError, struct.error) as e: line, errors, notes = os.path.basename(path), ['cannot be read: %s' % e], []
        print(line)
        for e in errors: print('  ERROR', e)
        for n in notes: print('  note', n)
        failed += bool(errors)
    print('%d models, %d with errors' % (len(files), failed))
    return 1 if failed else 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
