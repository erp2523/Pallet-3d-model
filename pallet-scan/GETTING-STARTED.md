# How to get your 3D pallet website running

This guide takes you from nothing to a working website you can show your boss. You'll scan a real pallet with your iPhone and put it on the site.

**You don't need to know how to code.** You'll only click buttons and copy and paste.

---

## What you're building

Your website will have **two pages**:

| Page | Who uses it | What it does |
|---|---|---|
| **Staff page** (`/staff`) | You and your coworkers | Upload a 3D scan of a pallet. Needs a password. |
| **Customer page** (`/`) | Your customers | Search for a product and see the real pallet in 3D. On a phone, they can place it on their floor at real size. |

---

## What you need

- ✅ **An iPhone with LiDAR.** That's an iPhone 12 Pro, 13 Pro, 14 Pro, 15 Pro, 16 Pro or newer, including the "Pro Max" models. A regular iPhone without "Pro" in the name doesn't have LiDAR.
- ✅ **A computer** (any kind) with a web browser, for the setup in Part 1.
- ✅ **Your GitHub login.** The code is already saved there.
- ✅ **A credit or debit card.** Hosting the website costs about **$10 a month**.
- ⏱️ **About 45 minutes** in total.

---

# PART 1: Put the website on the internet (about 15 minutes)

You'll use a service called **Render** to run your website. Think of it as renting a small computer on the internet that stays on all the time.

### Step 1: Make a Render account
1. On your computer, go to **https://render.com**.
2. Click **Get Started** (or **Sign Up**).
3. Choose **GitHub** to sign up.
4. If GitHub asks "Authorize Render?", click **Authorize**.

### Step 2: Connect your code
1. In Render, click the **New +** button at the top, or the **+ New** button.
2. Pick **Blueprint** from the list.
3. You'll see "Connect a repository".
   - If you see **erpbob/Erpy** in the list, click **Connect** next to it.
   - If you **don't** see it, click **Configure GitHub** (or **Configure account**). On the GitHub page that opens, under **Repository access**, choose **erpbob/Erpy**, then click **Save**. Go back to Render and it'll be in the list.

### Step 3: Choose the right version of the code
1. Render asks for a **Blueprint Name**. Type anything, like `pallet-3d`.
2. For **Branch**, pick **`main`**. ⚠️ **This is important.** The website is only on this branch.
3. Render shows what it will create: a web service called **pallet-scan** with a **disk**. The disk is where your scans are stored.
4. Click **Apply** (or **Deploy Blueprint**).
5. If it asks for a payment card, add it. The plan is called **Starter**. Free plans can't keep your scans; they'd disappear.

### Step 4: Wait for it to finish
1. Click on **pallet-scan** to open it.
2. You'll see text scrolling by. That's Render setting things up.
3. Wait until you see a green **Live** label. This takes about 3–5 minutes.

### Step 5: Write down two things 📝
Open a notes app and save these two things. You'll need them a lot.

**A) Your website address**
- On the **pallet-scan** page, near the top, there's a link that looks like **`https://pallet-scan.onrender.com`** (yours might have extra letters, like `pallet-scan-ab12.onrender.com`).
- Copy it into your notes.

**B) Your staff password**
- On the left side, click **Environment**.
- Find the line that says **`WAREHOUSE_API_KEY`**.
- Click the 👁️ eye icon to show it. It's a long jumble of letters and numbers.
- Copy it into your notes. **This is your staff password.** Only give it to people who should upload scans.

### Step 6: Check it works ✅
1. Open a new browser tab.
2. Go to **your website address** from your notes.
3. You should see a page that says **"Find your product"**.

🎉 **Your website is live on the internet.**

---

# PART 2: Try it with the demo pallet (2 minutes)

Before scanning anything real, add a ready-made sample pallet so you can see how it works.

1. Go to **your website address** with **`/staff`** at the end.
   *Example: `https://pallet-scan.onrender.com/staff`*
2. Paste your **staff password** and click **Sign in**.
3. Scroll down to **Uploaded products** and click **Add demo pallet**.
4. Now go to **your website address** (without `/staff`) and type **demo** in the search box.
5. You'll see a stack of boxes on a pallet. **Drag it with your mouse** to spin it around.
6. Try the same address on **your phone**. Tap **View in your space** to put the pallet on your floor.

---

# PART 3: Scan a real pallet with your iPhone (about 15 minutes)

### Step 7: Get the free scanning app
1. On your iPhone, open the **App Store**.
2. Search for **Scaniverse** and install it. It's free.
3. Open it and allow **camera access** when it asks.

> Can't use Scaniverse? Any free LiDAR scanning app works if it can **export as GLB or USDZ**. Two examples are **Polycam** and **KIRI Engine**.

### Step 8: Get the pallet ready
- 🚶 Make sure you can **walk all the way around** it.
- 💡 Use **even lighting**. Avoid bright sun on one side and shadow on the other.
- 📦 Shiny plastic wrap scans poorly. If you can, scan before wrapping, or use matte wrap.
- 🧹 Move other stuff away from it.

