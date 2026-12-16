import path from 'node:path';
import fs from 'node:fs';
import crypto from 'node:crypto';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';
import express from 'express';
import multer from 'multer';
import QRCode from 'qrcode';
import { createStore } from './store.js';
import { buildDemoPalletGlb } from './demo-pallet.js';

const here = path.dirname(fileURLToPath(import.meta.url));
const publicDir = path.join(here, '..', 'public');
const require = createRequire(import.meta.url);
const modelViewerJs = require.resolve('@google/model-viewer/dist/model-viewer.min.js');
const MAX_FILE_BYTES = 200 * 1024 * 1024;

// Each upload field: accepted extension and the bytes the file must start with.
const FILE_RULES = {
  model: { ext: '.usdz', test: (name) => /\.usdz$/i.test(name), magic: 'PK', label: 'USDZ' }, // zip archive
  glb: { ext: '.glb', test: (name) => /\.glb$/i.test(name), magic: 'glTF', label: 'GLB' },
  thumbnail: { test: (_n, mime) => /^image\/(jpeg|png|webp)$/.test(mime) },
};

const parseDim = (v) => {
  const n = Number(v);
  return Number.isFinite(n) && n > 0 && n < 100 ? Math.round(n * 1000) / 1000 : null;
};

const fileStartsWith = (file, magic) => {
  const head = Buffer.alloc(magic.length);
  const fd = fs.openSync(file, 'r');
  try {
    fs.readSync(fd, head, 0, magic.length, 0);
  } finally {
    fs.closeSync(fd);
  }
  return head.toString('latin1') === magic;
};

// Adds the URLs clients need. Paths are relative to the server root.
const fileUrl = (f) => (f ? `/models/${f}` : null);
const present = (scan) =>
  scan && {
    ...scan,
    modelUrl: fileUrl(scan.modelFile),
    glbUrl: fileUrl(scan.glbFile),
    thumbnailUrl: fileUrl(scan.thumbnailFile),
    viewerUrl: `/scan/${scan.id}`,
  };
const presentProduct = (p) => p && { ...p, scans: p.scans.map(present) };

