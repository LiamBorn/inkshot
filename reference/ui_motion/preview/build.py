"""Inline the preview's art (assets/*.webp) as data URIs and make the file pure ASCII."""
import base64, os, re
here = os.path.dirname(os.path.abspath(__file__))
tpl = open(os.path.join(here, 'template.html'), encoding='utf-8').read()

def ascii_js(m):
    body = ''.join(c if ord(c) < 128 else '\\u%04x' % ord(c) for c in m.group(1))
    return '<script>' + body + '</script>'
tpl = re.sub(r'<script>(.*?)</script>', ascii_js, tpl, flags=re.S)
tpl = re.sub(r'<style>(.*?)</style>', lambda m: '<style>' + ''.join(c if ord(c) < 128 else '\\%x ' % ord(c) for c in m.group(1)) + '</style>', tpl, flags=re.S)
tpl = ''.join(c if ord(c) < 128 else '&#x%x;' % ord(c) for c in tpl)

rules = []
for name in sorted(os.listdir(os.path.join(here, 'assets'))):
    if name.endswith('.webp'):
        data = base64.b64encode(open(os.path.join(here, 'assets', name), 'rb').read()).decode()
        rules.append('.a-%s{--m:url("data:image/webp;base64,%s")}' % (name[:-5], data))
assert '/*ASSETS*/' in tpl
out = tpl.replace('/*ASSETS*/', '\n'.join(rules))
assert all(ord(c) < 128 for c in out)
open(os.path.join(here, 'index.html'), 'w', encoding='ascii').write(out)
print('index.html', len(out) // 1024, 'KB,', len(rules), 'images')
