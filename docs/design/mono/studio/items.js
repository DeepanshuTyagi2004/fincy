// Every file that defines screens, in rail order. Both the studio and the phone load this.
const SCREEN_FILES = ['parts', 'home', 'homemore', 'start', 'payments', 'linked', 'insights', 'budgets', 'splits', 'settleup', 'splitflow', 'profile', 'profilemore', 'premium', 'outside', 'basics'];
const HERE = document.currentScript.src.replace(/items\.js.*$/, '');
document.write(SCREEN_FILES.map(f => `<script src="${HERE}screens/${f}.js"><\/script>`).join(''));
