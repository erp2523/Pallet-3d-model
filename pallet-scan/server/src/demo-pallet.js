// Builds a realistic-looking demo pallet (EUR pallet with 5 layers of cartons)
// as a binary glTF (.glb) file, in metres, Y up. No dependencies.

const PALLET = { w: 1.2, d: 1.0 };

function boxGeometry(cx, cy, cz, sx, sy, sz) {
  // 6 faces × 4 vertices, with flat normals.
  const x0 = cx - sx / 2, x1 = cx + sx / 2, y0 = cy - sy / 2, y1 = cy + sy / 2, z0 = cz - sz / 2, z1 = cz + sz / 2;
  const faces = [
    [[1, 0, 0], [[x1, y0, z1], [x1, y0, z0], [x1, y1, z0], [x1, y1, z1]]],
    [[-1, 0, 0], [[x0, y0, z0], [x0, y0, z1], [x0, y1, z1], [x0, y1, z0]]],
    [[0, 1, 0], [[x0, y1, z1], [x1, y1, z1], [x1, y1, z0], [x0, y1, z0]]],
    [[0, -1, 0], [[x0, y0, z0], [x1, y0, z0], [x1, y0, z1], [x0, y0, z1]]],
    [[0, 0, 1], [[x0, y0, z1], [x1, y0, z1], [x1, y1, z1], [x0, y1, z1]]],
    [[0, 0, -1], [[x1, y0, z0], [x0, y0, z0], [x0, y1, z0], [x1, y1, z0]]],
  ];
  const positions = [], normals = [], indices = [];
  faces.forEach(([n, verts], f) => {
    for (const v of verts) { positions.push(...v); normals.push(...n); }
    const b = f * 4;
    indices.push(b, b + 1, b + 2, b, b + 2, b + 3);
  });
  return { positions, normals, indices };
}

function buildScene() {
  // material name → list of boxes [cx, cy, cz, sx, sy, sz]
  const parts = { wood: [], woodDark: [], carton: [], cartonAlt: [], label: [], tape: [] };
  const { w, d } = PALLET;

  // EUR pallet: 3 bottom boards, 9 blocks, 3 stringer boards, 5 top boards = 0.144 m tall.
  for (const z of [-d / 2 + 0.05, 0, d / 2 - 0.05]) parts.woodDark.push([0, 0.011, z, w, 0.022, 0.1]);
  for (const x of [-w / 2 + 0.0725, 0, w / 2 - 0.0725])
    for (const z of [-d / 2 + 0.05, 0, d / 2 - 0.05]) parts.wood.push([x, 0.022 + 0.039, z, 0.145, 0.078, 0.1]);
  for (const z of [-d / 2 + 0.05, 0, d / 2 - 0.05]) parts.woodDark.push([0, 0.1 + 0.011, z, w, 0.022, 0.1]);
  for (const x of [-w / 2 + 0.0725, -w / 4 + 0.03, 0, w / 4 - 0.03, w / 2 - 0.0725])
    parts.wood.push([x, 0.122 + 0.011, 0, 0.145, 0.022, d]);

  // Cartons: 3 × 3 per layer, 5 layers, slightly inset with small gaps.
  const cols = 3, rows = 3, layers = 5, gap = 0.008, ch = 0.25;
  const cw = (w - 0.02 - gap * (cols - 1)) / cols;
  const cd = (d - 0.02 - gap * (rows - 1)) / rows;
  let top = 0.144;
  for (let l = 0; l < layers; l++) {
    const y = top + ch / 2;
    for (let i = 0; i < cols; i++)
      for (let j = 0; j < rows; j++) {
        const x = -w / 2 + 0.01 + cw / 2 + i * (cw + gap);
        const z = -d / 2 + 0.01 + cd / 2 + j * (cd + gap);
        ((i + j + l) % 3 === 0 ? parts.cartonAlt : parts.carton).push([x, y, z, cw, ch, cd]);
        parts.tape.push([x, y + ch / 2 + 0.0008, z, 0.05, 0.0016, cd]); // tape strip on top
        if (j === rows - 1) parts.label.push([x, y - 0.03, z + cd / 2 + 0.0008, cw * 0.45, ch * 0.4, 0.0016]); // front labels
        if (i === cols - 1) parts.label.push([x + cw / 2 + 0.0008, y - 0.03, z, 0.0016, ch * 0.4, cd * 0.45]); // side labels
      }
    top += ch + 0.002;
  }
  return {
    parts,
    materials: {
      wood: [0.78, 0.62, 0.42], woodDark: [0.66, 0.51, 0.33], carton: [0.72, 0.55, 0.36],
      cartonAlt: [0.67, 0.5, 0.32], label: [0.96, 0.96, 0.94], tape: [0.62, 0.47, 0.3],
    },
    height: top,
  };
}

