"use strict";
(() => {

const docRoot = document.documentElement;
const flags = new URLSearchParams(location.search);
const appFrame = /BiliApp|BiliHarmony/i.test(navigator.userAgent);
const preview = flags.get("preview")==="1";
const phonePreview = preview && flags.get("mobile")==="1";
if (appFrame || phonePreview) docRoot.setAttribute("data-phone-frame","");
function applyFrame(state) {
const area=state?.safeArea;
if (!area || !appFrame) return;
for (const side of ["top","right","bottom","left"]) {
const px=area[side];
if (Number.isFinite(px) && px>=0) docRoot.style.setProperty("--in-"+side,px+"px");
}
}
if (appFrame && window.toy?.getContainerState) {
try {
window.toy.getContainerState().then(applyFrame).catch(()=>{});
window.toy.onContainerChange?.(applyFrame);
} catch (_) {}
}
const slot = document.getElementById("guide");
const home = document.createElement("template");
home.content.append(...Array.from(slot.childNodes, child => child.cloneNode(true)));
const pages = new Map([["zh/index",home]]);
for (const page of document.querySelectorAll("template[data-route]")) pages.set(page.dataset.route,page);
let current = "zh/index";
let byId = new Map();
let openEntry = null;
let lang = "zh";
const t = (zh, en) => lang === "en" ? en : zh;
function element(tag, text, className) {
const el = document.createElement(tag);
if (text != null) el.textContent = text;
if (className) el.className = className;
return el;
}
function icon(card) {
const tile = element("span", "", "tile");
tile.setAttribute("aria-hidden", "true");
tile.dataset.icon = card.iconIndex;
return tile;
}
const tooltip = element("div", null, "spell-tooltip");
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
const card = byId.get(target.dataset.spell);
if (!card) return;
hideTooltip();
anchor = target;
const heading = element("div", null, "spell-tooltip-heading");
heading.append(icon(card), element("strong", card.name));
tooltip.replaceChildren(heading, element("p", card.effect));
if (card.detailedEffect && card.detailedEffect !== card.effect) {
tooltip.append(element("p", card.detailedEffect, "spell-tooltip-detail"));
}
document.body.append(tooltip);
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
for (const event of ["scroll", "pointerdown", "close", "click"]) {
document.addEventListener(event, hideTooltip, true);
}
window.addEventListener("resize", hideTooltip);
window.addEventListener("blur", hideTooltip);
function mountArchive(data) {
const category = document.querySelector("#category");
const station = document.querySelector("#station");
const entries = document.querySelector("#entries");
const count = document.querySelector("#count");
const dialog = document.querySelector("#card-detail");
const noRecipe = t("无制作配方","No crafting recipe");
const {cards,tags} = data;
function signed(value) {
return value > 0 ? "+" + value : String(value);
}
function craftingRecipes(card) {
const section = element("section", undefined, "crafting-recipes");
if (!card.recipes.length) return section;
section.append(element("h3", t("制作配方", "Crafting recipes")));
if (card.recipes.length > 1) {
section.append(element("p", t("以下配方任选一种。", "Choose any one of these recipes."), "recipe-hint"));
}
const stations = {nw_workbench: t("奥术台", "Arcane Workbench"), nw_engraver: t("武器刻印台", "Weapon Engraving Table")};
card.recipes.forEach((recipe, index) => {
const row = element("div", undefined, "crafting-recipe");
row.dataset.recipe = recipe.name;
const title = (card.recipes.length > 1 ? t("配方 ", "Recipe ") + (index + 1) + " · " : "") + stations[recipe.station];
row.append(element("p", title, "recipe-station"));
const ingredients = element("ul", undefined, "recipe-ingredients");
for (const material of recipe.ingredients) {
const item = element("li");
const link = element(material.href ? "a" : "span", undefined, "recipe-material");
if (material.href) link.setAttribute("href",material.href);
link.title = material.name + " ×" + material.count;
link.setAttribute("aria-label", link.title);
const slot = element("span", undefined, "ingredient-slot");
slot.setAttribute("aria-hidden", "true");
const image = element("img");
image.setAttribute("src", material.icon);
image.alt = "";
image.width = image.height = 64;
slot.append(image, element("span", String(material.count), "ingredient-count"));
link.append(slot, element("span",material.name,"ingredient-name"));
item.append(link);
ingredients.append(item);
}
row.append(ingredients);
section.append(row);
});
return section;
}
function showCard(card) {
const heading = element("h2", card.name);
heading.id = "detail-name";
const title = element("div", "", "detail-title");
title.append(icon(card), heading);
const attributes = element("dl", undefined, "spell-attrs");
for (const [label, value] of card.fields) {
attributes.append(element("dt", label), element("dd", value));
}
const modeNotes = element("div", undefined, "difficulty-notes");
const modes = [["fun", t("爽快", "Fun")], ["balanced", t("平衡", "Balanced")],
["balanced_loot", t("平衡·掉落限定", "Balanced: Loot Only")]];
for (const [key, label] of [["mana", t("法力消耗", "Mana cost")],
["delay", t("施放修正", "Cast delay")], ["recharge", t("充能修正", "Recharge")]]) {
if (card.modeValues && new Set(modes.map(([mode]) => card.modeValues[mode][key])).size > 1) {
modeNotes.append(element("p", label + t("（按世界难度）：", " (by world difficulty): ") +
modes.map(([mode, name]) => name + " " + signed(card.modeValues[mode][key])).join(" / ")));
}
}
const sources = element("ul");
card.sources.slice(card.recipes.length).forEach(source => sources.append(element("li", source)));
const details = element("div", undefined, "spell-data");
details.hidden = true;
details.append(element("p", card.detailedEffect, "effect"));
const toggle = element("button", t("详细数据", "Detailed data"), "detail-toggle");
toggle.type = "button";
toggle.setAttribute("aria-expanded", "false");
toggle.addEventListener("click", () => {
details.hidden = !details.hidden;
toggle.setAttribute("aria-expanded", String(!details.hidden));
toggle.textContent = details.hidden ? t("详细数据", "Detailed data") : t("收起数据", "Hide data");
});
document.querySelector("#detail-content").replaceChildren(title,
element("small", [card.category, card.subgroup, card.rarity, ...card.tags].filter(Boolean).join("　/　")),
element("p", card.tags.join(" · "), "card-tags"),
element("p", card.effect, "effect"), element("h3", t("法术属性", "Spell stats")), attributes, modeNotes, toggle, details,
craftingRecipes(card), element("h3", card.recipes.length ? t("其他获取途径", "Other acquisition") : t("获取途径", "Acquisition")),
sources, element("small", card.id));
if (!dialog.open) dialog.showModal();
dialog.scrollTop = 0;
}
function groupHeading(tag, title, size) {
const heading = element(tag, title);
heading.append(element("small", size + t(" 张", " cards")));
return heading;
}
function makeGroup(title, matches, level = "h2") {
const section = element("section", "", "spell-group");
const grid = element("div", "", "spell-grid");
grid.append(...matches.map(row => row.button));
section.append(groupHeading(level, title, matches.length), grid);
return section;
}
const categories = [...new Set(cards.map(card => card.category))];
for (const value of categories) {
category.add(new Option(value, value));
const subgroups = new Set(cards.filter(card => card.category === value && card.subgroup).map(card => card.subgroup));
if (subgroups.size) {
const options = element("optgroup");
options.label = value + t("细分", " subcategories");
for (const sub of subgroups) options.append(new Option(sub, value + "/" + sub));
category.append(options);
}
}
for (const value of new Set(cards.map(card => card.station || noRecipe))) station.add(new Option(value, value));
const rows = cards.map(card => {
const button = element("button", undefined, "spell-card");
button.type = "button";
button.setAttribute("aria-haspopup", "dialog");
button.append(icon(card), element("span", card.name));
button.addEventListener("click", () => showCard(card));
return {card,button};
});
let selected = "";
const tagBox = document.querySelector("#tags .tag-options");
const tagButtons = [{id:"",text:t("全部标签","All tags")},...tags].map(tag => {
const button = element("button",tag.text,"tag-option");
button.type = "button";
button.addEventListener("click",() => {selected = tag.id; render();});
tagBox.append(button);
return {id:tag.id,button};
});
function render() {
const candidates = rows.filter(({card}) => (!category.value || category.value === card.category ||
category.value === card.category + "/" + card.subgroup) &&
(!station.value || station.value === (card.station || noRecipe)));
const available = new Set(candidates.flatMap(({card}) => card.tagIds));
if (selected && !available.has(selected)) selected = "";
for (const {id,button} of tagButtons) {
button.hidden = !!id && !available.has(id);
button.setAttribute("aria-pressed",String(selected === id));
}
const filtered = candidates.filter(({card}) => !selected || card.tagIds.includes(selected));
const total = filtered.length;
const groups = [];
for (const kind of categories) {
const group = filtered.filter(row => row.card.category === kind);
if (!group.length) continue;
if (group[0].card.subgroup) {
const parent = element("section", "", "spell-group spell-family");
parent.append(groupHeading("h2", kind, group.length));
for (const sub of new Set(group.map(row => row.card.subgroup))) {
parent.append(makeGroup(sub, group.filter(row => row.card.subgroup === sub), "h3"));
}
groups.push(parent);
} else {
groups.push(makeGroup(kind, group));
}
}
entries.replaceChildren(...groups);
count.textContent = total ? t("显示 ", "Showing ") + total + " / " + cards.length + t(" 张法术卡", " spell cards")
: t("没有匹配的法术卡，请重置筛选。","No matching spells. Reset the filters to see all cards.");
}
category.addEventListener("change",render);
station.addEventListener("change",render);
function reset() {
category.selectedIndex = station.selectedIndex = 0;
selected = "";
render();
}
document.querySelector("#reset-filters").addEventListener("click",reset);
document.querySelector("#close-detail").addEventListener("click", () => dialog.close());
function onBackdrop(event) {
if (event.target !== dialog) return false;
const bounds = dialog.getBoundingClientRect();
return event.clientX < bounds.left || event.clientX >= bounds.right ||
event.clientY < bounds.top || event.clientY >= bounds.bottom;
}
let pressedOnBackdrop = false;
dialog.addEventListener("pointerdown", event => { pressedOnBackdrop = onBackdrop(event); });
dialog.addEventListener("click", event => {
if (pressedOnBackdrop && onBackdrop(event)) dialog.close();
pressedOnBackdrop = false;
});
reset();
return id => {
const entry = rows.find(row => row.card.id === id);
if (!entry) return;
if (!entries.contains(entry.button)) reset();
entry.button.focus({preventScroll:true});
entry.button.scrollIntoView({block:"center"});
showCard(entry.card);
};
}
function renderPage() {
hideTooltip();
const [code,section,anchor=""] = location.hash.slice(1).split("/");
const path = code + "/" + section;
const route = pages.has(path) ? path : "zh/index";
const wasSame = route === current;
const oldDialog = slot.querySelector("dialog[open]");
if (oldDialog) oldDialog.close();
if (!wasSame) {
current = route;
lang = route.split("/")[0];
document.documentElement.lang = lang === "en" ? "en" : "zh-CN";
document.title = titles[route];
slot.replaceChildren(pages.get(route).content.cloneNode(true));
openEntry = null;
byId.clear();
if (section === "spells") openEntry = mountArchive(guideData[lang]);
if (section === "combos") byId = new Map(guideData[lang].cards.map(card => [card.id,card]));
}
const other = lang === "zh" ? "en" : "zh";
const jump = pages.has(path) && /^[A-Za-z0-9_-]+$/.test(anchor) ? anchor : "";
const languageLink = slot.querySelector(".language-picker");
languageLink.setAttribute("href","#"+other+"/"+route.split("/")[1]+(jump ? "/"+jump : ""));
const focused = slot.querySelector(".is-target");
if (focused) focused.classList.remove("is-target");
if (openEntry && jump.startsWith("card-")) {
openEntry(jump.slice(5));
return;
}
const dest = jump ? document.getElementById(jump) : null;
if (dest && slot.contains(dest)) {
dest.classList.add("is-target");
if (jump === "main") {
dest.tabIndex = -1;
dest.focus({preventScroll:true});
}
dest.scrollIntoView({block:"start"});
} else if (location.hash || !wasSame) window.scrollTo(0,0);
}
slot.addEventListener("click",event => {
const a = event.target.closest("a[href]");
if (a && a.getAttribute("href") === location.hash && !event.ctrlKey && !event.metaKey) {
event.preventDefault();
renderPage();
}
});
window.addEventListener("hashchange",renderPage);
renderPage();
})();