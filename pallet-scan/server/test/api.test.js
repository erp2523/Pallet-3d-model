import { test, before, after } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { createApp } from '../src/app.js';
import { buildDemoPalletGlb } from '../src/demo-pallet.js';

let server, base, dataDir;
const KEY = 'test-key';
// Minimal bytes that start like a zip (USDZ) archive.
const fakeUsdz = () => new Blob([Buffer.from('PK\x03\x04fake-usdz-body')]);

before(async () => {
  dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'pallet-scan-'));
  server = createApp({ dataDir, apiKey: KEY }).listen(0);
  await new Promise((r) => server.once('listening', r));
  base = `http://127.0.0.1:${server.address().port}`;
});
after(() => {
  server.close();
  fs.rmSync(dataDir, { recursive: true, force: true });
});

const put = (sku, body, key = KEY) =>
  fetch(`${base}/api/products/${sku}`, {
    method: 'PUT',
    headers: { 'content-type': 'application/json', 'x-api-key': key },
    body: JSON.stringify(body),
  });

const uploadScan = (sku, fields, file = fakeUsdz(), name = 'scan.usdz', field = 'model') => {
  const form = new FormData();
  for (const [k, v] of Object.entries(fields)) form.append(k, String(v));
  if (file) form.append(field, file, name);
  return fetch(`${base}/api/products/${sku}/scans`, { method: 'POST', headers: { 'x-api-key': KEY }, body: form });
};

test('rejects writes without the warehouse key', async () => {
  const res = await put('SKU-1', { name: 'x' }, 'wrong');
  assert.equal(res.status, 401);
});

test('create product, upload scan, look it up as a customer', async () => {
  assert.equal((await put('SKU-1042', { name: 'Extra Virgin Olive Oil 1L', category: 'Grocery' })).status, 200);

  const res = await uploadScan('SKU-1042', {
    palletId: 'PAL-88213', lot: 'L2026-12', quantity: 480, width: 1.2, depth: 1.0, height: 1.43,
  });
  assert.equal(res.status, 201);
  const scan = await res.json();
  assert.deepEqual(scan.dimensions, { width: 1.2, depth: 1, height: 1.43 });
  assert.match(scan.modelUrl, /^\/models\/.+\.usdz$/);

  // Model is served with the MIME type AR Quick Look needs.
  const model = await fetch(base + scan.modelUrl);
  assert.equal(model.status, 200);
  assert.equal(model.headers.get('content-type'), 'model/vnd.usdz+zip');

  // Customers can find it by name, SKU, pallet ID or lot.
  for (const q of ['olive', 'sku-1042', 'PAL-88213', 'L2026-12', 'olive oil']) {
    const hits = await (await fetch(`${base}/api/products?q=${encodeURIComponent(q)}`)).json();
    assert.equal(hits.length, 1, q);
    assert.equal(hits[0].scans[0].id, scan.id);
  }
  assert.equal((await (await fetch(`${base}/api/products?q=nothing-here`)).json()).length, 0);

  const one = await (await fetch(`${base}/api/scans/${scan.id}`)).json();
  assert.equal(one.product.name, 'Extra Virgin Olive Oil 1L');
  assert.equal(one.product.scans, undefined);

  // Shareable scan page serves the web viewer.
  const page = await fetch(`${base}/scan/${scan.id}`);
  assert.match(await page.text(), /Find your product/);
});

test('rejects uploads that are not USDZ', async () => {
  await put('SKU-2', { name: 'Thing' });
  const bad = await uploadScan('SKU-2', {}, new Blob(['not a zip']), 'scan.usdz');
  assert.equal(bad.status, 400);
  const wrongExt = await uploadScan('SKU-2', {}, fakeUsdz(), 'scan.obj');
  assert.equal(wrongExt.status, 400);
  // Nothing left behind on disk.
  assert.equal(fs.readdirSync(path.join(dataDir, 'models')).length, 1);
});

