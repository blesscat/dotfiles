"""Build Cider's sidebar from the installed Herdr Spaces mod."""
from pathlib import Path
import os
import tempfile

mods = Path(os.environ.get("HERDR_APP_HOME", Path.home() / ".config/herdr-app")) / "mods"
source = mods / "spaces"
target = mods / "cider-spaces"
if not (source / "main.js").exists():
    print("Open Herdr Desktop first, then rerun scripts/herdr_machine_order.py")
    raise SystemExit(0)

js = (source / "main.js").read_text()
def replace_once(old, new):
    global js
    if js.count(old) != 1:
        raise SystemExit("Herdr Spaces changed. Review the Cider sidebar patch before regenerating.")
    js = js.replace(old, new)

replace_once("    const machineNames = [null, ...remote];", """
    const available = [null, ...remote];
    const saved = shared("cider.machineOrder");
    const machineNames = [...new Set([
      ...(Array.isArray(saved) ? saved.filter(name => available.includes(name)) : []),
      ...available
    ])];
    const moveButton = (m, delta) => {
      const i = machineNames.indexOf(m);
      const j = i + delta;
      const up = delta < 0;
      return div().id(`cider-move-${i}-${delta}`).flex_none().px(4).rounded(4)
        .hover(s => s.bg(t.hover).text_color(t.foreground))
        .tooltip(up ? "Move machine up" : "Move machine down")
        .on_click((_e, cx) => {
          cx.stop_propagation();
          const next = [...machineNames];
          [next[i], next[j]] = [next[j], next[i]];
          setShared("cider.machineOrder", next);
          cx.notify();
        }).child(up ? "↑" : "↓");
    };""")
anchor = '          .when(connected, el => el.child(div().id(`machine-add-'
replace_once(anchor, """          .when(m !== machineNames[0], el => el.child(moveButton(m, -1)))
          .when(m !== machineNames[machineNames.length - 1], el => el.child(moveButton(m, 1)))
""" + anchor)

# Record the rows in draw order, including a marker for a folded active group.
replace_once('import { spaces, machines,', 'import { nextCommand, spaces, machines,')
replace_once('    const rows = this.ordered();', """    const rows = this.ordered();
    this.navigation = [];""")
replace_once('      return rows.map(draw);', """      this.navigation = rows.map(r => r.w.id);
      return rows.map(draw);""")
replace_once('      const items = [cell(head)', """      for (const { w } of mine) {
        if (!folded) this.navigation.push(w.id);
        else if (w.active) this.navigation.push(null);
      }
      const items = [cell(head)""")
replace_once('  init(_props, cx) {', """  navigate(step) {
    const current = spaces();
    const active = current.find(s => s.active)?.id;
    const live = new Set(current.map(s => s.id));
    const ids = this.navigation.filter(id => id === null || live.has(id));
    let pos = ids.indexOf(active);
    if (pos < 0) pos = ids.indexOf(null);
    if (pos < 0 && step < 0) pos = 0;
    for (let n = 0; n < ids.length; n++) {
      pos = (pos + step + ids.length) % ids.length;
      const id = ids[pos];
      if (id === null) continue;
      if (id !== active) run("space.select", { id });
      return;
    }
  }

  init(_props, cx) {
    this.navigation = [];
    cx.spawn(async (ctx) => {
      for (;;) {
        const cmd = await nextCommand();
        if (cmd === "next" || cmd === "prev") {
          this.navigate(cmd === "next" ? 1 : -1);
          ctx.notify();
        }
      }
    });""")

target.mkdir(exist_ok=True)
for name, data in [("mod.json", (source / "mod.json").read_text()), ("main.js", js)]:
    with tempfile.NamedTemporaryFile(mode="w", dir=target, delete=False) as f:
        f.write(data)
    os.replace(f.name, target / name)

# The same layout uses proportional type for titles containing Han text.
tabs = mods / "tabs"
tab_js = (tabs / "main.js").read_text()
anchor = ".truncate().child(c.zoomed"
if tab_js.count(anchor) != 1:
    raise SystemExit("Herdr Tabs changed. Review the title font patch.")
tab_js = tab_js.replace(anchor, r""".truncate()
          .when(/\p{Script=Han}/u.test(name), el => el.font_family("MiSans TC"))
          .child(c.zoomed""")
tab_target = mods / "cider-tabs"
tab_target.mkdir(exist_ok=True)
(tab_target / "mod.json").write_text((tabs / "mod.json").read_text())
(tab_target / "main.js").write_text(tab_js)

# Style each Agents label separately so adjacent Latin text keeps the UI font.
agents = mods / "agents"
js = (agents / "main.js").read_text()
replace_once('openOverlay({ mod: "agents",', 'openOverlay({ mod: "cider-agents",')
for label in ("name", r"`\u00b7 ${more}`", "machine", "k.name || k.template || k.program?.name || k.address"):
    replace_once(f".child({label})", rf'.when(/\p{{Script=Han}}/u.test({label}), el => el.font_family("MiSans TC")).child({label})')
agent_target = mods / "cider-agents"
agent_target.mkdir(exist_ok=True)
(agent_target / "mod.json").write_text((agents / "mod.json").read_text())
(agent_target / "main.js").write_text(js)
