"""Inline the preview's art (assets/*.webp) as data URIs and make the file pure ASCII (like reference/ui_motion/preview/build.py)."""
import base64, os, re
here = os.path.dirname(os.path.abspath(__file__))
tpl = open(os.path.join(here, 'template.html'), encoding='utf-8').read()

def ascii_js(m):
    body = ''.join(c if ord(c) < 128 else '\\u%04x' % ord(c) for c in m.group(1))
    return '<script>' + body + '</script>'
tpl = re.sub(r'<script>(.*?)</script>', ascii_js, tpl, flags=re.S)
tpl = re.sub(r'<style>(.*?)</style>', lambda m: '<style>' + ''.join(c if ord(c) < 128 else '\\%x ' % ord(c) for c in m.group(1)) + '</style>', tpl, flags=re.S)
tpl = ''.join(c if ord(c) < 128 else '&#x%x;' % ord(c) for c in tpl)

props = []
for name, var in (('bg_third', '--bg-third'), ('bg_first', '--bg-first'), ('splash', '--splash')):
    data = base64.b64encode(open(os.path.join(here, 'assets', name + '.webp'), 'rb').read()).decode()
    props.append('%s:url("data:image/webp;base64,%s")' % (var, data))
assert '/*ASSETS*/' in tpl
out = tpl.replace('/*ASSETS*/', '.assets{' + ';'.join(props) + '}')
assert all(ord(c) < 128 for c in out)
open(os.path.join(here, 'index.html'), 'w', encoding='ascii').write(out)
print('index.html', len(out) // 1024, 'KB')
