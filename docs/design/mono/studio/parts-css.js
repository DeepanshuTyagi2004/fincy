// The four looks of every component. Kept as text in a script, not in kit.css, because a page opened from disk
// may not read its own stylesheets, and mixing looks (mix.js) needs to read these rules.
const PART_CSS = String.raw`
/* nav */
[data-c-nav='1'] .nav { padding: 14px 20px 18px; background: linear-gradient(transparent, var(--page) 16px); }
[data-c-nav='1'] .nav button { margin-right: 20px; }
[data-c-nav='1'] .nav button:not(.plus) svg { display: none; }
[data-c-nav='1'] .nav .plus { margin: 0 0 0 auto; }
[data-c-nav='1'] .nav [aria-current]::after { content: ''; position: absolute; left: 0; right: 0; bottom: 8px; height: 1.5px; background: currentColor; }
[data-c-nav='2'] .nav { inset: auto 20px 24px; padding: 6px; border-radius: 34px; background: var(--ask); color: var(--ask-ink); justify-content: space-between; }
[data-c-nav='2'] .nav button { min-width: 52px; height: 52px; border-radius: 26px; color: var(--ask-soft); gap: 8px; }
[data-c-nav='2'] .nav button span { display: none; }
[data-c-nav='2'] .nav [aria-current] { background: var(--page); color: var(--ink); padding: 0 18px 0 14px; }
[data-c-nav='2'] .nav [aria-current] span { display: block; }
[data-c-nav='2'] .nav .plus { background: none; border: 1.5px solid var(--ask-soft); color: var(--ask-ink); }
[data-c-nav='3'] .nav { padding: 8px 10px 22px; background: var(--page); border-top: 1px solid var(--line); }
[data-c-nav='3'] .nav button { flex: 1; flex-direction: column; gap: 3px; font-size: 12px; height: 52px; }
[data-c-nav='3'] .nav .plus { order: 0; flex: none; margin: 0 8px; border-radius: 16px; width: 56px; }
[data-c-nav='3'] .nav button:nth-child(-n+2) { order: -1; }
[data-c-nav='3'] .nav [aria-current] svg { stroke-width: 2.1; }
[data-c-nav='4'] .nav { padding: 0 20px 24px; gap: 10px; pointer-events: none; background: linear-gradient(transparent, var(--page) 60%); }
[data-c-nav='4'] .nav > * { pointer-events: auto; }
[data-c-nav='4'] .nav button:not(.plus) { flex: 1; height: 56px; margin: 0 -5px; background: var(--press); }
[data-c-nav='4'] .nav button:not(.plus) span { display: none; }
[data-c-nav='4'] .nav button:first-child { border-radius: 28px 0 0 28px; margin-left: 0; }
[data-c-nav='4'] .nav button:nth-child(4) { border-radius: 0 28px 28px 0; margin-right: 0; }
[data-c-nav='4'] .nav [aria-current]::after { content: ''; position: absolute; bottom: 9px; width: 16px; height: 2px; background: currentColor; }
[data-c-nav='4'] .nav .plus { width: 56px; height: 56px; }
[data-c-nav='2'] .screen.tabbed { mask-image: linear-gradient(#000 calc(100% - 112px), transparent calc(100% - 44px)); }
/* button */
[data-c-button='2'] .btn { border-radius: 12px; border-color: transparent; background: var(--press); }
[data-c-button='2'] .btn.full { background: var(--ink); }
[data-c-button='2'] .btn.text { background: none; }
[data-c-button='2'] :is(.card.ink, .ask) .btn:not(.text) { background: color-mix(in srgb, var(--ask-ink) 12%, var(--ask)); }
[data-c-button='2'] :is(.card.ink, .ask) .btn.full { background: var(--ask-ink); }
[data-c-button='3'] .btn { border-radius: 0; letter-spacing: -.01em; }
[data-c-button='3'] .btn.w { justify-content: space-between; }
[data-c-button='3'] .btn.w::after { content: '→'; font-size: 18px; font-weight: 400; }
[data-c-button='3'] .btn.text { border: 0; border-bottom: 1px solid; min-height: 40px; padding: 0; }
[data-c-button='4'] .btn:not(.text) { border-radius: 10px; border: 1.5px solid var(--ink); box-shadow: 0 4px 0 var(--ink); background: var(--page); margin-bottom: 4px; }
[data-c-button='4'] .btn.full:not(.text) { background: var(--ink); box-shadow: 0 4px 0 var(--faint); }
[data-c-button='4'] .btn:active { transform: translateY(4px); box-shadow: none !important; }
[data-c-button='4'] :is(.card.ink, .ask) .btn:not(.text) { background: var(--ask); border-color: var(--ask-ink); box-shadow: 0 4px 0 var(--ask-ink); }
[data-c-button='4'] :is(.card.ink, .ask) .btn.full { background: var(--ask-ink); box-shadow: 0 4px 0 var(--ask-line); }
/* iconbtn */
[data-c-iconbtn='2'] .ib { width: 44px; height: 44px; border: 1px solid var(--faint); }
[data-c-iconbtn='3'] .ib { width: 44px; height: 44px; background: var(--press); }
[data-c-iconbtn='4'] .ib { width: 44px; height: 44px; border-radius: 10px; border: 1px solid var(--faint); }
/* toggle */
[data-c-toggle='2'] .tg { border-radius: 0; background: none; border: 1.5px solid var(--ink); }
[data-c-toggle='2'] .tg i { border-radius: 0; background: var(--faint); top: 3.5px; left: 3.5px; width: 22px; height: 22px; }
[data-c-toggle='2'] .tg[aria-checked=true] i { background: var(--ink); }
[data-c-toggle='3'] .tg { width: auto; background: none; font-size: 15px; font-weight: 500; }
[data-c-toggle='3'] .tg i { display: none; }
[data-c-toggle='3'] .tg b { display: inline; color: var(--soft); font-weight: 400; }
[data-c-toggle='3'] .tg b:first-of-type { margin-right: 12px; }
[data-c-toggle='3'] .tg[aria-checked=true] b:last-of-type, [data-c-toggle='3'] .tg[aria-checked=false] b:first-of-type { color: var(--ink); font-weight: 500; border-bottom: 1.5px solid; padding-bottom: 3px; }
[data-c-toggle='4'] .tg { background: linear-gradient(var(--faint), var(--faint)) center/100% 2px no-repeat; }
[data-c-toggle='4'] .tg i { background: var(--page); border: 2px solid var(--soft); }
[data-c-toggle='4'] .tg[aria-checked=true] { background-image: linear-gradient(var(--ink), var(--ink)); }
[data-c-toggle='4'] .tg[aria-checked=true] i { background: var(--ink); border-color: var(--ink); }
/* segment */
[data-c-segment='1'] .seg { padding: 3px; border-radius: var(--r-ctl); background: var(--press); }
[data-c-segment='1'] .seg button { padding: 0 16px; border-radius: calc(var(--r-ctl) - 3px); }
[data-c-segment='1'] .seg [aria-pressed=true] { background: var(--ink); color: var(--page); }
[data-c-segment='2'] .seg { gap: 20px; border-bottom: 1px solid var(--line); }
[data-c-segment='2'] .seg button { margin-bottom: -1px; border-bottom: 2px solid transparent; }
[data-c-segment='2'] .seg [aria-pressed=true] { border-color: var(--ink); }
[data-c-segment='3'] .seg { border: 1px solid var(--faint); border-radius: 10px; overflow: hidden; }
[data-c-segment='3'] .seg button { padding: 0 14px; }
[data-c-segment='3'] .seg button + button { border-left: 1px solid var(--faint); }
[data-c-segment='3'] .seg [aria-pressed=true] { background: var(--press); }
[data-c-segment='4'] .seg { gap: 8px; }
[data-c-segment='4'] .seg button { padding: 0 14px; border-radius: var(--r-ctl); border: 1px solid transparent; }
[data-c-segment='4'] .seg [aria-pressed=true] { border-color: var(--ink); }
/* tabs */
[data-c-tabs='1'] .tabs { gap: 18px; font-size: 20px; letter-spacing: -.02em; }
[data-c-tabs='2'] .tabs { border-bottom: 1px solid var(--line); }
[data-c-tabs='2'] .tabs button { flex: 1; text-align: center; font-size: 15px; margin-bottom: -1px; border-bottom: 2px solid transparent; }
[data-c-tabs='2'] .tabs [aria-pressed=true] { border-color: var(--ink); }
[data-c-tabs='3'] .tabs { gap: 14px; font-size: 32px; font-weight: 300; letter-spacing: -.05em; line-height: 1; }
[data-c-tabs='3'] .tabs button { color: var(--faint); }
[data-c-tabs='3'] .tabs [aria-pressed=true] { color: var(--ink); font-weight: 300; }
[data-c-tabs='4'] .tabs { background: var(--press); border-radius: var(--r-ctl); padding: 4px; }
[data-c-tabs='4'] .tabs button { flex: 1; text-align: center; font-size: 15px; border-radius: calc(var(--r-ctl) - 4px); min-height: 44px; }
[data-c-tabs='4'] .tabs [aria-pressed=true] { background: var(--page); }
/* chip */
[data-c-chip='2'] .chip { border-color: transparent; background: color-mix(in srgb, var(--dye, var(--ink)) 16%, var(--page)); }
[data-c-chip='2'] .chip[aria-pressed=true] { background: var(--dye, var(--ink)); color: var(--dye-ink, var(--page)); }
[data-c-chip='3'] .chip { border: 0; padding: 0 6px 0 0; }
[data-c-chip='3'] .chip em { display: block; }
[data-c-chip='3'] .chip[aria-pressed=true] { background: none; color: var(--ink); text-decoration: underline; text-decoration-thickness: 2px; text-underline-offset: 6px; }
[data-c-chip='3'] .chips { column-gap: 16px; row-gap: 2px; }
[data-c-chip='4'] .chip { border-radius: 6px; }
[data-c-chip='4'] .chip em { display: block; border-radius: 50%; }
[data-c-chip='2'] :is(.card.ink, .ask) .chip { background: color-mix(in srgb, var(--ask-ink) 12%, var(--ask)); }
/* field */
[data-c-field='1'] .fd { border-bottom: 1.5px solid var(--faint); padding-bottom: 8px; }
[data-c-field='1'] .fd:focus-within { border-color: var(--ink); }
[data-c-field='1'] .fd input { font-size: 22px; letter-spacing: -.02em; height: 36px; }
[data-c-field='2'] .fd { border: 1px solid var(--faint); border-radius: 14px; padding: 9px 16px; }
[data-c-field='2'] .fd:focus-within { border-color: var(--ink); box-shadow: inset 0 0 0 1px var(--ink); }
[data-c-field='2'] .fd input { height: 26px; }
[data-c-field='3'] .fd > span { margin: 0 0 6px 4px; }
[data-c-field='3'] .fd input { height: 52px; padding: 0 16px; border-radius: 16px; background: var(--press); }
[data-c-field='3'] .fd input:focus { box-shadow: inset 0 0 0 1.5px var(--ink); }
[data-c-field='4'] .fd { display: flex; align-items: center; min-height: 58px; border-bottom: 1px solid var(--line); gap: 16px; }
[data-c-field='4'] .fd > span { font-size: 15px; white-space: nowrap; }
[data-c-field='4'] .fd input { text-align: right; font-weight: 500; }
[data-c-field='4'] .fd:focus-within { border-color: var(--ink); }
/* search */
[data-c-search='1'] .find { border-bottom: 1.5px solid var(--ink); }
[data-c-search='1'] .find svg { display: none; }
[data-c-search='1'] .find input { font-size: 20px; letter-spacing: -.02em; }
[data-c-search='2'] .find { background: var(--press); border-radius: var(--r-ctl); padding: 0 16px; }
[data-c-search='3'] .find { border: 1px solid var(--faint); border-radius: 12px; padding: 0 14px; }
[data-c-search='3'] .find:focus-within { border-color: var(--ink); }
[data-c-search='4'] .find input { font-size: 34px; font-weight: 300; letter-spacing: -.05em; height: 60px; }
[data-c-search='4'] .find svg { order: 2; }
/* row */
[data-c-row='2'] .row { border-bottom: 1px solid var(--line); min-height: 72px; }
[data-c-row='3'] .row { background: var(--raised); border-radius: 18px; padding: 0 14px; margin-bottom: 6px; }
[data-c-row='4'] .row { min-height: 52px; }
[data-c-row='4'] .row .mm { display: flex; align-items: baseline; gap: 10px; }
[data-c-row='4'] .row .mm small { flex: 1; }
[data-c-row='4'] .row .mm b { flex: none; max-width: 68%; }
[data-c-row='4'] .row .tile { width: 32px; height: 32px; font-size: 14px; }
[data-c-row='4'] .row .tile svg { width: 18px; height: 18px; }
/* tile */
[data-c-tile='2'] .tile { border-radius: 50%; }
[data-c-tile='3'] .tile img { filter: grayscale(1) contrast(1.1); }
[data-theme=paper][data-c-tile='3'] .tile img { mix-blend-mode: multiply; }
[data-c-tile='4'] .tile:not(.face) { border-radius: 0; background: none; box-shadow: none; border: 1px solid var(--line); }
[data-c-tile='4'] .tile.fit { background: #fff; }
/* section */
[data-c-section='1'] .sec > span { font-size: 20px; letter-spacing: -.02em; }
[data-c-section='2'] .sec { border-top: 1px solid var(--ink); padding-top: 10px; }
[data-c-section='2'] .sec h2, [data-c-section='2'] .sec > span { font-size: 14px; letter-spacing: 0; }
[data-c-section='3'] .sec h2 { font-size: 30px; font-weight: 300; letter-spacing: -.045em; }
[data-c-section='4'] .sec { align-items: center; }
[data-c-section='4'] .sec h2 { font-size: 14px; letter-spacing: 0; background: var(--ink); color: var(--page); padding: 4px 12px; border-radius: 14px; }
[data-c-section='4'] .sec > span { font-size: 14px; }
/* topbar */
[data-c-topbar='1'] .top:not(.rt) { grid-template: 'b . a' 48px 't t t' auto / auto 1fr auto; }
[data-c-topbar='1'] .top:not(.rt) h1 { font-size: 34px; font-weight: 300; letter-spacing: -.05em; padding: 6px 0 12px; }
[data-c-topbar='2'] .top { grid-template-columns: 60px 1fr 60px; }
[data-c-topbar='2'] .top h1 { text-align: center; font-size: 17px; font-weight: 500; letter-spacing: -.015em; }
[data-c-topbar='2'] .top .ac { justify-content: end; }
[data-c-topbar='2'] .top.rt { grid-template-columns: auto 1fr auto; }
[data-c-topbar='2'] .top.rt h1 { text-align: left; font-size: 20px; }
[data-c-topbar='3'] .top { border-bottom: 1px solid var(--line); margin-inline: -20px; padding: 0 20px 4px; }
[data-c-topbar='3'] .top.rt h1 { font-size: 20px; font-weight: 500; letter-spacing: -.02em; }
[data-c-topbar='4'] .top:not(.rt) { grid-template: 't a b' auto / 1fr auto auto; }
[data-c-topbar='4'] .top h1 { font-size: 28px; font-weight: 300; letter-spacing: -.045em; }
[data-c-topbar='4'] .top .bk { margin: 0 -12px 0 0; }
[data-c-topbar='4'] .top:not(.rt) .ac { margin: 0; }
[data-c-topbar='4'] .top .bk .lf { display: none; }
[data-c-topbar='4'] .top .bk .up { display: block; }
/* sheet */
[data-c-sheet='2'] .sheet { inset: auto 10px 10px; border-radius: 34px; max-height: 88%; }
[data-c-sheet='2'] .sheet .inside { padding-bottom: 22px; }
[data-c-sheet='3'] .sheet { background: var(--sheet-page); --page: var(--sheet-page); --ink: var(--sheet-ink); --raised: color-mix(in srgb, var(--ink) 8%, var(--page)); --soft: color-mix(in srgb, var(--ink) 68%, var(--page)); --faint: color-mix(in srgb, var(--ink) 30%, var(--page)); --line: color-mix(in srgb, var(--ink) 15%, var(--page)); --press: color-mix(in srgb, var(--ink) 9%, var(--page)); --ask: var(--ink); --ask-ink: var(--page); --ask-soft: color-mix(in srgb, var(--page) 76%, var(--ink)); --ask-line: color-mix(in srgb, var(--page) 24%, var(--ink)); --danger: var(--sheet-danger); color: var(--ink); }
[data-c-sheet='4'] .sheet { border-radius: 0; background: var(--page); border-top: 1.5px solid var(--ink); }
[data-c-sheet='4'] .grab::before { display: none; }
[data-c-sheet='4'] .sheet > .grab { padding-top: 12px; }
/* check */
[data-c-check='2'] .ck { border-radius: 6px; }
[data-c-check='3'] .ck[aria-checked=true] { background: none; color: var(--ink); box-shadow: inset 0 0 0 5px var(--page), inset 0 0 0 20px var(--ink); }
[data-c-check='3'] .ck svg { display: none; }
[data-c-check='4'] .ck { border-color: transparent; }
[data-c-check='4'] .ck[aria-checked=false] { border-bottom-color: var(--faint); border-radius: 0; }
[data-c-check='4'] .ck[aria-checked=true] { background: none; color: var(--ink); }
[data-c-check='4'] .ck svg { width: 24px; height: 24px; }
/* meter */
[data-c-meter='2'] .mt { height: 14px; border-radius: 7px; }
[data-c-meter='3'] .mt { height: 18px; background: none; border-radius: 0; -webkit-mask: repeating-linear-gradient(90deg, #000 0 2px, transparent 2px 6px); mask: repeating-linear-gradient(90deg, #000 0 2px, transparent 2px 6px); background: var(--faint); }
[data-c-meter='4'] .mt { height: 8px; background: none; border: 1px solid var(--soft); border-radius: 0; }
[data-c-meter='4'] .mt i { inset: 1px auto 1px 1px; }
/* keypad */
[data-c-keypad='2'] .kp { gap: 10px 22px; padding: 0 18px; }
[data-c-keypad='2'] .kp button { width: 66px; height: 66px; margin: auto; border-radius: 50%; border: 1px solid var(--faint); }
[data-c-keypad='3'] .kp { gap: 0; border-top: 1px solid var(--line); margin-inline: -20px; }
[data-c-keypad='3'] .kp button { border-radius: 0; border-bottom: 1px solid var(--line); }
[data-c-keypad='3'] .kp button:not(:nth-child(3n)) { border-right: 1px solid var(--line); }
[data-c-keypad='4'] .kp { gap: 8px; }
[data-c-keypad='4'] .kp button { background: var(--press); font-size: 24px; font-weight: 500; }
/* badge */
[data-c-badge='2'] .bg { min-width: 9px; width: 9px; height: 9px; padding: 0; overflow: hidden; color: transparent; background: var(--hot); }
[data-c-badge='2'] .ib .bg { top: 10px; right: 10px; }
[data-c-badge='3'] .bg { background: var(--page); color: var(--ink); box-shadow: inset 0 0 0 1.5px var(--ink); }
[data-c-badge='4'] .bg { background: none; color: inherit; box-shadow: none; font-weight: 500; }
[data-c-badge='4'] .ib .bg { top: 3px; right: -1px; }
/* steps */
[data-c-steps='1'] .steps i { display: none; }
[data-c-steps='2'] .steps span { display: none; }
[data-c-steps='3'] .steps { gap: 0; }
[data-c-steps='3'] .steps i { height: 6px; }
[data-c-steps='3'] .steps span { margin-left: 12px; }
[data-c-steps='4'] .steps i { display: none; }
[data-c-steps='4'] .steps span { font-size: 44px; font-weight: 300; letter-spacing: -.05em; color: var(--ink); line-height: 1; }
[data-c-steps='4'] .steps span u { text-decoration: none; color: var(--faint); }
/* hint */
[data-c-hint='2'] .hint { background: none; color: var(--soft); padding: 0 0 0 18px; font-weight: 400; }
[data-c-hint='2'] .hint::after { left: 0; bottom: auto; top: 50%; width: 11px; height: 1px; background: var(--soft); transform: none; }
[data-c-hint='3'] .hint { background: var(--page); color: var(--ink); box-shadow: inset 0 0 0 1px var(--ink); }
[data-c-hint='3'] .hint::after { box-shadow: 1px 1px 0 var(--ink); background: var(--page); }
[data-c-hint='4'] .hint { background: var(--hot); color: #160b00; }
[data-c-keypad='5'] .kpw { position: relative; padding-right: 52px; transition: padding .42s cubic-bezier(.3,.9,.25,1); }
[data-c-keypad='5'] .kpw .cal { display: grid; position: absolute; right: 0; bottom: 0; top: 0; width: 48px; background: var(--press); border-radius: 16px; transition: top .42s cubic-bezier(.3,.9,.25,1), width .42s cubic-bezier(.3,.9,.25,1); }
[data-c-keypad='5'] .kpw .ops { display: grid; position: absolute; right: 0; top: 0; width: 48px; height: calc(100% - (100% - 16px) / 5 - 4px); visibility: hidden; transition: width .42s cubic-bezier(.3,.9,.25,1), visibility 0s .3s; }
[data-c-keypad='5'] .kpw .ops button { min-height: 0; background: var(--press); border-radius: 16px; font-size: 26px; font-weight: 300; opacity: 0; transform: translateY(60%) scaleY(1.5); filter: blur(6px); transition: opacity .2s, transform .42s cubic-bezier(.3,.9,.25,1), filter .3s; }
[data-c-keypad='5'] .kpw .ops button:active { background: var(--line); }
[data-c-keypad='5'] .kpw.open { padding-right: 88px; }
[data-c-keypad='5'] .kpw.open .cal { top: calc(100% - (100% - 16px) / 5); width: 84px; }
[data-c-keypad='5'] .kpw.open .ops { width: 84px; visibility: visible; transition: width .42s cubic-bezier(.3,.9,.25,1); }
[data-c-keypad='5'] .kpw.open .ops button { opacity: 1; transform: none; filter: none; transition-delay: calc((3 - var(--i)) * 35ms); }
@media (prefers-reduced-motion: reduce) { [data-c-keypad='5'] .kpw, [data-c-keypad='5'] .kpw * { transition: none !important; } }
[data-c-keypad='5'] .tape { display: block; }
/* bars */
[data-c-bars='1'] .bars i { width: 2px; border-radius: 1px; }
[data-c-bars='1'] .bars [aria-pressed=true] i { width: 4px; }
[data-c-bars='2'] .bars i { border-radius: 8px 8px 2px 2px; }
[data-c-bars='3'] .bars i { background: none; border: 1.5px solid var(--soft); border-bottom-width: 1.5px; }
[data-c-bars='3'] .bars [aria-pressed=true] i { background: var(--dye, var(--ink)); border-color: transparent; }
[data-c-bars='4'] .bars i { -webkit-mask: repeating-linear-gradient(0deg, #000 0 2px, transparent 2px 5px); mask: repeating-linear-gradient(0deg, #000 0 2px, transparent 2px 5px); }
[data-c-bars='5'] .bars { gap: 8px; }
[data-c-bars='5'] .bars i { border-radius: 14px 14px 4px 4px; height: calc(var(--v) * (100% - 54px)); min-height: 8px; background: color-mix(in srgb, var(--dye, var(--ink)) 20%, var(--page)); }
[data-c-bars='5'] .bars [aria-pressed=true] i { background: var(--dye2, var(--ink)); }
[data-c-bars='5'] .bars [aria-pressed=true] canvas { display: block; }
[data-c-bars='5'] .bars [aria-pressed=true] i b { display: block; }
[data-c-bars='6'] .bars { gap: 0; }
[data-c-bars='6'] .bars svg { display: block; }
[data-c-bars='6'] .bars i { height: calc(100% - 28px); background: none; width: 0; }
[data-c-bars='6'] .bars [aria-pressed=true] i { background: linear-gradient(var(--ink), var(--ink)) 0 0/0 0; }
[data-c-bars='6'] .bars [aria-pressed=true] i::after { content: ''; position: absolute; inset: 22px auto 0 -1px; border-left: 1.5px dotted var(--ink); }
[data-c-bars='6'] .bars [aria-pressed=true] i::before { content: ''; position: absolute; z-index: 1; left: -6px; top: calc((1 - var(--v)) * (100% - 26px) + 20px); width: 12px; height: 12px; border-radius: 50%; background: var(--dye, var(--ink)); box-shadow: 0 0 0 3px var(--page); }
[data-c-bars='6'] .bars [aria-pressed=true] i b { display: block; bottom: auto; top: 0; }
[data-c-bars='7'] .bars { gap: 10px; }
[data-c-bars='7'] .bars button { position: relative; }
[data-c-bars='7'] .bars button::before { content: ''; position: absolute; inset: 24px 0 28px; border-radius: 12px; background: var(--press); }
[data-c-bars='7'] .bars i { height: calc(var(--v) * (100% - 52px)); min-height: 12px; border-radius: 12px; background: color-mix(in srgb, var(--dye, var(--ink)) 42%, var(--page)); }
[data-c-bars='7'] .bars [aria-pressed=true] i { background: var(--dye, var(--ink)); }
[data-c-bars='7'] .bars [aria-pressed=true] i b { display: block; }
/* month */
[data-c-month='2'] .month button:enabled { background: color-mix(in srgb, var(--dye, var(--ink)) calc(8% + var(--v) * 62%), var(--page)); }
[data-c-month='2'] .month i { display: none; }
[data-c-month='2'] .month .now { color: var(--ink); box-shadow: inset 0 0 0 2px var(--ink); }
[data-c-month='2'] .month small { color: inherit; }
[data-c-month='3'] .month button { background: none; color: var(--ink); justify-content: center; padding: 0; z-index: 0; }
[data-c-month='3'] .month button:disabled { color: var(--soft); }
[data-c-month='3'] .month small { display: none; }
[data-c-month='3'] .month i { z-index: -1; inset: 0; margin: auto; width: calc(16px + var(--v) * 34px); height: calc(16px + var(--v) * 34px); border-radius: 50%; opacity: .5; }
[data-c-month='3'] .month .now { text-decoration: underline; text-decoration-thickness: 2px; text-underline-offset: 5px; }
[data-c-month='4'] .month { gap: 0; }
[data-c-month='4'] .month button { border-radius: 0; border-top: 1px solid var(--line); align-items: start; padding-left: 4px; font-size: 14px; }
[data-c-month='4'] .month > span { text-align: left; padding-left: 4px; }
[data-c-month='4'] .month i { left: 4px; }
[data-c-month='4'] .month .now { background: none; color: var(--ink); border-top: 2.5px solid var(--ink); }
/* swipe */
[data-c-swipe='1'] .swipe .acts button { background: var(--press); }
[data-c-swipe='1'] .swipe .acts button + button { background: var(--ink); color: var(--page); }
[data-c-swipe='2'] .swipe .acts { gap: 6px; padding: 8px 10px; }
[data-c-swipe='2'] .swipe .acts button { width: 72px; border-radius: 18px; border: 1px solid var(--faint); }
[data-c-swipe='3'] .swipe .acts button { color: var(--soft); }
[data-c-swipe='3'] .swipe .acts svg { display: none; }
[data-c-swipe='3'] .swipe .acts button { text-decoration: underline; text-underline-offset: 5px; color: var(--ink); font-size: 15px; }
[data-c-swipe='4'] .swipe .acts button { background: var(--hot); color: #160b00; }
[data-c-swipe='4'] .swipe .acts button + button { background: var(--danger); color: var(--page); }
/* loading */
[data-c-loading='2'] .wait .wv { display: none; }
[data-c-loading='2'] .wait .sk { display: grid; gap: 12px; }
[data-c-loading='3'] .wait .wv { display: none; }
[data-c-loading='3'] .wait .sb { display: block; height: 72px; border-radius: var(--r-card); overflow: hidden; }
[data-c-loading='4'] .wait .wv { width: 100%; height: 3px; background: var(--line); overflow: hidden; }
[data-c-loading='4'] .wait .wv i { width: 40%; transform: none; animation: ln 1.2s infinite ease-in-out; flex: none; }
[data-c-loading='4'] .wait .wv i ~ i { display: none; }
/* ask */
[data-c-ask='2'] .ask { background: var(--dye2); color: #140a04; --ask-ink: #140a04; --ask-soft: #140a04; --ask: var(--dye2); --ask-line: #140a0466; }
[data-c-ask='2'] .ask .btn.full, [data-c-ask='2'] .ask .tag { background: #140a04; color: #fff; }
[data-c-ask='3'] .ask > canvas { display: none; }
[data-c-ask='3'] .ask::before { content: ''; position: absolute; inset: 0 0 auto; height: 6px; background: linear-gradient(90deg, var(--dye1), var(--dye2)); }
[data-c-ask='4'] .ask { background: none; color: var(--ink); box-shadow: inset 0 0 0 1.5px var(--ink); --ask-ink: var(--ink); --ask-soft: var(--soft); --ask: var(--page); --ask-line: var(--faint); padding-top: 92px; }
[data-c-ask='4'] .ask > canvas { height: 76px; }
`;
document.head.insertAdjacentHTML('beforeend', `<style id="part-css">${PART_CSS}</style>`);
