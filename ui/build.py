#!/usr/bin/env python3
"""Racing UI (tropical cartoon): style kit + driver HUD, generated from shared components.

Run from this folder:
    py -3 build.py
    py -3 -m http.server 8870 --bind 127.0.0.1     # then open http://127.0.0.1:8870/

Pages (1920x1080 stage, absolute px; ?raw = 1:1 for export, ?check = report overflow):
    style.html   the developer's reference next to the tokens it produced (show with the first screen)
    hud.html     driver HUD: position/lap (TL), lap progress (TC), integrity (TR), speed+boost (BL),
                 item socket (BR), warning banner (hidden)                                  -> exported

Export markers read by scripts/dump.js: grp(name, html, anchor) = a top-level frame anchored to a
screen edge; sub(name, html, btn) = invisible named frame / button; name=... = data-n; hid=True =
exported but Visible=false. Never put a double quote inside an inline style="...".
"""
import html
import os

HERE = os.path.dirname(os.path.abspath(__file__))
STYLE = os.environ.get('UI_STYLE', 'stud')
FONTS = ("<link rel='preconnect' href='https://fonts.googleapis.com'>"
         "<link href='https://fonts.googleapis.com/css2?family=Fredoka:wght@500;600;700"
         "&family=Nunito:wght@700;800&display=block' rel='stylesheet'>")


# ---------------------------------------------------------------- components
def dn(name):
    return f" data-n='{name}'" if name else ''


def T(text, size, cls='', fill='', style='', name=None, tag='span'):
    """Outlined live text. cls: xs/s/(default)/l/xl; fill: f-green etc."""
    t = html.escape(str(text), quote=True)
    return f"<{tag} class='ot {cls} {fill}' data-t='{t}'{dn(name)} style='font-size:{size}px;{style}'>{t}</{tag}>"


def I(icon, x, y, w, h=None, name=None, extra='', cls='ic'):
    h = h or w
    return f"<img class='{cls}' src='icons/{icon}.png'{dn(name)} style='left:{x}px;top:{y}px;width:{w}px;height:{h}px;{extra}'>"


def icn(icon, w, name=None, extra=''):
    return f"<img class='icn' src='icons/{icon}.png'{dn(name)} style='width:{w}px;height:{w}px;{extra}'>"


def grp(name, inner, anchor='C'):
    """Export group: full-stage wrapper naming a top-level frame and the screen edge it sticks to."""
    return f"<div class='abs fill grp' data-g='{name}' data-a='{anchor}' style='pointer-events:none'>{inner}</div>"


def sub(name, inner, btn=False, opens=None, hid=False):
    extra = (' data-btn=1' if btn else '') + (f" data-opens='{opens}'" if opens else '')
    return f"<div class='abs fill sub{' hid' if hid else ''}' data-n='{name}'{extra} style='pointer-events:none'>{inner}</div>"


def box(x, y, w, h, inner='', cls='', style='', name=None, hid=False):
    return f"<div class='abs {cls}{' hid' if hid else ''}'{dn(name)} style='left:{x}px;top:{y}px;width:{w}px;height:{h}px;{style}'>{inner}</div>"


def flex(inner, style=''):
    return f"<div class='abs fill' style='display:flex;align-items:center;justify-content:center;{style}'>{inner}</div>"


def plate(x, y, w, h, color, label='', cls='', name=None, opens=None, style='', lbl_style='', hid=False):
    extra = dn(name) + (f" data-opens='{opens}'" if opens else '')
    return (f"<div class='plate c-{color} {cls}{' hid' if hid else ''}'{extra} style='left:{x}px;top:{y}px;width:{w}px;height:{h}px;{style}'>"
            f"<div class='lbl' style='{lbl_style}'>{label}</div></div>")


def badge(x, y, text, name=None, hid=False):
    return f"<div class='badge{' hid' if hid else ''}'{dn(name)} style='left:{x}px;top:{y}px'>{T(text, 26, 'xs', name='BadgeText')}</div>"


def bar(x, y, w, h, frac, grad='g-green', name='Bar'):
    """Bar frame + fill child F (runtime: UIKit.bar(bar, frac))."""
    return (f"<div class='bar' data-n='{name}' style='left:{x}px;top:{y}px;width:{w}px;height:{h}px'>"
            f"<i class='{grad}' data-n='F' style='width:{frac * 100:.1f}%'></i></div>")


def dim(a=.45):
    return grp('Dim', "<div class='abs fill' style='background:rgba(43,20,8,%s)'></div>" % a, 'FILL')


def world():
    """Stand-in sunny coast road. Swap for a real Studio capture (<img class='world' src='bg.png'>)."""
    return "<div class='world'></div>"


