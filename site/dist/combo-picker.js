"use strict";

window.createComboPicker = function (cards, english) {
    const t = (zh, en) => english ? en : zh;
    function element(tag, className, text) {
        const node = document.createElement(tag);
        if (className) node.className = className;
        if (text !== undefined) node.textContent = text;
        if (tag === "button") node.type = "button";
        return node;
    }

    const dialog = element("dialog", "combo-picker");
    const head = element("div", "combo-picker-head");
    const heading = element("h2");
    const cancel = element("button", "", t("取消", "Cancel"));
    head.append(heading, cancel);

    const filters = element("div", "combo-picker-filters");
    const search = element("input");
    search.type = "search";
    search.autofocus = true;
    search.placeholder = t("搜索名称、ID 或说明", "Search by name, ID or description");
    search.setAttribute("aria-label", search.placeholder);
    const category = element("select");
    category.setAttribute("aria-label", t("法术类别", "Spell category"));
    category.add(new Option(t("全部类别", "All categories"), ""));
    for (const [id, label] of new Map(cards.map(card => [card.categoryId, card.category]))) {
        category.add(new Option(label, id));
    }
    filters.append(search, category);

    const count = element("p", "combo-picker-count");
    count.setAttribute("role", "status");
    const list = element("div", "combo-picker-list");
    const foot = element("div", "combo-picker-foot");
    const clear = element("button", "combo-picker-clear", t("清空槽位", "Clear slot"));
    foot.append(clear);
    dialog.append(head, filters, count, list, foot);
    document.body.append(dialog);

    let select;
    function choose(id) {
        dialog.close();
        select(id);
    }
    cancel.addEventListener("click", () => dialog.close());
    clear.addEventListener("click", () => choose(null));

    const entries = cards.map(card => {
        const button = element("button", "combo-picker-card");
        button.dataset.spell = card.id;
        button.append(window.comboIcon(card),
            element("span", "combo-picker-name", card.name),
            element("span", "combo-picker-mana", t("法力 ", "Mana ") + card.mana));
        button.addEventListener("click", () => choose(card.id));
        const text = [card.name, card.id, card.effect, card.detailedEffect].join(" ").toLowerCase();
        return {card, button, text};
    });

    function render() {
        const words = search.value.trim().toLowerCase().split(/\s+/);
        const matches = entries.filter(({card, text}) =>
            (!category.value || category.value === card.categoryId) &&
            words.every(word => text.includes(word)));
        list.replaceChildren(...matches.map(entry => entry.button));
        list.scrollTop = 0;
        count.textContent = matches.length
            ? t("共 " + matches.length + " 张法术卡", matches.length + " of " + cards.length + " spells")
            : t("没有匹配的法术，请更换关键词或类别。", "No matches. Try another keyword or category.");
    }
    search.addEventListener("input", render);
    category.addEventListener("change", render);

    return (slotNumber, currentId, onSelect) => {
        select = onSelect;
        heading.textContent = t("为第 " + slotNumber + " 格选择法术", "Choose a spell for slot " + slotNumber);
        dialog.setAttribute("aria-label", heading.textContent);
        clear.disabled = !currentId;
        for (const {card, button} of entries) {
            button.setAttribute("aria-pressed", String(card.id === currentId));
        }
        search.value = "";
        category.value = "";
        render();
        dialog.showModal();
    };
};
