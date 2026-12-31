# Task Sentinel quick start

<img src="icons/icon48.png" alt="" width="48" align="right">

Follow these 4 steps in order. It takes about 2 minutes.

---

## Step 1: Check that you have KDE Plasma 6

Open **System Settings** → **About this System**. Next to **KDE Plasma Version**, the number should start with **6**.

---

## Step 2: Download Task Sentinel

1. On the GitHub page, click the green **Code** button, then **Download ZIP**.
2. Extract the `.zip` file.

---

## Step 3: Install it

1. Open the extracted folder, the one with `README.md` inside.
2. Right-click an empty spot and open a terminal there.
3. Paste this and press Enter:
   ```bash
   kpackagetool6 -t Plasma/Applet -i package
   ```

When it says **Successfully installed**, you can close the terminal. You can delete the folder too.

---

## Step 4: Add it to your taskbar

1. Right-click your taskbar and choose **Add Widgets**.
2. Search for **Task Sentinel**.
3. Drag it onto the taskbar.

---

## Using Task Sentinel

1. Click the **grid icon** in your taskbar.
2. Click an app to switch to it.
3. Hover over an app for its buttons: details, minimize, close, or quit.

Apps under **background** are still running, even though their window is closed.

---

## Quick fixes

| Problem | Fix |
| --- | --- |
| Can't find it in Add Widgets | Log out and back in, then search again |
| An app won't quit | Wait a few seconds, then click **Force quit**. Unsaved work is lost |
| No `gpu` or `vram` | Your graphics card isn't supported yet. Everything else still works |