export function createApp({ dataDir, apiKey = process.env.WAREHOUSE_API_KEY } = {}) {
  const store = createStore(dataDir);
  const app = express();
  app.set('trust proxy', true);
  app.disable('x-powered-by');
  app.use(express.json({ limit: '1mb' }));

  const upload = multer({
    storage: multer.diskStorage({
      destination: store.modelsDir,
      filename: (_req, file, cb) => {
        const ext = FILE_RULES[file.fieldname].ext ?? (path.extname(file.originalname).toLowerCase() || '.jpg');
        cb(null, crypto.randomUUID() + ext);
      },
    }),
    limits: { fileSize: MAX_FILE_BYTES, files: 3 },
    fileFilter: (_req, file, cb) => {
      const rule = FILE_RULES[file.fieldname];
      if (rule && rule.test(file.originalname, file.mimetype)) return cb(null, true);
      const err = new Error(rule?.label ? `"${file.originalname}" is not a .${rule.ext.slice(1)} file` : `Unexpected file "${file.originalname}"`);
      cb(Object.assign(err, { status: 400 }));
    },
  });

  // Writes come from staff (web upload page or warehouse app) and need the
  // key when one is configured. Customer reads are open.
  const keyMatches = (given) => {
    if (!apiKey) return true;
    const a = Buffer.from(String(given ?? ''));
    const b = Buffer.from(apiKey);
    return a.length === b.length && crypto.timingSafeEqual(a, b);
  };
  const requireStaff = (req, res, next) => {
    if (keyMatches(req.get('x-api-key'))) return next();
    res.status(401).json({ error: 'Wrong or missing staff key' });
  };

  app.get('/api/health', (_req, res) => res.json({ ok: true }));
  app.get('/api/staff/check', requireStaff, (_req, res) => res.json({ ok: true }));

  app.get('/api/products', (req, res) => {
    res.json(store.search(req.query.q).map(presentProduct));
  });

  app.get('/api/products/:sku', (req, res) => {
    const p = store.getProduct(req.params.sku);
    if (!p) return res.status(404).json({ error: 'Product not found' });
    res.json(presentProduct(p));
  });

  app.put('/api/products/:sku', requireStaff, (req, res) => {
    const { name, description, category } = req.body ?? {};
    if (!name || typeof name !== 'string') return res.status(400).json({ error: 'name is required' });
    const sku = req.params.sku.trim();
    if (!sku || sku.length > 64) return res.status(400).json({ error: 'SKU must be 1–64 characters' });
    res.json(presentProduct(store.upsertProduct({ sku, name: name.trim(), description, category })));
  });

  app.delete('/api/products/:sku', requireStaff, (req, res) => {
    if (!store.deleteProduct(req.params.sku)) return res.status(404).json({ error: 'Product not found' });
    res.status(204).end();
  });

  app.post(
    '/api/products/:sku/scans',
    requireStaff,
    upload.fields([
      { name: 'model', maxCount: 1 },
      { name: 'glb', maxCount: 1 },
      { name: 'thumbnail', maxCount: 1 },
    ]),
    (req, res, next) => {
      const usdz = req.files?.model?.[0];
      const glb = req.files?.glb?.[0];
      const thumb = req.files?.thumbnail?.[0];
      const cleanup = () => [usdz, glb, thumb].forEach((f) => f && fs.rmSync(f.path, { force: true }));
      try {
        if (!usdz && !glb) {
          cleanup();
          return res.status(400).json({ error: 'Attach a 3D model: a .glb file, a .usdz file, or both' });
        }
        for (const [file, rule] of [[usdz, FILE_RULES.model], [glb, FILE_RULES.glb]]) {
          if (file && !fileStartsWith(file.path, rule.magic)) {
            cleanup();
            return res.status(400).json({ error: `"${file.originalname}" is not a valid ${rule.label} file` });
          }
        }
        const b = req.body;
        const dims = { width: parseDim(b.width), depth: parseDim(b.depth), height: parseDim(b.height) };
        const scan = store.addScan(req.params.sku, {
          palletId: b.palletId?.trim(),
          lot: b.lot?.trim(),
          quantity: b.quantity ? parseInt(b.quantity, 10) || null : null,
          dimensions: dims.width && dims.depth && dims.height ? dims : null,
          notes: b.notes,
          scannedBy: b.scannedBy,
          modelFile: usdz?.filename,
          glbFile: glb?.filename,
          thumbnailFile: thumb?.filename,
        });
        res.status(201).json(present(scan));
      } catch (err) {
        cleanup();
        next(err);
      }
    },
  );

  // One-click demo data for showing the system before the first real scan.
  app.post('/api/demo-pallet', requireStaff, (_req, res) => {
    const sku = 'DEMO-1042';
    store.upsertProduct({
      sku,
      name: 'Demo: Extra Virgin Olive Oil 1L (case of 12)',
      category: 'Grocery',
      description: 'Demo product. 45 cases per pallet, shipped on a EUR pallet.',
    });
    const { glb, dimensions } = buildDemoPalletGlb();
    const glbFile = `${crypto.randomUUID()}.glb`;
    fs.writeFileSync(path.join(store.modelsDir, glbFile), glb);
    const scan = store.addScan(sku, {
      palletId: 'PAL-DEMO-001', lot: 'L2026-12', quantity: 45, dimensions, scannedBy: 'Demo', glbFile,
    });
    res.status(201).json(present(scan));
  });

  app.get('/api/scans/:id', (req, res) => {
    const scan = store.getScan(req.params.id);
    if (!scan) return res.status(404).json({ error: 'Scan not found' });
    const { scans: _omit, ...product } = store.getProduct(scan.sku) ?? {};
    res.json({ ...present(scan), product });
  });

  app.delete('/api/scans/:id', requireStaff, (req, res) => {
    if (!store.deleteScan(req.params.id)) return res.status(404).json({ error: 'Scan not found' });
    res.status(204).end();
  });

  // QR code for a scan's public page: print it on the pallet label or packing slip.
  app.get('/scan/:id/qr.svg', async (req, res, next) => {
    if (!store.getScan(req.params.id)) return res.status(404).end();
    try {
      const url = `${req.protocol}://${req.get('host')}/scan/${req.params.id}`;
      res.type('image/svg+xml').send(await QRCode.toString(url, { type: 'svg', margin: 1 }));
    } catch (err) {
      next(err);
    }
  });

  // Content types matter: Safari needs the USDZ type to open AR Quick Look.
  app.use(
    '/models',
    express.static(store.modelsDir, {
      maxAge: '7d',
      immutable: true,
      setHeaders: (res, file) => {
        if (file.endsWith('.usdz')) res.type('model/vnd.usdz+zip');
        if (file.endsWith('.glb')) res.type('model/gltf-binary');
      },
    }),
  );

  app.get('/vendor/model-viewer.min.js', (_req, res) => res.sendFile(modelViewerJs, { maxAge: '7d' }));
  app.use(express.static(publicDir, { extensions: ['html'] })); // /staff → staff.html
  app.get('/scan/:id', (_req, res) => res.sendFile(path.join(publicDir, 'index.html')));

  app.use((err, _req, res, _next) => {
    if (err instanceof multer.MulterError) {
      const msg = err.code === 'LIMIT_FILE_SIZE' ? 'File is too large (max 200 MB)' : err.message;
      return res.status(400).json({ error: msg });
    }
    res.status(err.status ?? 500).json({ error: err.status ? err.message : 'Internal error' });
    if (!err.status) console.error(err);
  });

  return app;
}
