#!/usr/bin/env bash
set -euo pipefail

BLOG_DIR="$(cd "$(dirname "$0")/.." && pwd)"
ROOT_DIR="$(cd "$BLOG_DIR/.." && pwd)"
PAGES_DIR="$BLOG_DIR/docs/modules/ROOT/pages"
TIL_PAGES_DIR="$PAGES_DIR/til"
ASSETS_DIR="$BLOG_DIR/docs/modules/ROOT/assets"
ATTACHMENTS_DIR="$ASSETS_DIR/attachments"
TOOLS_ATTACH_DIR="$ATTACHMENTS_DIR/tools"
NAV_FILE="$BLOG_DIR/docs/modules/ROOT/nav.adoc"
ABOUT_SRC_FILE="$ROOT_DIR/about.adoc"
PRIVACY_SRC_FILE="$ROOT_DIR/privacy.adoc"
INDEX_SRC_FILE="$ROOT_DIR/index.adoc"

mkdir -p "$PAGES_DIR" "$ATTACHMENTS_DIR"
rm -rf "$TIL_PAGES_DIR"
mkdir -p "$TIL_PAGES_DIR"
rm -rf "$TOOLS_ATTACH_DIR"
mkdir -p "$TOOLS_ATTACH_DIR"

while IFS= read -r -d '' file; do
  rel="${file#"$ROOT_DIR"/}"
  base="$(basename "$rel")"

  if [[ "$rel" == _old/* ]]; then
    continue
  fi

  if [[ "$rel" == "pages.adoc" ]]; then
    continue
  fi

  if [[ "$rel" == "index.adoc" ]]; then
    continue
  fi

  if [[ "$rel" == "about.adoc" || "$rel" == "privacy.adoc" ]]; then
    continue
  fi

  if [[ "$base" == .* ]]; then
    continue
  fi

  target="$TIL_PAGES_DIR/$rel"
  mkdir -p "$(dirname "$target")"
  cp "$file" "$target"
done < <(
  find "$ROOT_DIR" \
    -path "$ROOT_DIR/.git" -prune -o \
    -path "$BLOG_DIR" -prune -o \
    -path "$ROOT_DIR/_old" -prune -o \
    -type f -name '*.adoc' -print0 | sort -z
)

if [[ -d "$ROOT_DIR/tools" ]]; then
  while IFS= read -r -d '' file; do
    rel="${file#"$ROOT_DIR/tools"/}"
    rel="${rel#/}"
    base="$(basename "$rel")"

    if [[ "$base" == .* ]]; then
      continue
    fi

    target="$TOOLS_ATTACH_DIR/$rel"
    mkdir -p "$(dirname "$target")"
    cp "$file" "$target"
  done < <(find "$ROOT_DIR/tools" -type f -print0 | sort -z)
fi

# index.adoc (blog home post list) is generated below.

if [[ -f "$ABOUT_SRC_FILE" ]]; then
  cp "$ABOUT_SRC_FILE" "$PAGES_DIR/about.adoc"
else
  cat > "$PAGES_DIR/about.adoc" <<'ABOUT'
= About

This page introduces the Documents site.
ABOUT
fi

if [[ -f "$PRIVACY_SRC_FILE" ]]; then
  cp "$PRIVACY_SRC_FILE" "$PAGES_DIR/privacy.adoc"
fi


# Generate blog pages: home post list, categories, tags, tools cards, all pages.
python3 - "$PAGES_DIR" "$TOOLS_ATTACH_DIR" "$ROOT_DIR" <<'PYEOF'
import datetime, html, pathlib, re, subprocess, sys
from collections import defaultdict

pages = pathlib.Path(sys.argv[1]); tools_dir = pathlib.Path(sys.argv[2]); root = pathlib.Path(sys.argv[3])
til = pages / "til"

def slug(s):
    s = s.strip().lower().replace(" ", "-")
    return re.sub(r"[^0-9a-z\-_가-힣]", "", s) or "misc"


# Last-modified date per source file from git history (checkout mtimes are useless in CI).
git_dates = {}
try:
    out = subprocess.run(
        ["git", "-C", str(root), "log", "--format=@%cs", "--name-only", "--", "*.adoc"],
        capture_output=True, text=True, timeout=120).stdout
    cur = ""
    for line in out.splitlines():
        if line.startswith("@"):
            cur = line[1:].strip()
        elif line.strip() and cur:
            git_dates.setdefault(line.strip(), cur)
except Exception:
    git_dates = {}

# Normalize diagram blocks in copied pages so the diagram extension renders
# them instead of showing raw source. Covered forms (surveyed across posts):
#   [puml] / [plantuml] / [ditaa] / [mermaid] with optional extra attributes
#     (e.g. [ditaa, align="center"], [plantuml,align="center"]) and an
#     optional .Title line before the delimiter
#   [source,puml] / [source,plantuml] / [source,mermaid] / [source,ditaa]
#   ```puml / ```plantuml / ```mermaid / ```ditaa markdown fences
#   [source] or bare delimited blocks whose first line is @startuml/@start...
# Lines inside an existing delimited block are left alone (syntax examples,
# e.g. the [plantuml] example inside a [source] block in asciidoc/README).
for f in til.rglob("*.adoc"):
    lines = f.read_text(errors="ignore").splitlines()
    out, delim, changed = [], None, False
    fence = False
    pending = False  # diagram attribute emitted; next delimiter opens it
    def kind_of(name):
        return name if name in ("mermaid", "ditaa") else "plantuml"
    def block_start(i):
        # Index of the delimiter line for a block starting at/after i,
        # skipping an optional .Title line; None if there is no delimiter.
        j = i
        if j < len(lines) and re.fullmatch(r"\.(?!\.\.\.)[^\s].*", lines[j].strip()):
            j += 1
        if j < len(lines) and re.fullmatch(r"(\.{4,}|-{4,})", lines[j].strip()):
            return j
        return None
    def first_content_is_diagram(delim_idx):
        k = delim_idx + 1
        while k < len(lines) and not lines[k].strip():
            k += 1
        return k < len(lines) and bool(re.match(r"@start\w+", lines[k].strip()))
    i = 0
    while i < len(lines):
        line = lines[i]
        stripped = line.strip()
        if fence:
            if stripped == "```":
                out.append("...."); fence = False
            else:
                out.append(line)
            i += 1; continue
        if delim:
            out.append(line)
            if stripped == delim:
                delim = None
            i += 1; continue
        fm = re.fullmatch(r"```\s*(puml|plantuml|plnatuml|mermaid|ditaa)", stripped)
        if fm:
            out.append(f"[{kind_of(fm.group(1))}]"); out.append("....")
            fence = True; changed = True; i += 1; continue
        m = re.fullmatch(r"\[(?:source,\s*)?(puml|plantuml|plnatuml|mermaid|ditaa)(?:,[^\]]*)?\]", stripped)
        if m and block_start(i + 1) is not None:
            out.append(f"[{kind_of(m.group(1))}]"); pending = True; changed = True; i += 1; continue
        # [source] (or other plain attribute) wrapping @start... source,
        # and bare delimited blocks starting with @start...
        if re.fullmatch(r"\[source\]", stripped):
            d = block_start(i + 1)
            if d is not None and first_content_is_diagram(d):
                out.append("[plantuml]"); pending = True; changed = True; i += 1; continue
        if pending and re.fullmatch(r"(\.{4,}|-{4,})", stripped):
            out.append(line); delim = stripped; pending = False; i += 1; continue
        if re.fullmatch(r"(\.{4,}|-{4,})", stripped) and first_content_is_diagram(i):
            out.append("[plantuml]"); out.append(line)
            delim = stripped; changed = True; i += 1; continue
        if re.fullmatch(r"(\.{4,}|-{4,}|={4,}|_{4,}|\*{4,}|\+{4,})", stripped):
            delim = stripped
        out.append(line); i += 1
    if changed:
        f.write_text("\n".join(out) + "\n")

posts = []
for f in sorted(til.rglob("*.adoc")):
    rel = f.relative_to(til).as_posix()
    text = f.read_text(errors="ignore")
    lines = text.splitlines()
    title = next((l[2:].strip() for l in lines if l.startswith("= ")), rel[:-5])
    attrs = {}
    for l in lines[:40]:
        m = re.match(r":([\w-]+):\s*(.*)", l)
        if m: attrs[m.group(1)] = m.group(2).strip()
    tags = [x.strip() for x in attrs.get("page-tags", "").split(",") if x.strip()]
    category = rel.split("/")[0] if "/" in rel else "misc"
    src = root / rel
    date = (attrs.get("page-date") or attrs.get("revdate") or git_dates.get(rel)
            or (datetime.date.fromtimestamp(src.stat().st_mtime).isoformat() if src.exists() else ""))
    posts.append(dict(title=title, url="/til/" + rel[:-5] + ".html", category=category,
                      tags=tags, date=date,
                      ai=attrs.get("page-ai-generated", "").lower() == "true"))
posts.sort(key=lambda p: (p["date"], p["title"].lower()), reverse=True)

def item(p):
    ai = ' <span class="ai-badge">AI 작성</span>' if p["ai"] else ""
    tags = "".join(f'<a class="tag-chip" href="/tags/{slug(t)}.html">#{html.escape(t)}</a>' for t in p["tags"])
    tags = f'<div class="post-tags">{tags}</div>' if tags else ""
    # Keep the original datetime (time/offset included) in the attribute;
    # post-dates.js renders it as a local-timezone YYYY-MM-DD in the browser.
    # The initial text is the date part only, so no timestamp flashes pre-JS.
    m = re.match(r"\d{4}-\d{2}-\d{2}", p["date"])
    date = (f'<time class="post-date" datetime="{html.escape(p["date"], quote=True)}">'
            f'{m.group(0) if m else html.escape(p["date"])}</time>') if p["date"] else '<span class="post-date"></span>'
    return (f'<article class="post-item">{date}<div class="post-main"><div class="post-meta">'
            f'<a href="/categories/{slug(p["category"])}.html">{html.escape(p["category"].upper())}</a>{ai}</div>'
            f'<h2 class="post-title"><a href="{p["url"]}">{html.escape(p["title"])}</a></h2>{tags}</div></article>')

def listing(title, items, role=""):
    body = "\n".join(item(p) for p in items)
    role_line = f":page-role: {role}\n" if role else ""
    return f"= {title}\n{role_line}\n++++\n<div class=\"post-list\">\n{body}\n</div>\n++++\n"

# Home: paginated post list, 30 per page (/, /page/2.html, ...).
PER_PAGE = 30
total_pages = max(1, (len(posts) + PER_PAGE - 1) // PER_PAGE)

def page_url(n):
    return "/" if n == 1 else f"/page/{n}.html"

def pagination(current):
    if total_pages <= 1:
        return ""
    parts = []
    if current > 1:
        parts.append(f'<a class="blog-pagination-link" href="{page_url(current - 1)}">이전</a>')
    else:
        parts.append('<span class="blog-pagination-link is-disabled">이전</span>')
    for n in range(1, total_pages + 1):
        if n == current:
            parts.append(f'<span class="blog-pagination-link is-current" aria-current="page">{n}</span>')
        else:
            parts.append(f'<a class="blog-pagination-link" href="{page_url(n)}">{n}</a>')
    if current < total_pages:
        parts.append(f'<a class="blog-pagination-link" href="{page_url(current + 1)}">다음</a>')
    else:
        parts.append('<span class="blog-pagination-link is-disabled">다음</span>')
    return '<nav class="blog-pagination" aria-label="페이지">' + "".join(parts) + "</nav>"

for n in range(1, total_pages + 1):
    chunk = posts[(n - 1) * PER_PAGE:n * PER_PAGE]
    content = (
        "= Today I Learned\n:page-role: home\n"
        ":description: 개발하면서 배운 것들을 기록하는 TIL 노트와 브라우저에서 바로 쓰는 도구 모음\n\n"
        "++++\n<div class=\"post-list\">\n" + "\n".join(item(p) for p in chunk) + "\n</div>\n"
        + pagination(n) + "\n++++\n")
    if n == 1:
        (pages / "index.adoc").write_text(content)
    else:
        (pages / "page").mkdir(exist_ok=True)
        (pages / "page" / f"{n}.adoc").write_text(content)
(pages / "pages.adoc").write_text(listing("All Pages", posts))

by_cat, by_tag = defaultdict(list), defaultdict(list)
for p in posts:
    by_cat[p["category"]].append(p)
    for t in p["tags"]: by_tag[t].append(p)

(pages / "categories").mkdir(exist_ok=True)
cat_items = "".join(
    f'<article class="post-item"><h2 class="post-title"><a href="/categories/{slug(c)}.html">{html.escape(c)}</a></h2>'
    f'<p class="post-desc">글 {len(v)}개</p></article>'
    for c, v in sorted(by_cat.items(), key=lambda kv: kv[0].lower()))
(pages / "categories.adoc").write_text(f"= 카테고리\n\n++++\n<div class=\"post-list\">{cat_items}</div>\n++++\n")
for c, v in by_cat.items():
    (pages / "categories" / f"{slug(c)}.adoc").write_text(listing(c, v))

(pages / "tags").mkdir(exist_ok=True)
tag_items = "".join(
    f'<a class="tag-chip tag-chip-lg" href="/tags/{slug(t)}.html">#{html.escape(t)} {len(v)}</a>'
    for t, v in sorted(by_tag.items(), key=lambda kv: kv[0].lower()))
(pages / "tags.adoc").write_text(f"= 태그\n\n++++\n<div class=\"tag-cloud\">{tag_items}</div>\n++++\n")
for t, v in by_tag.items():
    (pages / "tags" / f"{slug(t)}.adoc").write_text(listing(f"#{t}", v))

TOOL_DESC = {
    "json": "JSON을 보기 좋게 정렬하고 검증합니다",
    "json-diff": "두 JSON의 차이를 비교합니다",
    "emoji-converter": "이모지와 유니코드를 변환합니다",
    "mybatis-log-to-sql": "MyBatis 로그를 실행 가능한 SQL로 바꿉니다",
    "timezone": "시간대를 변환합니다",
    "rfc": "RFC 문서를 읽기 좋게 포맷합니다",
    "urge-to-take-annual-paid-leave": "연차 촉진 관련 도구입니다",
    "skeleton": "새 도구 템플릿입니다",
    "redirect-with-message": "메시지와 함께 리다이렉트합니다",
}
cards = []
for f in sorted(tools_dir.rglob("*.html")):
    rel = f.relative_to(tools_dir).as_posix()
    m = re.search(r"<title>([^<]*)</title>", f.read_text(errors="ignore"), re.I)
    name = rel[:-len("/index.html")] if rel.endswith("/index.html") else rel[:-5]
    title = (m.group(1).strip() if m and m.group(1).strip() else name.split("/")[-1].replace("-", " ").title())
    url = "/tools/" + (name if rel.endswith("/index.html") else rel)
    desc = TOOL_DESC.get(name.split("/")[-1], "브라우저에서 바로 쓰는 도구입니다")
    cards.append(f'<a class="tool-card" href="{url}"><span class="tool-card-title">{html.escape(title)}</span>'
                 f'<span class="tool-card-desc">{html.escape(desc)}</span>'
                 f'<span class="tool-card-link">열기 →</span></a>')
(pages / "tools.adoc").write_text(
    "= Tools\n\n++++\n<div class=\"tool-cards\">\n" + "\n".join(cards) + "\n</div>\n++++\n")

(pages.parent / "nav.adoc").write_text(
    "* xref:index.adoc[글]\n* xref:categories.adoc[카테고리]\n* xref:tags.adoc[태그]\n"
    "* xref:tools.adoc[Tools]\n* xref:about.adoc[About]\n* xref:privacy.adoc[Privacy]\n")
PYEOF
