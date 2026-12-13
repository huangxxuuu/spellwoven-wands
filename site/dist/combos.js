"use strict";
(() => {
    const en = document.documentElement.lang === "en";
    const t = (zh, english) => en ? english : zh;
    const form = document.querySelector("#editor");
    const fields = document.querySelector("#stats");
    const slots = document.querySelector("#slots");
    const library = document.querySelector("#library");
    const status = document.querySelector("#feedback");
    const save = form.querySelector("[type=submit]");
    const name = form.elements.namedItem("title");
    const notes = form.elements.namedItem("description");
    const storageKey = "nw-guide-builds-v1";
    const inputs = {};
    let builds = [], active = null, spells = [], dirty = false, dragIndex = null;
    let cards, pick;
    function node(tag, text, cls) {
        const el = document.createElement(tag);
        if (text != null) el.textContent = text;
        if (cls) el.className = cls;
        return el;
    }
    window.comboIcon = card => {
        const el = node("span", null, "tile");
        const n = card.iconIndex;
        el.style.backgroundPosition = (n % 16) / 15 * 100 + "% " + Math.floor(n / 16) / 15 * 100 + "%";
        el.setAttribute("aria-hidden", "true");
        return el;
    };
    const tooltip = node("div", null, "spell-tooltip");
    tooltip.id = "spell-tooltip";
    tooltip.setAttribute("role", "tooltip");
    tooltip.hidden = true;
    let anchor = null;
    function hideTooltip() {
        if (!anchor) return;
        anchor.removeAttribute("aria-describedby");
        anchor = null;
        tooltip.hidden = true;
    }
    function showTooltip(target) {
        if (!target || target === anchor) return;
        const card = cards?.get(target.dataset.spell);
        if (!card) return;
        hideTooltip();
        anchor = target;
        const heading = node("div", null, "spell-tooltip-heading");
        heading.append(window.comboIcon(card), node("strong", card.name));
        tooltip.replaceChildren(heading, node("p", card.effect));
        if (card.detailedEffect && card.detailedEffect !== card.effect) {
            tooltip.append(node("p", card.detailedEffect, "spell-tooltip-detail"));
        }
        // Keep the tooltip in the same top layer as the modal picker.
        (anchor.closest("dialog") || document.body).append(tooltip);
        anchor.setAttribute("aria-describedby", tooltip.id);
        tooltip.hidden = false;
        const rect = anchor.getBoundingClientRect();
        const gap = 10, width = tooltip.offsetWidth, height = tooltip.offsetHeight;
        const left = rect.left + (rect.width - width) / 2;
        const above = rect.top - height - gap;
        const top = above >= gap ? above : rect.bottom + gap;
        tooltip.style.left = Math.max(gap, Math.min(left, innerWidth - width - gap)) + "px";
        tooltip.style.top = Math.max(gap, Math.min(top, innerHeight - height - gap)) + "px";
    }
    document.addEventListener("pointerover", event => {
        if (event.pointerType !== "touch" && !event.buttons) showTooltip(event.target.closest("[data-spell]"));
    });
    document.addEventListener("pointerout", event => {
        if (anchor && !anchor.contains(event.relatedTarget)) hideTooltip();
    });
    document.addEventListener("focusin", event => {
        if (event.target.matches("[data-spell]:focus-visible")) showTooltip(event.target);
    });
    document.addEventListener("focusout", hideTooltip);
    document.addEventListener("keydown", event => {
        if (event.key === "Escape") hideTooltip();
    });
    for (const event of ["scroll", "pointerdown", "dragstart", "close", "click"]) {
        document.addEventListener(event, hideTooltip, true);
    }
    window.addEventListener("resize", hideTooltip);
    window.addEventListener("blur", hideTooltip);
    function field(key, title, initial, choices, min, max, step) {
        const label = node("label", title);
        const input = node(choices ? "select" : "input");
        input.name = key;
        if (choices) {
            for (const [value, caption] of choices) input.add(new Option(caption, value));
        } else {
            Object.assign(input, {type:"number", min, max, step, required:true});
        }
        input.value = initial;
        inputs[key] = {input, initial};
        label.append(input);
        (fields.childElementCount < 3 ? fields : document.querySelector("#extra")).append(label);
    }
    const range = (min,max) => Array.from({length:max-min+1}, (_,i) => [min+i,min+i]);
    field("capacity",t("符文槽","Capacity"),2,range(2,12));
    field("draw",t("释放数","Spells per cast"),1,range(1,6));
    field("shuffle",t("抽牌顺序","Draw order"),"ordered",[
        ["ordered",t("非乱序","In order")],["shuffle",t("乱序","Shuffle")]]);
    field("always",t("固有修饰","Always cast"),"none",[
        ["none",t("无","None")],["speed_up",t("加速","Speed Up")],["precision",t("精准","Precision")]]);
    field("mana",t("魔力储量","Max mana"),120,null,24,1200,1);
    field("regen",t("魔力回涌 / 秒","Mana per second"),18,null,2,320,1);
    field("delay",t("施咒间歇（秒）","Cast delay (s)"),0.65,null,0.08,2.4,0.01);
    field("recharge",t("回充时长（秒）","Recharge (s)"),1.4,null,0.1,6,0.01);
    field("spread",t("偏斜（°）","Spread (°)"),6,null,0,15,0.5);
    const capacity = inputs.capacity.input;
    const changed = () => { dirty = true; status.textContent = ""; };
    const mayLeave = () => !dirty || confirm(t("放弃未保存的修改？","Discard unsaved changes?"));
    function redraw() {
        slots.replaceChildren();
        spells.forEach((id, index) => {
            const card = cards.get(id);
            const btn = node("button", null, "combo-slot");
            btn.type = "button";
            btn.draggable = !!card;
            if (card) btn.dataset.spell = card.id;
            btn.append(node("small", String(index+1).padStart(2,"0")),
                card ? window.comboIcon(card) : node("span","+"),
                node("span",card ? card.name : id || t("空槽","Empty")));
            btn.addEventListener("click", () => pick(index+1, id, next => {
                if (next === id) return;
                spells[index] = next;
                changed();
                redraw();
                slots.children[index].focus();
            }));
            btn.ondragstart = event => {
                dragIndex = index;
                event.dataTransfer.setData("text/plain", id);
                event.dataTransfer.effectAllowed = "move";
            };
            btn.ondragover = event => {
                if (dragIndex == null) return;
                event.preventDefault();
                btn.classList.add("drag-over");
            };
            btn.ondragleave = () => btn.classList.remove("drag-over");
            btn.ondragend = () => {
                dragIndex = null;
                for (const el of slots.children) el.classList.remove("drag-over");
            };
            btn.ondrop = event => {
                event.preventDefault();
                const from = dragIndex;
                dragIndex = null;
                btn.classList.remove("drag-over");
                if (from == null || from === index) return;
                [spells[index], spells[from]] = [spells[from], spells[index]];
                changed();
                redraw();
            };
            slots.append(btn);
        });
    }
    capacity.addEventListener("change", () => {
        const size = Number(capacity.value);
        if (spells.slice(size).some(Boolean) && !confirm(t("缩小容量会移除超出格数的卡牌，继续吗？","Remove cards outside the new capacity?"))) {
            capacity.value = spells.length;
            return;
        }
        spells = Array.from({length:size}, (_, i) => spells[i] || null);
        changed();
        redraw();
    });
    form.addEventListener("input", event => {
        if (event.target !== capacity) changed();
        name.setCustomValidity("");
    });
    function open(build) {
        active = build?.id ?? null;
        for (const [key, {input,initial}] of Object.entries(inputs)) input.value = build?.stats[key] ?? initial;
        name.value = build?.name ?? "";
        name.setCustomValidity("");
        notes.value = build?.notes ?? "";
        spells = Array.from({length:Number(capacity.value)}, (_,i) => build?.spells[i] ?? null);
        dirty = false;
        save.textContent = build ? t("保存修改","Save changes") : t("保存组合","Save build");
        status.textContent = "";
        redraw();
        renderLibrary();
    }
    function persist(next) {
        try {
            localStorage.setItem(storageKey, JSON.stringify(next));
            builds = next;
            return true;
        } catch {
            status.textContent = t("保存失败，请检查浏览器的本地存储权限和剩余空间。","Could not save. Check browser storage permissions and free space.");
            return false;
        }
    }
    function buildCard(build, number, sample = false) {
        const entry = node("article", null, "combo-entry wand-example");
        const stats = build.stats;
        const random = stats.shuffle === "shuffle";
        const title = node("div", null, "example-heading");
        title.append(node("small", String(number).padStart(2,"0")),
            node("h3", build.name));
        entry.append(title);
        const panel = node("div", null, "example-panel");
        const wand = node("div", null, "example-wand");
        const visual = node("img");
        visual.src = (en ? "../" : "") + "assets/" + (random ? "ember" : Number(stats.draw) > 2 ? "jade" : "azure") + ".webp";
        visual.alt = "";
        const meta = node("div");
        meta.append(node("strong", random ? t("乱序","Shuffle") : t("非乱序","Non-shuffle")),
            node("span", t("释放数 ","Spells per cast ") + (stats.draw || 1)));
        wand.append(visual, meta);
        const line = node("ol", null, "example-sequence");
        line.setAttribute("aria-label",t("法术槽位","Spell slots"));
        function addSpell(id, position, innate) {
            const card = cards.get(id);
            const cell = node("li", null, innate ? "innate" : "");
            const target = node(card ? "a" : "span",null,"example-spell");
            if (card) {
                target.href = "spells.html?card=" + encodeURIComponent(id);
                target.dataset.spell = card.id;
            }
            const frame = node("span",null,"example-frame");
            frame.append(card ? window.comboIcon(card) : node("span","·"));
            target.append(node("small",position),frame,node("span",card?.name || id || t("空槽","Empty")));
            cell.append(target);
            line.append(cell);
        }
        if (stats.always && stats.always !== "none") addSpell(stats.always,t("固有","Innate"),true);
        build.spells.forEach((id,i) => addSpell(id,String(i+1).padStart(2,"0"),false));
        panel.append(wand,line);
        entry.append(panel);
        if (build.notes) entry.append(node("p",build.notes,"example-notes"));
        if (!sample) {
            const details = node("details",null,"example-details");
            details.append(node("summary",t("法杖属性","Wand stats")));
            const list = node("dl");
            for (const key of ["capacity","mana","regen","delay","recharge","spread"]) {
                const input = inputs[key].input;
                list.append(node("dt",input.parentElement.firstChild.textContent),node("dd",stats[key]));
            }
            details.append(list);
            entry.append(details);
        }
        return entry;
    }
    function renderLibrary() {
        library.replaceChildren();
        if (builds.length) library.append(node("h2",t("我的组合","My builds")));
        for (const [index, build] of builds.entries()) {
            const entry = buildCard(build, index+1);
            if (build.id === active) entry.setAttribute("aria-current","true");
            const actions = node("div", null, "combo-actions");
            const edit = node("button", t("编辑","Edit"));
            edit.onclick = () => {
                if (!mayLeave()) return;
                document.querySelector("#workshop").open = true;
                open(build);
                form.scrollIntoView({block:"start"});
                capacity.focus({preventScroll:true});
            };
            const remove = node("button",t("删除","Delete"),"danger");
            remove.onclick = () => {
                if (active === build.id && !mayLeave()) return;
                if (!confirm(t("删除「"+build.name+"」？","Delete “"+build.name+"”?"))) return;
                if (!persist(builds.filter(row => row.id !== build.id))) return;
                if (active === build.id) open(null);
                else renderLibrary();
            };
            actions.append(edit, remove);
            entry.append(actions);
            library.append(entry);
        }
    }
    form.onsubmit = event => {
        event.preventDefault();
        if (save.disabled) return;
        if (!name.value.trim()) {
            name.setCustomValidity(t("请填写法杖名称。","Enter a wand name."));
            name.reportValidity();
            return;
        }
        if (!spells.some(Boolean)) {
            status.textContent = t("请至少装入一张法术卡。","Add at least one spell.");
            slots.firstElementChild.focus();
            return;
        }
        const stats = Object.fromEntries(Object.entries(inputs).map(([key,{input}]) => [key,input.value]));
        const build = {id:active ?? crypto.randomUUID(), name:name.value.trim(), notes:notes.value.trim(), stats, spells:[...spells]};
        const next = active ? builds.map(row => row.id === active ? build : row) : [build,...builds];
        if (!persist(next)) return;
        open(build);
        status.textContent = t("已保存到此浏览器。","Saved in this browser.");
        library.querySelector('[aria-current="true"]')?.scrollIntoView({block:"center"});
    };
    document.querySelector("#new-build").onclick = () => {
        if (!cards || !mayLeave()) return;
        open(null);
        form.scrollIntoView({block:"start"});
        capacity.focus({preventScroll:true});
    };
    window.addEventListener("beforeunload", event => {
        if (dirty) {
            event.preventDefault();
            event.returnValue = "";
        }
    });
    document.querySelector('a[href="#workshop"]').addEventListener("click", () => {
        document.querySelector("#workshop").open = true;
    });
    async function init() {
        for (const input of form.elements) input.disabled = true;
        const response = await fetch(en ? "../catalog.en.json?v=cards-20261214" : "catalog.json?v=cards-20261214");
        if (!response.ok) throw new Error(response.statusText);
        const data = await response.json();
        cards = new Map(data.cards.map(card => [card.id,card]));
        const featured = document.querySelector("#featured");
        for (const [index, preset] of window.featuredBuilds.entries()) {
            const entry = buildCard({
                name:preset.name[en ? 1 : 0], notes:preset.notes[en ? 1 : 0],
                spells:preset.spells, stats:{shuffle:"ordered", draw:1}
            },index+1,true);
            entry.id = preset.id;
            featured.append(entry);
        }
        const selected = document.getElementById(location.hash.slice(1));
        if (selected && featured.contains(selected)) selected.scrollIntoView({block:"start"});
        pick = window.createComboPicker(data.cards,en);
        for (const input of form.elements) input.disabled = false;
        try {
            const stored = JSON.parse(localStorage.getItem(storageKey) || "[]");
            if (!Array.isArray(stored) || !stored.every(b => b?.stats && Array.isArray(b.spells))) throw new Error();
            // Match the game's saved-card conversions without rewriting browser storage.
            const replacements = new Map([
                ["trigger_hit", "spark_hit"], ["trigger_timer", "spark_timer"],
                ["weak_homing", "homing_rotate"], ["target_players_all", "target_players_other"]
            ]);
            builds = stored.map(build => ({
                ...build, spells: build.spells.map(id => replacements.get(id) ?? id)
            }));
            open(null);
        } catch {
            open(null);
            save.disabled = true;
            status.textContent = t("无法读取本地组合，暂时只能编辑。","Browser storage is unavailable. Editing only.");
        }
    }
    init().catch(() => {
        status.textContent = t("法术图鉴加载失败，请刷新页面重试。","Could not load the spell archive. Reload to try again.");
    });
})();
