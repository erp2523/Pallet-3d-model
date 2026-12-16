#!/usr/bin/env node
// Adds a demo product with a 3D demo pallet to a running server, so you have
// something to show before your first real scan. Delete it later on /staff.
//
//   npm run seed-demo -- --url http://localhost:8080 --key YOUR_STAFF_KEY
//   npm run seed-demo -- --url https://your-app.onrender.com --key YOUR_STAFF_KEY
import { buildDemoPalletGlb } from '../src/demo-pallet.js';

const arg = (name, fallback) => {
  const i = process.argv.indexOf(`--${name}`);
  return i > -1 ? process.argv[i + 1] : fallback;
};
const base = (arg('url', process.env.SERVER_URL ?? 'http://localhost:8080')).replace(/\/$/, '');
const key = arg('key', process.env.WAREHOUSE_API_KEY ?? '');
const sku = 'DEMO-1042';

const call = async (path, opts) => {
  const res = await fetch(base + path, { ...opts, headers: { ...(opts.headers ?? {}), 'x-api-key': key } });
  const body = await res.json().catch(() => ({}));
  if (!res.ok) throw new Error(`${res.status} ${body.error ?? ''}`.trim());
  return body;
};

try {
  await call(`/api/products/${sku}`, {
    method: 'PUT',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({
      name: 'Demo: Extra Virgin Olive Oil 1L (case of 12)',
      category: 'Grocery',
      description: 'Demo product. 45 cases per pallet, shipped on a EUR pallet.',
    }),
  });
  const { glb, dimensions } = buildDemoPalletGlb();
  const form = new FormData();
  form.append('glb', new Blob([glb], { type: 'model/gltf-binary' }), 'demo-pallet.glb');
  Object.entries({ palletId: 'PAL-DEMO-001', lot: 'L2026-12', quantity: '45', scannedBy: 'Demo', ...dimensions })
    .forEach(([k, v]) => form.append(k, String(v)));
  const scan = await call(`/api/products/${sku}/scans`, { method: 'POST', body: form });
  console.log(`Demo pallet added.\n  Customer page: ${base}/scan/${scan.id}\n  Search:        ${base}/?q=${sku}`);
} catch (err) {
  console.error(`Could not add demo data to ${base}: ${err.message}`);
  if (/401/.test(err.message)) console.error('Check the --key value (your WAREHOUSE_API_KEY).');
  process.exit(1);
}
