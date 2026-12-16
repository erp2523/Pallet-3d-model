// Tiny JSON-file store. Swap for Postgres/your WMS later: the API layer only
// uses the methods exported here.
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';

export function createStore(dataDir) {
  fs.mkdirSync(path.join(dataDir, 'models'), { recursive: true });
  const dbFile = path.join(dataDir, 'db.json');
  let db = { products: {}, scans: {} };
  if (fs.existsSync(dbFile)) db = JSON.parse(fs.readFileSync(dbFile, 'utf8'));

  const save = () => {
    const tmp = dbFile + '.tmp';
    fs.writeFileSync(tmp, JSON.stringify(db, null, 2));
    fs.renameSync(tmp, dbFile);
  };

  const scansFor = (sku) =>
    Object.values(db.scans)
      .filter((s) => s.sku === sku)
      .sort((a, b) => b.scannedAt.localeCompare(a.scannedAt));

  const withScans = (p) => p && { ...p, scans: scansFor(p.sku) };

  return {
    modelsDir: path.join(dataDir, 'models'),

    upsertProduct({ sku, name, description = '', category = '' }) {
      const existing = db.products[sku];
      db.products[sku] = {
        sku,
        name: name ?? existing?.name ?? sku,
        description: description || existing?.description || '',
        category: category || existing?.category || '',
        createdAt: existing?.createdAt ?? new Date().toISOString(),
        updatedAt: new Date().toISOString(),
      };
      save();
      return withScans(db.products[sku]);
    },

    getProduct(sku) {
      return withScans(db.products[sku]);
    },

    // Matches SKU, product name/description, and the pallet ID or lot of any
    // scan, so a customer can look up "their" exact pallet from an order.
    search(q) {
      const term = (q ?? '').trim().toLowerCase();
      const all = Object.values(db.products);
      const hits = !term
        ? all
        : all.filter((p) => {
            const hay = [p.sku, p.name, p.description, p.category]
              .concat(scansFor(p.sku).flatMap((s) => [s.palletId, s.lot]))
              .join(' ')
              .toLowerCase();
            return term.split(/\s+/).every((t) => hay.includes(t));
          });
      return hits
        .map(withScans)
        .sort((a, b) => a.name.localeCompare(b.name));
    },

    addScan(sku, fields) {
      if (!db.products[sku]) throw Object.assign(new Error(`Unknown SKU ${sku}`), { status: 404 });
      const id = crypto.randomUUID();
      const scan = {
        id,
        sku,
        palletId: fields.palletId || '',
        lot: fields.lot || '',
        quantity: fields.quantity ?? null,
        dimensions: fields.dimensions ?? null, // metres: { width, depth, height }
        notes: fields.notes || '',
        scannedBy: fields.scannedBy || '',
        modelFile: fields.modelFile ?? null, // USDZ (best for iPhone AR)
        glbFile: fields.glbFile ?? null, // GLB (3D in any browser, Android AR)
        thumbnailFile: fields.thumbnailFile ?? null,
        scannedAt: new Date().toISOString(),
      };
      db.scans[id] = scan;
      db.products[sku].updatedAt = scan.scannedAt;
      save();
      return scan;
    },

    getScan(id) {
      return db.scans[id];
    },

    deleteScan(id) {
      const scan = db.scans[id];
      if (!scan) return false;
      delete db.scans[id];
      save();
      for (const f of [scan.modelFile, scan.glbFile, scan.thumbnailFile]) {
        if (f) fs.rmSync(path.join(this.modelsDir, f), { force: true });
      }
      return true;
    },

    // Removes a product and all of its scans and files.
    deleteProduct(sku) {
      if (!db.products[sku]) return false;
      for (const s of scansFor(sku)) this.deleteScan(s.id);
      delete db.products[sku];
      save();
      return true;
    },
  };
}
