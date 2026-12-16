# Put the server online (Render)

When you're done, the server will have a permanent `https://…` address. The app on any customer's iPhone uses that address to search products and download 3D scans. Uploaded scans are kept on a disk, so they survive restarts and redeploys.

**Cost:** about $7/month for Render's Starter plan, plus about $2.50/month for a 10 GB disk. A persistent disk needs a paid plan. Check render.com/pricing for current prices.

## 1. Create the server (about 10 minutes)

1. Sign up at **render.com**. Choosing "Sign in with GitHub" is easiest.
2. In the Render dashboard, click **New +**, then **Blueprint**.
3. Connect GitHub when asked, and give Render access to the **erpbob/Erpy** repository.
4. Pick the repo, and set **Branch** to `main`.
5. Render reads `render.yaml` and shows one web service, **pallet-scan**, with a 10 GB disk. Click **Apply**.
6. Wait for the deploy to show **Live**, which takes a few minutes.

## 2. Copy two things from Render

Open the **pallet-scan** service:

- **The address** is shown at the top, like `https://pallet-scan.onrender.com`. If that name was taken, Render adds a suffix, like `https://pallet-scan-x7k2.onrender.com`.
- **The warehouse key:** go to the **Environment** tab and reveal `WAREHOUSE_API_KEY`. Render generated it randomly. Only give it to warehouse staff.

**Check it works:** open `https://<your-address>/api/health` in a browser. It should show `{"ok":true}`. The customer search page is at `https://<your-address>/`.

## 3. Start using it

Go to `https://<your-address>/staff`, sign in with the warehouse key, and upload scans. Click **Add demo pallet** to try it out. Customers use `https://<your-address>/`. See [GETTING-STARTED.md](GETTING-STARTED.md) for the full walkthrough.

## 4. (Optional) Point the iPhone app at it

In `pallet-scan/ios/PalletScan/App/AppConfig.swift`, set:

```swift
static let defaultServerURL = "https://<your-address>"
```

Then rebuild the app in Xcode. Customers need no setup: they open the app and search.

On staff phones, go to **Settings → Staff mode** and paste the **Warehouse API key**. If a phone was earlier pointed at your Mac, tap **Reset to live server**.

## 5. Updates

Every push to the branch you picked redeploys automatically. Your scans stay on the disk.

## Optional

- **Your own domain** (like `scans.yourcompany.com`): in the service, go to **Settings → Custom Domains** and follow the DNS steps. HTTPS is automatic. Update `defaultServerURL` to match.
- **Backups:** Render takes daily snapshots of the disk, which you can restore from the **Disks** section. Everything lives in `/var/data`: `db.json` plus the `models/` folder.
- **More space:** each scan is roughly 10–50 MB. 10 GB holds a few hundred scans. You can raise `sizeGB` in `render.yaml` or in the dashboard at any time.
- **Another host:** `server/Dockerfile` runs on Fly.io, Railway or any VPS. Mount a persistent volume at `/var/data` and set `WAREHOUSE_API_KEY`. In production the server refuses to start without that key.

## Getting the app to customers

The server being online is half of it. Customers also need the app:

1. Join the **Apple Developer Program**, which costs $99/year.
2. In Xcode, choose **Product → Archive**, then **Distribute App → App Store Connect**.
3. **TestFlight:** invite up to 10,000 testers by email or a public link, with no App Store review for internal testers.
4. **App Store:** submit for review so anyone can download it.

Customers without the app can still use the web page. In iPhone Safari, tapping a pallet opens it in AR.
