"""Tiny Markdown -> HTML for the plan notes: headings, pipe tables, lists (2 levels), blockquotes, code spans,
fenced code, bold / italic, links, paragraphs. Good enough for our own NOTES.md files, nothing more."""
import html, re

def inline(s):
    s = html.escape(s, quote=False)
    s = re.sub(r"`([^`]+)`", lambda m: "<code>" + m.group(1) + "</code>", s)
    s = re.sub(r"\*\*([^*]+)\*\*", r"<strong>\1</strong>", s)
    s = re.sub(r"(?<![\w*])\*([^*\n]+)\*(?![\w*])", r"<em>\1</em>", s)
    s = re.sub(r"(?<![\w])_([^_\n]+)_(?![\w])", r"<em>\1</em>", s)
    s = re.sub(r"\[([^\]]+)\]\((https?://[^)]+)\)", r'<a href="\2" target="_blank" rel="noopener">\1</a>', s)
    return s

def cells(row):
    row = row.strip()
    if row.startswith("|"): row = row[1:]
    if row.endswith("|"): row = row[:-1]
    out, cur, code = [], "", False
    for ch in row:
        if ch == "`": code = not code
        if ch == "|" and not code: out.append(cur); cur = ""
        else: cur += ch
    out.append(cur)
    return [c.strip() for c in out]

def convert(text, shift=0):
    lines = text.split("\n")
    out, i, para = [], 0, []
    def flush():
        if para: out.append("<p>" + inline(" ".join(para)) + "</p>"); para.clear()
    while i < len(lines):
        ln = lines[i]
        if ln.strip().startswith("```"):
            flush(); j = i + 1; buf = []
            while j < len(lines) and not lines[j].strip().startswith("```"): buf.append(lines[j]); j += 1
            out.append('<pre class="code">' + html.escape("\n".join(buf)) + "</pre>"); i = j + 1; continue
        m = re.match(r"^(#{1,6})\s+(.*)", ln)
        if m:
            flush(); lvl = min(6, len(m.group(1)) + shift)
            out.append(f"<h{lvl}>" + inline(m.group(2)) + f"</h{lvl}>"); i += 1; continue
        if ln.strip().startswith("|") and i + 1 < len(lines) and re.match(r"^\s*\|?\s*:?-{2,}", lines[i + 1]):
            flush(); head = cells(ln); i += 2; rows = []
            while i < len(lines) and lines[i].strip().startswith("|"): rows.append(cells(lines[i])); i += 1
            t = '<div class="tw"><table><thead><tr>' + "".join("<th>" + inline(c) + "</th>" for c in head) + "</tr></thead><tbody>"
            t += "".join("<tr>" + "".join("<td>" + inline(c) + "</td>" for c in r) + "</tr>" for r in rows)
            out.append(t + "</tbody></table></div>"); continue
        if re.match(r"^\s*([-*]|\d+\.)\s+", ln):
            flush(); items = []
            while i < len(lines) and (re.match(r"^\s*([-*]|\d+\.)\s+", lines[i]) or (lines[i].startswith("  ") and lines[i].strip() and items)):
                l2 = lines[i]; mm = re.match(r"^(\s*)([-*]|\d+\.)\s+(.*)", l2)
                if mm: items.append([len(mm.group(1)), mm.group(2)[0].isdigit(), mm.group(3)])
                else: items[-1][2] += " " + l2.strip()
                i += 1
            html_l, stack = [], []
            for ind, num, txt in items:
                lvl = 0 if ind < 2 else 1
                while len(stack) > lvl + 1: html_l.append("</li></" + stack.pop() + ">")
                if len(stack) < lvl + 1:
                    tag = "ol" if num else "ul"; stack.append(tag); html_l.append(f"<{tag}><li>" + inline(txt))
                else: html_l.append("</li><li>" + inline(txt))
            while stack: html_l.append("</li></" + stack.pop() + ">")
            out.append("".join(html_l)); continue
        if ln.startswith(">"):
            flush(); buf = []
            while i < len(lines) and lines[i].startswith(">"): buf.append(lines[i][1:].strip()); i += 1
            out.append("<blockquote>" + inline(" ".join(buf)) + "</blockquote>"); continue
        if not ln.strip(): flush(); i += 1; continue
        para.append(ln.strip()); i += 1
    flush()
    return "\n".join(out)

if __name__ == "__main__":
    import sys
    print(convert(open(sys.argv[1]).read()))