### Step 9: Scan it
1. In Scaniverse, tap the big **+** (or **New Scan**) button.
2. If it asks what you're scanning, choose the **medium or large object** option. If it asks for a mode, pick **Mesh**.
3. Press the record button.
4. **Walk slowly** in a full circle around the pallet, about 1–2 steps away. Keep the whole pallet on the screen.
5. Do a **second circle holding the phone up high**, pointing down a bit, so it sees the top.
6. Press stop.
7. When it asks how to process, choose the **detail** option (not "speed"), and wait. This takes about 1–2 minutes.

### Step 10: Save the 3D file
1. Open your finished scan.
2. Tap **Share** (or the share icon ⬆️), then **Export Model** (or **Export**).
3. Choose **GLB**. If there's a size or quality choice, pick **medium**.
4. Choose **Save to Files** and save it somewhere easy to find, like **On My iPhone → Downloads**.
5. *(Optional)* Do it again and choose **USDZ**. This gives slightly better quality on iPhones, but GLB alone is fine.

> If GLB isn't offered, save just the **USDZ**. It will still work on iPhones.

---

# PART 4: Put your scan on the website (3 minutes)

You can do this **right on your iPhone**.

### Step 11: Upload it
1. On your iPhone, open **Safari** and go to **your website address + `/staff`**.
2. Sign in with your **staff password**. Tick **Remember on this device** so you don't have to type it again.
3. Tap the box that says **Drop .glb and/or .usdz files here, or click to choose**.
4. Tap **Browse** (or **Choose File**), go to **Downloads**, and pick your **.glb** file.
5. Wait a moment. **A 3D preview of your pallet appears**, and the **width, depth and height fill in by themselves**. Check that they look about right.
6. Fill in:
   - **SKU**: your product code (required).
   - **Product name**: what customers will see (required).
   - **Pallet ID**, **Lot** and **Units on pallet**: optional, but helpful.
7. Tap **Upload scan** and wait for the green **Uploaded** message.
8. Tap **Show QR code**. That's the code your boss will scan.

### Step 12: Check it as a customer ✅
1. Go to **your website address** (no `/staff`).
2. Search for your **SKU**.
3. Your real pallet appears in 3D. 🎉

---

# PART 5: Show your boss (5 minutes)

**Before the meeting:** have the website open on your laptop and the **QR code** ready on the staff page. You can also screenshot it or print it.

**The demo:**

1. **Explain the problem** in one sentence:
   *"Customers can't see what they're actually getting until it shows up."*

2. **Show the customer page on your laptop.** Search the SKU. Spin the pallet around and point out the size, measured automatically.

3. **Hand your boss the QR code.** Ask them to point their **phone camera** at it.
   - The pallet opens in 3D on their phone. **No app to download.**
   - Have them tap **View in your space**. The pallet appears **on the office floor at its real size**.

4. **Show how easy it is for staff.** On `/staff`, upload a scan in about a minute, then search for it on the customer page right away.

5. **Cost:**
   - 💵 About **$10/month** for the website.
   - 📱 **Free** scanning app, using iPhones you already have.
   - 🚫 No App Store fees, and nothing for customers to install.

---

# After the demo

- **Remove the demo pallet:** on `/staff`, click **Delete product** next to *"Demo: Extra Virgin Olive Oil…"*.
- **Let coworkers upload:** send them the `/staff` address and the staff password.
- **Change the password:** in Render, go to **Environment**, edit `WAREHOUSE_API_KEY`, and save.
- **Link from your store or emails:** link to `your-address/?q=SKU` (replace `SKU` with the product code), or include a pallet's QR code on the packing slip.

---

# 🆘 If something goes wrong

| What you see | What to do |
|---|---|
| Render never shows **Live**, or shows **Failed** | Click **Logs** in Render and look for red text. Make sure you picked branch `main` in Step 3. |
| **"That key is not right"** on the staff page | Copy the password again from Render → Environment. Make sure no spaces got copied at the start or end. |
| Your `.glb` file is greyed out and you can't tap it | Make sure you're on the latest version of the site, then try again. If it still won't pick, upload from a computer instead: AirDrop the file to a Mac, or email it to yourself. |
| **"is not a .glb file"** | Export again from the scanning app and choose **GLB** or **USDZ**, not OBJ, PLY or FBX. |
| The upload is very slow or fails | The file may be too big. Export at **medium** or **low** quality (under about 50 MB) and use Wi-Fi. |
| The size numbers look wrong | Just type the real size into **Width**, **Depth** and **Height** before uploading. |
| No **View in your space** button | That button only shows on phones. On a computer, you can still spin the 3D model. |
| The pallet looks lumpy or has holes | Scan again more slowly, with better light, and do the second high circle. |
| The site says "not found" | Check the address. The staff page is `/staff`, and the customer page has nothing after the `.com`. |
