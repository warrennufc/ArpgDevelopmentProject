// Render Claude-drawn inspiration images (SVG or HTML canvas) to JPEG with the
// pre-installed Chromium. Free and offline: no image service is called.
//
// Usage: node tools/art/inspiration/render.cjs <pack_dir> [<pack_dir> ...]
//        node tools/art/inspiration/render.cjs --all
//
// Every <name>.svg or <name>.html in a pack folder becomes <name>.jpg next to it,
// at the SVG's viewBox size (or 1600x900 for HTML), capped at 1600 px wide.
const fs = require("fs");
const path = require("path");
const { chromium } = require("playwright");

const PACKS = path.resolve(__dirname, "../../../docs/art/inspiration");

function sizeOf(file) {
  if (file.endsWith(".svg")) {
    const m = fs.readFileSync(file, "utf8").match(/viewBox="\s*[\d.-]+\s+[\d.-]+\s+([\d.]+)\s+([\d.]+)/);
    if (m) {
      const w = Number(m[1]);
      const h = Number(m[2]);
      const scale = Math.min(1, 1600 / w);
      return { width: Math.round(w * scale), height: Math.round(h * scale) };
    }
  }
  return { width: 1600, height: 900 };
}

async function main() {
  const args = process.argv.slice(2);
  const packs = args.includes("--all")
    ? fs.readdirSync(PACKS).map((d) => path.join(PACKS, d)).filter((d) => fs.statSync(d).isDirectory())
    : args.map((a) => path.resolve(a));
  if (!packs.length) {
    console.log("usage: render.cjs <pack_dir>... | --all");
    process.exit(1);
  }
  const browser = await chromium.launch();
  for (const pack of packs) {
    for (const name of fs.readdirSync(pack).filter((f) => /\.(svg|html)$/.test(f))) {
      const src = path.join(pack, name);
      const size = sizeOf(src);
      const page = await browser.newPage({ viewport: size });
      if (name.endsWith(".svg")) {
        const svg = fs.readFileSync(src, "utf8");
        await page.setContent(`<html><body style="margin:0;background:#000">${svg.replace(/<svg /, `<svg width="${size.width}" height="${size.height}" `)}</body></html>`);
      } else {
        await page.goto("file://" + src);
      }
      await page.waitForTimeout(300);
      const out = src.replace(/\.(svg|html)$/, ".jpg");
      await page.screenshot({ path: out, type: "jpeg", quality: 88 });
      await page.close();
      console.log(`${path.basename(pack)}: wrote ${path.basename(out)}`);
    }
  }
  await browser.close();
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
