import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { createApp } from './app.js';

const here = path.dirname(fileURLToPath(import.meta.url));
const dataDir = process.env.DATA_DIR ?? path.join(here, '..', 'data');
const port = Number(process.env.PORT ?? 8080);
const isProduction = process.env.NODE_ENV === 'production';

// Online, an open upload endpoint would let anyone publish models to customers.
if (isProduction && !process.env.WAREHOUSE_API_KEY) {
  console.error('Refusing to start: set WAREHOUSE_API_KEY in production.');
  process.exit(1);
}

const server = createApp({ dataDir }).listen(port, () => {
  console.log(`Pallet Scan server listening on port ${port}  (data: ${dataDir})`);
  if (!process.env.WAREHOUSE_API_KEY) console.warn('WAREHOUSE_API_KEY not set: anyone can upload scans.');
});
// Large USDZ uploads over mobile data can be slow.
server.requestTimeout = 10 * 60 * 1000;

// Let the host stop the server cleanly on redeploys.
process.on('SIGTERM', () => server.close(() => process.exit(0)));