# ---------------------------------------------------------------- driver HUD
def speed_cluster():
    x, y = 48, 790
    inner = plate(x, y, 440, 242, 'cream', '', 'card', name='SpeedCard')
    inner += box(x + 24, y + 10, 300, 148, T('184', 124, 'xl', name='SpeedValue'), style='display:flex;align-items:center')
    inner += box(x + 28, y + 150, 200, 36, T('KM/H', 24, 'xs', 'f-cream', name='SpeedUnit'), style='display:flex;align-items:center')
    inner += I('boost', x + 298, y + 14, 30, name='BoostIcon')
    inner += box(x + 334, y + 22, 100, 30, T('BOOST', 20, 'xs', 'f-cream', name='BoostLabel'), style='display:flex;align-items:flex-end')
    inner += bar(x + 300, y + 62, 116, 28, 1.0, 'g-violet', 'BoostBar')
    inner += box(x + 300, y + 104, 120, 40, T('READY', 18, 'xs', 'f-cream', name='BoostState'), style='display:flex;align-items:flex-start')
    return grp('SpeedCluster', inner, 'BL')


def position_stack():
    x, y = 48, 40
    inner = plate(x, y, 220, 56, 'blue', T('DRIVER', 26, 'xs'), 'xsm', name='RoleChip')
    pos = ("<div style='display:flex;flex-direction:column;align-items:center;line-height:1'>"
           + T('P2', 84, 'l', name='PositionValue')
           + T('OF 4 CARS', 18, 'xs', 'f-cream', name='PositionOf')
           + "</div>")
    inner += plate(x, y + 68, 220, 150, 'cream', pos, 'card', name='PositionCard')
    inner += plate(x, y + 238, 220, 84, 'cream', T('LAP 1/3', 30, 's', name='LapText'), 'card', name='LapCard')
    inner += box(x, y + 338, 220, 36, T('00:42.18', 22, 'xs', 'f-cream', name='RaceTime'),
                 style='display:flex;align-items:center;justify-content:center')
    return grp('PositionStack', inner, 'TL')


def lap_progress():
    x, y = 700, 36
    inner = plate(x, y, 520, 96, 'cream', '', 'card', name='ProgressCard')
    inner += box(x + 24, y + 14, 472, 30, T('LAP PROGRESS', 20, 'xs', 'f-cream', name='ProgressLabel'),
                 style='display:flex;align-items:center')
    inner += bar(x + 24, y + 52, 472, 20, 0.33, 'g-lagoon', 'LapBar')
    return grp('LapProgress', inner, 'T')


def integrity():
    x, y = 1552, 36
    inner = plate(x, y, 320, 120, 'cream', '', 'card', name='IntegrityCard')
    inner += I('shield', x + 22, y + 34, 48, name='IntegrityIcon')
    inner += box(x + 82, y + 20, 216, 30, T('INTEGRITY 92%', 22, 'xs', 'f-cream', name='IntegrityText'),
                 style='display:flex;align-items:center')
    inner += bar(x + 82, y + 62, 216, 20, 0.92, 'g-palm', 'IntegrityBar')
    return grp('Integrity', inner, 'TR')


def item_socket():
    x, y = 1652, 900
    # empty state (visible) and filled state (exported hidden; runtime swaps them)
    inner = box(x, y, 220, 132, '', '', 'border:5px solid rgba(59,29,10,.45);border-radius:26px;background:rgba(255,245,224,.55)', name='ItemSocketFrame')
    inner += box(x + 78, y + 20, 64, 64, icn('item', 64, extra='opacity:.45'), name='ItemIcon')
    inner += box(x, y + 88, 220, 34, T('NO ITEM', 20, 'xs', 'f-cream', name='ItemText'),
                 style='display:flex;align-items:center;justify-content:center')
    filled = box(x, y, 220, 132, '', '',
                 'border:5px solid #3b1d0a;border-radius:26px;background:rgba(255,245,225,.95)')
    filled += I('missile', x + 82, y + 14, 56, name='ItemIconFilled')
    filled += box(x, y + 84, 220, 34, T('HOMING MISSILE', 18, 'xs', 'f-cream', name='ItemNameFilled'),
                  style='display:flex;align-items:center;justify-content:center')
    inner += sub('ItemFilled', filled, hid=True)   # one hidden group: runtime toggles ItemFilled
    return grp('ItemSocket', inner, 'BR')


def warning_banner():
    x, y = 660, 240
    inner = plate(x, y, 600, 92, 'red', T('WRONG WAY', 48, 'l'), '', name='WarningBanner', hid=True)
    return grp('Warning', inner, 'T')


def s_hud():
    return (world() + speed_cluster() + position_stack() + lap_progress() + integrity()
            + item_socket() + warning_banner())