test('upload to unknown SKU is a 404 and leaves no file', async () => {
  const before = fs.readdirSync(path.join(dataDir, 'models')).length;
  assert.equal((await uploadScan('NOPE', {})).status, 404);
  assert.equal(fs.readdirSync(path.join(dataDir, 'models')).length, before);
});

test('delete scan removes it and its file', async () => {
  await put('SKU-3', { name: 'Widget' });
  const scan = await (await uploadScan('SKU-3', {})).json();
  const del = await fetch(`${base}/api/scans/${scan.id}`, { method: 'DELETE', headers: { 'x-api-key': KEY } });
  assert.equal(del.status, 204);
  assert.equal((await fetch(base + scan.modelUrl)).status, 404);
});

test('staff key check', async () => {
  assert.equal((await fetch(`${base}/api/staff/check`, { headers: { 'x-api-key': 'nope' } })).status, 401);
  assert.equal((await fetch(`${base}/api/staff/check`, { headers: { 'x-api-key': KEY } })).status, 200);
});

test('GLB-only upload (web staff page path) with QR and viewer assets', async () => {
  await put('SKU-GLB', { name: 'Glb Thing' });
  const { glb } = buildDemoPalletGlb();
  const res = await uploadScan('SKU-GLB', { palletId: 'P-1' }, new Blob([glb]), 'pallet.glb', 'glb');
  assert.equal(res.status, 201);
  const scan = await res.json();
  assert.equal(scan.modelUrl, null);
  assert.match(scan.glbUrl, /\.glb$/);
  const file = await fetch(base + scan.glbUrl);
  assert.equal(file.headers.get('content-type'), 'model/gltf-binary');
  assert.equal(Buffer.from(await file.arrayBuffer()).length, glb.length);

  const qr = await fetch(`${base}/scan/${scan.id}/qr.svg`);
  assert.equal(qr.headers.get('content-type'), 'image/svg+xml; charset=utf-8');
  assert.match(await qr.text(), /<svg/);
  assert.equal((await fetch(`${base}/scan/nope/qr.svg`)).status, 404);

  assert.equal((await fetch(`${base}/vendor/model-viewer.min.js`)).status, 200);
  assert.match(await (await fetch(`${base}/staff`)).text(), /Upload pallet scans/);
});

test('rejects a fake GLB and an upload with no model', async () => {
  await put('SKU-BAD', { name: 'Bad' });
  assert.equal((await uploadScan('SKU-BAD', {}, new Blob(['PK not glb']), 'x.glb', 'glb')).status, 400);
  assert.equal((await uploadScan('SKU-BAD', { palletId: 'x' }, null)).status, 400);
});

test('delete product removes its scans', async () => {
  await put('SKU-DEL', { name: 'Gone' });
  const scan = await (await uploadScan('SKU-DEL', {})).json();
  const del = await fetch(`${base}/api/products/SKU-DEL`, { method: 'DELETE', headers: { 'x-api-key': KEY } });
  assert.equal(del.status, 204);
  assert.equal((await fetch(`${base}/api/scans/${scan.id}`)).status, 404);
  assert.equal((await fetch(base + scan.modelUrl)).status, 404);
});

test('demo pallet button endpoint', async () => {
  assert.equal((await fetch(`${base}/api/demo-pallet`, { method: 'POST' })).status, 401);
  const res = await fetch(`${base}/api/demo-pallet`, { method: 'POST', headers: { 'x-api-key': KEY } });
  assert.equal(res.status, 201);
  const scan = await res.json();
  const glb = Buffer.from(await (await fetch(base + scan.glbUrl)).arrayBuffer());
  assert.equal(glb.subarray(0, 4).toString('latin1'), 'glTF');
  const hits = await (await fetch(`${base}/api/products?q=demo`)).json();
  assert.equal(hits[0].sku, 'DEMO-1042');
});
