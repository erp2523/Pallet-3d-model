# Pallet 3D

> **New here? Start with [GETTING-STARTED.md](GETTING-STARTED.md).** It takes you from zero to a live website you can demo in about 30 minutes, with no Mac or App Store needed.
>
> - **Website (recommended):** staff upload scans from any LiDAR scanning app at `/staff`. Customers search at `/` and view the pallet in 3D or AR on any phone or computer.
> - **iPhone app (optional, below):** built-in LiDAR capture, plus a native customer app.

Scan a pallet in the warehouse with an iPhone's LiDAR scanner and get a 3D model. Customers who look up the item can then see that exact pallet in 3D, or placed in their own room at true size.

```
 WAREHOUSE (iPhone Pro, staff mode)            SERVER (Node)                 CUSTOMER
 ┌───────────────────────────────┐   USDZ +   ┌──────────────────────┐   ┌──────────────────────────┐
 │ 1. LiDAR capture              │ dimensions │ products / scans DB  │   │ iPhone app: search →     │
 │    (Object Capture)           │ ─────────▶ │ /api/products?q=     │ ◀─│ 3D view / AR at 1:1      │
 │ 2. On-device 3D reconstruction│  thumbnail │ /models/*.usdz       │   │ (LiDAR occlusion)        │
 │ 3. Measure W×D×H, scan label  │            │ web lookup page      │ ◀─│ Safari: "View in AR"     │
 │ 4. Upload, tagged SKU/pallet  │            └──────────────────────┘   │ (no app needed)          │
 └───────────────────────────────┘                                       └──────────────────────────┘
```

## What's in it

| Part | Path | What it does |
|---|---|---|
| iOS app | `ios/` | SwiftUI app, iOS 17+. **Products** tab for customers, **Scan Pallet** tab for staff. |
| Server | `server/` | Express API that stores products, pallet scans and USDZ models, with search. |
| Customer website | `server/public/index.html` | Search, an interactive 3D viewer on any device, and "View in your space" AR on iPhone and Android. |
| Staff upload page | `server/public/staff.html` | Sign in with the staff key, drop in a .glb or .usdz file, and get a 3D preview, automatic size and thumbnail, and a QR code per scan. |

### Warehouse scanning (`ios/PalletScan/Warehouse`)
- **LiDAR capture.** Uses Apple's `ObjectCaptureSession` and `ObjectCaptureView`. They use the LiDAR depth map to find the pallet, fit a bounding box and guide you around it, with hints like "move closer" and "slow down". Laps at different heights cover the top of the load.
- **On-device reconstruction.** `PhotogrammetrySession` builds a textured USDZ model on the iPhone. No Mac or cloud is needed.
- **Measurement.** Width × depth × height are read from the model's bounding box, in real metres. They're shown in cm and inches and saved with the scan.
- **Tagging.** You enter the SKU, pallet ID/LPN, lot and quantity, or scan them from the pallet label with the camera (VisionKit barcode scanner). An unknown SKU creates a new product.
- **Review before upload.** You can spin the model, or check it in AR at true size, before you upload it.

### Customer viewing (`ios/PalletScan/Customer`)
- Search by **product name, SKU, pallet ID or lot**. A customer with a pallet ID or lot from their order gets the exact pallet that was scanned for them.
- **3D view.** Spin and zoom (SceneKit). Works on any iPhone.
- **"In your space".** A RealityKit AR view puts the pallet on the floor at 1:1 scale. On LiDAR iPhones it rebuilds the room as a mesh, so walls, furniture and people hide the model correctly. It also uses people occlusion. You can drag to move it and twist to rotate it; scaling is off so it stays true to size.
- **AR Quick Look** button, and a **share link** (`/scan/<id>`). The link opens the web page, which launches AR straight from Safari with no app installed.

## Run it

### 1. Server
```bash
cd pallet-scan/server
npm install
WAREHOUSE_API_KEY=choose-a-secret npm start     # http://0.0.0.0:8080
npm test                                        # API tests
```
The server keeps its data in `server/data/` (`db.json` plus model files). You can change that with `DATA_DIR=`. Uploads and edits need the `x-api-key` header. Search and viewing are public.

### 2. iOS app
```bash
brew install xcodegen
cd pallet-scan/ios
xcodegen                     # creates PalletScan.xcodeproj from project.yml
open PalletScan.xcodeproj
```
In Xcode, set your signing team and run the app on a real device. The simulator has no camera or LiDAR. In the app's **Settings** tab:
- Set **Server URL**. Use your Mac's LAN IP, such as `http://192.168.1.10:8080`, or your deployed HTTPS URL.
- Staff: turn on **Staff mode** and enter the **Warehouse API key**.

**Device requirements**
- Scanning needs an iPhone 12 Pro or later Pro, or an iPad Pro with LiDAR, on iOS 17+.
- Customers can browse and see the 3D view on any iPhone running iOS 17. AR works on any ARKit iPhone, and it's best on LiDAR models.

### 3. Put it online for customers
See **[DEPLOY.md](DEPLOY.md)**. It uses one-click Render hosting with HTTPS and a persistent disk, and then points the app at it.

## API

| Method | Path | Notes |
|---|---|---|
| GET | `/api/products?q=` | Searches name, SKU, category, pallet ID and lot. Each product includes its scans. |
| GET | `/api/products/:sku` | One product with its scans. |
| PUT | `/api/products/:sku` | `{name, category?, description?}` 🔑 |
| POST | `/api/products/:sku/scans` | Multipart: `glb` (.glb) and/or `model` (.usdz), `thumbnail?`, `palletId`, `lot`, `quantity`, `width`/`depth`/`height` (m), `notes`, `scannedBy` 🔑 |
| GET | `/api/scans/:id` | One scan with its product. |
| GET | `/scan/:id/qr.svg` | QR code linking to the scan's customer page. |
| DELETE | `/api/products/:sku` | Removes a product and its scans 🔑 |
| POST | `/api/demo-pallet` | Adds the demo product and pallet 🔑 |
| GET | `/api/staff/check` | Checks the staff key 🔑 |
| DELETE | `/api/scans/:id` | 🔑 |
| GET | `/models/<file>.usdz` | Served as `model/vnd.usdz+zip`, the type AR Quick Look needs. |
| GET | `/scan/:id` | Shareable web page for one scan. |

🔑 = needs `x-api-key` when `WAREHOUSE_API_KEY` is set.

## Notes and next steps
- **Scan tips:** use even lighting, and keep the background clear so the pallet is easy to separate from it. Shrink-wrap and very shiny film can reconstruct poorly. Scanning before wrapping, or using matte wrap, helps.
- **Production:** run the server behind HTTPS. Move `store.js` to a real database or to your WMS, and model files to object storage such as S3 or R2. Only `store.js` and the static `/models` route need to change.
- **Web 3D:** scans uploaded with a GLB file show in 3D on every device. Scans with only a USDZ file (for example from the iPhone app) open in AR Quick Look on iPhone; other devices get a download link instead.