# ---------------------------------------------------------------- style sheet
def s_style():
    out = "<div class='abs fill' style='background:#2b1a10'></div>"
    out += "<div class='cap' style='left:40px;top:22px'>1. Your reference (Tropic Rush menu)</div>"
    ref = 'ref.webp' if os.path.exists(os.path.join(HERE, 'ref.webp')) else 'ref.png'
    out += (f"<img class='abs' src='{ref}' style='left:40px;top:70px;width:840px;height:520px;object-fit:contain;"
            "background:#000;border-radius:14px'>")
    out += "<div class='cap' style='left:40px;top:610px'>2. Tokens read from it (style.css)</div>"
    for i, c in enumerate(['cream', 'yellow', 'green', 'blue', 'red', 'orange', 'wood', 'purple']):
        out += plate(40 + (i % 4) * 210, 660 + (i // 4) * 118, 194, 96, c, T(c.upper(), 24, 'xs'), 'sm')
    out += "<div class='cap' style='left:40px;top:920px'>3. Plates in every state: normal / hover / pressed / locked</div>"
    for j, st in enumerate(['', 'st-hover', 'st-press', 'off']):
        out += plate(42 + j * 208, 966, 190, 82, 'green', T('PLAY', 36, 's'), 'sm ' + st)

    out += "<div class='cap' style='left:920px;top:22px'>4. Type and numerals (Fredoka / Nunito)</div>"
    out += box(920, 66, 940, 90, T('TROPIC RUSH', 64, 'xl', 'f-gold'))
    out += box(920, 160, 340, 110, T('184', 96, 'l'))
    out += box(1200, 200, 120, 50, T('KM/H', 24, 'xs', 'f-cream'))
    out += box(920, 278, 500, 60, T('LAP 1/3', 36, 's'))
    out += box(1400, 278, 460, 60, T('+12', 36, 's', 'f-yellow'))

    out += "<div class='cap' style='left:920px;top:360px'>5. Bars and the parchment card</div>"
    out += box(920, 404, 940, 250, '', '', 'background:rgba(255,245,224,.06);border-radius:24px')
    out += bar(950, 440, 420, 26, 0.62, 'g-lagoon', 'BarL')
    out += bar(950, 490, 420, 26, 0.86, 'g-palm', 'BarP')
    out += bar(950, 540, 420, 26, 0.28, 'g-mango', 'BarM')
    out += plate(1420, 430, 400, 150, 'cream', '', 'card')
    out += box(1420, 596, 400, 36, T('card + brown lip', 20, 'xs', 'f-cream'),
               style='display:flex;align-items:center;justify-content:center')

    out += "<div class='cap' style='left:920px;top:680px'>6. Icon pack (no_outline), one family</div>"
    for i, ic in enumerate(['play', 'settings', 'trophy', 'warning', 'coin', 'aim', 'boost', 'check']):
        out += I(ic, 930 + i * 116, 726, 72)
    out += box(920, 850, 940, 120, '', '', 'border:4px dashed rgba(255,231,188,.35);border-radius:20px')
    out += box(950, 878, 880, 30, T('The HUD over the world: hud.html', 22, 'xs', 'f-cream'))
    out += box(950, 918, 880, 30, T('no glow, no glass, no scanlines: outline + lip + gloss', 22, 'xs', 'f-cream'))
    return out


# ---------------------------------------------------------------- page shell
JS = """
<script>
const q = new URLSearchParams(location.search);
if(q.get('style')) document.getElementById('preset').href='styles/'+q.get('style')+'.css';
function fit(){ const w=document.getElementById('wrap');
  if(q.has('raw')){ w.style.transform='none'; return; }
  const H=document.getElementById('stage').offsetHeight;
  const s=Math.min(innerWidth/1920, innerHeight/H); w.style.transform='scale('+s+')';
  w.style.left=((innerWidth-1920*s)/2)+'px'; w.style.top=((innerHeight-H*s)/2)+'px'; }
addEventListener('resize', fit); fit();
function autofit(){
  document.querySelectorAll('.ot').forEach(e=>{
    const c=e.closest('.plate,.tile,.inset,.panel,.glass'); if(!c) return;
    const cs=getComputedStyle(e.parentElement);
    const cr=c.getBoundingClientRect(), er=e.getBoundingClientRect(), k=cr.width/c.offsetWidth||1, pad=(c.classList.contains('plate')?14:8)*k;
    let avail, origin='left';
    if(cs.textAlign==='center'||cs.justifyContent==='center'){ avail=Math.min(e.parentElement.getBoundingClientRect().width, cr.width)-2*pad; origin='center'; }
    else if(cs.textAlign==='right'||cs.justifyContent==='flex-end'){ avail=er.right-cr.left-pad; origin='right'; }
    else { avail=cr.right-pad-er.left; }
    if(er.width<=avail) return;
    let sc=avail/er.width;
    if(sc<.8){ const fs=parseFloat(getComputedStyle(e).fontSize); e.style.fontSize=(fs*sc/.8)+'px'; sc=.8; }
    e.style.transform='scaleX('+sc.toFixed(3)+')'; e.style.transformOrigin=origin+' center';
  });
}
document.fonts.ready.then(autofit);
window.checkOverflow = function(){
  const bad=[]; const st=document.getElementById('stage').getBoundingClientRect();
  document.querySelectorAll('.ot').forEach(e=>{
    const r=e.getBoundingClientRect(); const c=e.closest('.plate,.tile,.inset,.panel,.glass');
    const k=(r.width/e.offsetWidth)||1;
    if(c){ const b=c.getBoundingClientRect();
      if(r.left<b.left-3*k||r.right>b.right+3*k||r.top<b.top-12*k||r.bottom>b.bottom+12*k){bad.push(e.dataset.t); e.classList.add('overflowing');} }
    if(r.right>st.right+1||r.left<st.left-1||r.bottom>st.bottom+1){ bad.push('STAGE:'+e.dataset.t); e.classList.add('overflowing'); }
  });
  const broken=[...document.images].filter(i=>i.complete && !i.naturalWidth).map(i=>i.getAttribute('src'));
  return {overflow:bad, broken};
};
if(q.has('check')) document.fonts.ready.then(()=>setTimeout(()=>console.log(JSON.stringify(checkOverflow())), 300));
</script>"""


def page(title, body, h=1080):
    return (f"<!doctype html><html><head><meta charset='utf-8'><title>{title}</title>"
            f"<meta name='viewport' content='width=device-width,initial-scale=1'>{FONTS}"
            f"<link rel='stylesheet' href='kit.css'><link id='preset' rel='stylesheet' href='styles/{STYLE}.css'>"
            + ("<link rel='stylesheet' href='style.css'>" if os.path.exists(os.path.join(HERE, 'style.css')) else '')
            + "</head><body>"
            f"<div id='wrap'><div id='stage' style='height:{h}px'>{body}</div></div>{JS}</body></html>")


SCREENS = [
    ('style.html', 'Style: reference -> tokens', 'The reference, the tokens read from it, and the kit', s_style, 1080),
    ('hud.html', 'Driver HUD', 'Position, lap, integrity, speed/boost, item socket', s_hud, 1080),
]


def index():
    cards = ''
    for fname, title, desc, _, h in SCREENS:
        cards += (f"<a class='card' href='{fname}'><div class='frame' style='aspect-ratio:1920/{h}'>"
                  f"<iframe src='{fname}?raw' loading='lazy' tabindex='-1' scrolling='no' style='height:{h}px'></iframe></div>"
                  f"<h3>{title}</h3><p>{desc}</p></a>")
    return f"""<!doctype html><html><head><meta charset='utf-8'><title>Racing UI</title>
<meta name='viewport' content='width=device-width,initial-scale=1'>{FONTS}
<style>
:root{{--bg:#241408;--card:#34200f;--ink:#ffe9c4;--mute:#c9a97f;--line:#4a2d16}}
body{{margin:0;background:var(--bg);color:var(--ink);font-family:'Nunito',sans-serif}}
header{{padding:24px 16px 8px}} h1{{margin:0;font-weight:800;font-size:30px}} header p{{color:var(--mute);margin:6px 0 0;font-weight:700}}
.grid{{display:grid;grid-template-columns:repeat(auto-fill,minmax(300px,1fr));gap:16px;padding:16px}}
.card{{display:block;background:var(--card);border:1px solid var(--line);border-radius:14px;overflow:hidden;color:inherit;text-decoration:none}}
.frame{{position:relative;width:100%;overflow:hidden;background:#000}}
.frame iframe{{position:absolute;left:0;top:0;width:1920px;border:0;transform-origin:0 0;pointer-events:none}}
h3{{margin:12px 14px 2px;font-size:18px}} .card p{{margin:0 14px 14px;color:var(--mute);font-size:13px;font-weight:700}}
</style></head><body><header><h1>Racing UI — tropical cartoon</h1>
<p>{len(SCREENS)} pages at 1920 wide. Click one to open it full size.</p></header>
<div class='grid'>{cards}</div>
<script>function sz(){{document.querySelectorAll('.frame').forEach(f=>{{f.firstChild.style.transform='scale('+(f.clientWidth/1920)+')'}})}}addEventListener('resize',sz);sz();</script>
</body></html>"""


if __name__ == '__main__':
    for fname, title, desc, fn, h in SCREENS:
        with open(os.path.join(HERE, fname), 'w') as f:
            f.write(page(title, fn(), h))
    with open(os.path.join(HERE, 'index.html'), 'w') as f:
        f.write(index())
    print('wrote', len(SCREENS), 'pages + index.html')