export function buildDemoPalletGlb() {
  const { parts, materials, height } = buildScene();
  const gltfMaterials = [], primitives = [], accessors = [], bufferViews = [], chunks = [];
  let offset = 0;

  const addView = (typed, target) => {
    const buf = Buffer.from(typed.buffer, typed.byteOffset, typed.byteLength);
    const pad = (4 - (buf.length % 4)) % 4;
    bufferViews.push({ buffer: 0, byteOffset: offset, byteLength: buf.length, target });
    chunks.push(buf, Buffer.alloc(pad));
    offset += buf.length + pad;
    return bufferViews.length - 1;
  };

  for (const [name, boxes] of Object.entries(parts)) {
    if (!boxes.length) continue;
    const pos = [], nor = [], idx = [];
    for (const b of boxes) {
      const g = boxGeometry(...b);
      const base = pos.length / 3;
      pos.push(...g.positions); nor.push(...g.normals); idx.push(...g.indices.map((i) => i + base));
    }
    const p = new Float32Array(pos), n = new Float32Array(nor), ix = new Uint32Array(idx);
    const min = [0, 1, 2].map((a) => Math.min(...pos.filter((_, i) => i % 3 === a)));
    const max = [0, 1, 2].map((a) => Math.max(...pos.filter((_, i) => i % 3 === a)));
    accessors.push({ bufferView: addView(p, 34962), componentType: 5126, count: p.length / 3, type: 'VEC3', min, max });
    const posAcc = accessors.length - 1;
    accessors.push({ bufferView: addView(n, 34962), componentType: 5126, count: n.length / 3, type: 'VEC3' });
    const norAcc = accessors.length - 1;
    accessors.push({ bufferView: addView(ix, 34963), componentType: 5125, count: ix.length, type: 'SCALAR' });
    gltfMaterials.push({
      name,
      pbrMetallicRoughness: { baseColorFactor: [...materials[name], 1], metallicFactor: 0, roughnessFactor: name === 'tape' ? 0.4 : 0.85 },
    });
    primitives.push({ attributes: { POSITION: posAcc, NORMAL: norAcc }, indices: accessors.length - 1, material: gltfMaterials.length - 1 });
  }

  const bin = Buffer.concat(chunks);
  const json = {
    asset: { version: '2.0', generator: 'pallet-scan demo' },
    scene: 0,
    scenes: [{ nodes: [0] }],
    nodes: [{ mesh: 0, name: 'DemoPallet' }],
    meshes: [{ primitives }],
    materials: gltfMaterials,
    accessors,
    bufferViews,
    buffers: [{ byteLength: bin.length }],
  };
  let jsonBuf = Buffer.from(JSON.stringify(json));
  jsonBuf = Buffer.concat([jsonBuf, Buffer.alloc((4 - (jsonBuf.length % 4)) % 4, 0x20)]);

  const header = Buffer.alloc(12);
  header.write('glTF', 0, 'latin1');
  header.writeUInt32LE(2, 4);
  header.writeUInt32LE(12 + 8 + jsonBuf.length + 8 + bin.length, 8);
  const chunkHeader = (len, type) => {
    const h = Buffer.alloc(8);
    h.writeUInt32LE(len, 0);
    h.write(type, 4, 'latin1');
    return h;
  };
  const glb = Buffer.concat([header, chunkHeader(jsonBuf.length, 'JSON'), jsonBuf, chunkHeader(bin.length, 'BIN\0'), bin]);
  return { glb, dimensions: { width: PALLET.w, depth: PALLET.d, height: Math.round(height * 1000) / 1000 } };
}
