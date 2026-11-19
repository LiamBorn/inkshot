# Tiny Markdown -> HTML for PLAN.md (the subset it uses: headings, paragraphs, nested lists, tables, bold, code, hr).
#   python3 tools/md2html.py PLAN.md "<first heading to keep>" "<heading to stop before>" > preview/plan_body.html
import html, re, sys

def inline(t):
    t = html.escape(t, quote=False)
    t = re.sub(r"`([^`]+)`", lambda m: "<code>" + m.group(1) + "</code>", t)
    t = re.sub(r"\*\*([^*]+)\*\*", r"<strong>\1</strong>", t)
    t = re.sub(r"\[([^\]]+)\]\((https?://[^)]+)\)", r'<a href="\2">\1</a>', t)
    return t

def convert(lines):
    out, i, n = [], 0, len(lines)
    para = []
    def flush():
        if para:
            out.append("<p>" + inline(" ".join(x.strip() for x in para)) + "</p>")
            para.clear()
    while i < n:
        ln = lines[i]
        if not ln.strip():
            flush(); i += 1; continue
        m = re.match(r"^(#{1,4}) (.*)$", ln)
        if m:
            flush()
            lvl = len(m.group(1)) + 0
            text = m.group(2)
            sid = re.sub(r"[^a-z0-9]+", "-", text.lower()).strip("-")[:40]
            out.append(f'<h{lvl} id="{sid}">{inline(text)}</h{lvl}>')
            i += 1; continue
        if ln.strip() == "---":
            flush(); out.append("<hr>"); i += 1; continue
        if ln.lstrip().startswith("|"):
            flush()
            rows = []
            while i < n and lines[i].lstrip().startswith("|"):
                rows.append(lines[i].strip()); i += 1
            cells = lambda r: [c.strip() for c in r.strip("|").split("|")]
            head = cells(rows[0]); body = [cells(r) for r in rows[2:]]
            t = ['<div class="tablewrap"><table><thead><tr>' + "".join(f"<th>{inline(c)}</th>" for c in head) + "</tr></thead><tbody>"]
            for r in body:
                t.append("<tr>" + "".join(f"<td>{inline(c)}</td>" for c in r) + "</tr>")
            t.append("</tbody></table></div>")
            out.append("".join(t)); continue
        m = re.match(r"^(\s*)([-*]|\d+\.) (.*)$", ln)
        if m:
            flush()
            # gather the list block (items + continuation lines)
            block = []
            while i < n and (re.match(r"^(\s*)([-*]|\d+\.) ", lines[i]) or (lines[i].startswith("  ") and lines[i].strip())):
                block.append(lines[i]); i += 1
            out.append(list_html(block)); continue
        para.append(ln); i += 1
    flush()
    return "\n".join(out)

def list_html(block):
    # items: (indent, ordered, text with continuations)
    items = []
    for ln in block:
        m = re.match(r"^(\s*)([-*]|\d+\.) (.*)$", ln)
        if m:
            items.append([len(m.group(1)), m.group(2)[0].isdigit(), m.group(3)])
        else:
            items[-1][2] += " " + ln.strip()
    def render(start, indent):
        html_, j = [], start
        ordered = items[start][1]
        html_.append("<ol>" if ordered else "<ul>")
        while j < len(items) and items[j][0] >= indent:
            if items[j][0] > indent:
                sub, j = render(j, items[j][0])
                html_[-1] = html_[-1][:-5] + sub + "</li>"
                continue
            html_.append("<li>" + inline(items[j][2]) + "</li>")
            j += 1
        html_.append("</ol>" if ordered else "</ul>")
        return "".join(html_), j
    res, _ = render(0, items[0][0])
    return res

if __name__ == "__main__":
    src, first, stop = sys.argv[1], sys.argv[2], (sys.argv[3] if len(sys.argv) > 3 else None)
    lines = open(src, encoding="utf-8").read().split("\n")
    a = next(k for k, l in enumerate(lines) if l.startswith("#") and first in l)
    b = next((k for k, l in enumerate(lines) if stop and l.startswith("#") and stop in l and k > a), len(lines))
    print(convert(lines[a:b]))
