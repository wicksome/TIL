#!/usr/bin/env bash
set -euo pipefail

SITE_DIR="${1:-}"
if [[ -z "$SITE_DIR" ]]; then
  echo "usage: $0 <site-dir>" >&2
  exit 1
fi

if [[ ! -d "$SITE_DIR/blog" ]]; then
  echo "missing blog output directory: $SITE_DIR/blog" >&2
  exit 1
fi

# Expose the main blog component at the site root while keeping /blog paths.
cp -a "$SITE_DIR/blog/." "$SITE_DIR/"

# Preserve tools as real static directories/files under /tools/**.
if [[ -d "$SITE_DIR/_attachments/tools" ]]; then
  mkdir -p "$SITE_DIR/tools"
  cp -a "$SITE_DIR/_attachments/tools/." "$SITE_DIR/tools/"
fi

# Publish root static files that Antora does not copy (ads.txt, robots.txt, CNAME).
ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
for f in ads.txt robots.txt CNAME; do
  if [[ -f "$ROOT_DIR/$f" ]]; then
    cp "$ROOT_DIR/$f" "$SITE_DIR/$f"
  fi
done

# Generate sitemap.xml and a client-side search index from built pages.
python3 - "$SITE_DIR" <<'PYEOF'
import json, pathlib, re, sys
site = pathlib.Path(sys.argv[1])
base = "https://wickso.me"
urls, index = [], []
for html in sorted(site.rglob("*.html")):
    rel = html.relative_to(site).as_posix()
    if rel.startswith("blog/") or rel.startswith("_/") or rel.startswith("_attachments/"):
        continue
    url = f"{base}/{rel}"
    urls.append(url)
    text = html.read_text(errors="ignore")
    m = re.search(r"<title>(.*?)</title>", text, re.S)
    title = re.sub(r"\s+", " ", m.group(1)).strip() if m else rel
    title = title.replace(" :: TIL", "").replace(" | TIL", "")
    category = rel.split("/")[1] if rel.startswith("til/") and "/" in rel[4:] else "misc"
    index.append({"title": title, "url": "/" + rel, "category": category, "path": rel})
(site / "sitemap.xml").write_text(
    '<?xml version="1.0" encoding="UTF-8"?>\n'
    '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n'
    + "".join(f"<url><loc>{u}</loc></url>\n" for u in urls)
    + "</urlset>\n")
(site / "search-index.json").write_text(json.dumps(index, ensure_ascii=False))
PYEOF
