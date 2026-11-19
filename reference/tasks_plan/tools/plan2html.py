# Builds page/index.html: page/head.html (hand-written hero, videos, stills) + PLAN.md's numbered sections converted to HTML,
# with the section links (<!--TOC-->) made from PLAN.md's ## headings. From reference/inventory_v3/tools/plan2html.py.
#   python3 tools/plan2html.py        (run from the plan folder)
import re, html

src = open('PLAN.md').read()
m = re.search(r'\n## Your new frame', src)                  # 11-18: the round-3 section (above §1) goes on the page too
start = m.start() if m else src.index('\n## 1.')
body = src[start:]

def inline(s):
    s = html.escape(s, quote=False)
    s = re.sub(r'`([^`]+)`', r'<code>\1</code>', s)
    s = re.sub(r'\*\*([^*]+)\*\*', r'<strong>\1</strong>', s)
    s = re.sub(r'~~([^~]+)~~', r'<s>\1</s>', s)                      # 11-18: struck items (moot motions)
    s = s.replace('★', '<span class="star">★</span>')
    s = s.replace('✅', '<span class="pill ok">✅</span>').replace('🆕', '<span class="pill new">🆕</span>').replace('🔧', '<span class="pill sys">🔧</span>')
    return s

out, i, lines = [], 0, body.split('\n')
TOC = []
sec_open = False
def close_sec():
    global sec_open
    if sec_open: out.append('</section>'); sec_open = False
while i < len(lines):
    ln = lines[i]
    if ln.strip() == '---': i += 1; continue                          # a PLAN.md rule line is not page text
    if ln.startswith('## '):
        close_sec(); title = ln[3:].strip(); sid = re.sub(r'[^a-z0-9]+', '-', title.lower()).strip('-')[:40].strip('-')
        TOC.append((sid, re.sub(r'^\d+[a-z]?\.\s*', '', title).split(' (')[0].split(':')[0]))
        out.append(f'<section id="{sid}">\n  <h2>{inline(title)}</h2>'); sec_open = True; i += 1; continue
    if ln.startswith('### '):
        out.append(f'  <h3>{inline(ln[4:].strip())}</h3>'); i += 1; continue
    if ln.startswith('```'):
        j = i + 1; code = []
        while j < len(lines) and not lines[j].startswith('```'): code.append(lines[j]); j += 1
        out.append('  <div class="code"><pre><code>' + html.escape('\n'.join(code)) + '</code></pre></div>'); i = j + 1; continue
    if ln.startswith('|'):
        rows = []
        while i < len(lines) and lines[i].startswith('|'): rows.append(lines[i]); i += 1
        cells = [[c.strip() for c in r.strip().strip('|').split('|')] for r in rows]
        head, data = cells[0], [r for r in cells[2:]]
        t = ['  <div class="tbl"><table><thead><tr>' + ''.join(f'<th>{inline(h)}</th>' for h in head) + '</tr></thead><tbody>']
        for r in data:
            grp = ' class="grp"' if r and r[0].startswith('**') else ''
            tds = []
            for k, c in enumerate(r):
                cls = ''
                if k == 0 and re.match(r'^\*?\*?[MDEI]\d+', c): cls = ' class="id"'
                if 'TweenInfo' in head[-1] and k == len(r) - 1: cls = ' class="tw"'
                if head[k:k+1] and '★' in head[k] and k > 0: cls = ' class="rec"'
                tds.append(f'<td{cls}>{inline(c)}</td>')
            t.append(f'<tr{grp}>' + ''.join(tds) + '</tr>')
        t.append('</tbody></table></div>'); out.append('\n'.join(t)); continue
    if re.match(r'^\s*[-*] ', ln) or re.match(r'^\d+\. ', ln):
        ordered = bool(re.match(r'^\d+\. ', ln)); items = []
        while i < len(lines) and (re.match(r'^\s*[-*] ', lines[i]) or re.match(r'^\s*\d+\. ', lines[i]) or (lines[i].startswith('  ') and lines[i].strip())):
            l = lines[i]
            m = re.match(r'^(\s*)([-*]|\d+\.) ', l)
            if m:   # an item; nested items (indented) keep their depth as a class
                items.append([len(m.group(1)) // 2, re.sub(r'^\s*([-*]|\d+\.) ', '', l)])
            else: items[-1][1] += ' ' + l.strip()   # a wrapped line belongs to the item above
            i += 1
        tag = 'ol class="steps"' if ordered else 'ul'
        # nest deeper items inside the item above them (so an <ol>'s numbers count only its own steps)
        html_parts, depth = [f'<{tag}>'], 0
        for k, (d, x) in enumerate(items):
            d = min(d, depth + 1) if k else 0
            while depth < d: html_parts[-1] = html_parts[-1][:-5] if html_parts[-1].endswith('</li>') else html_parts[-1]; html_parts.append('<ul>'); depth += 1
            while depth > d: html_parts.append('</ul></li>'); depth -= 1
            html_parts.append(f'<li>{inline(x)}</li>')
        while depth > 0: html_parts.append('</ul></li>'); depth -= 1
        html_parts.append(f'</{tag.split()[0]}>')
        out.append('  ' + ''.join(html_parts)); continue
    if ln.strip():
        para = [ln]; i += 1
        while i < len(lines) and lines[i].strip() and not re.match(r'^(#|\||```|\s*[-*] |\d+\. )', lines[i]): para.append(lines[i]); i += 1
        out.append('  <p>' + inline(' '.join(p.strip() for p in para)) + '</p>'); continue
    i += 1
close_sec()
head = open('page/head.html').read()
toc = ''.join(f'<a href="#{sid}">{label}</a>' for sid, label in TOC)
page = head.replace('<!--PLAN-->', '\n'.join(out)).replace('<!--TOC-->', toc)
open('page/index.html', 'w').write(page)
print('page/index.html', len(page), 'bytes')
