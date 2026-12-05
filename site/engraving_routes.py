"""Localized descriptions for the runtime's engraving drop sources."""
from collections import defaultdict


# Only display labels live here. Card IDs, pool membership and rates are read
# from the same Lua table that drives drops in the game.
RESOURCE_ACTIONS = {
    "sapling": ("采收树苗或月岛树苗", "Harvest a Sapling or Lunar Sapling"),
    "grass": ("采收草丛", "Harvest a Grass Tuft"),
    "flower": ("采摘花朵", "Pick a Flower"),
    "waterplant": ("成功采收或刮取海草上的藤壶", "Harvest or shave Barnacles from a Sea Weed"),
    "bullkelp_plant": ("采收海带", "Harvest Bull Kelp"),
    "rock1": ("挖尽普通岩石（产硝石）", "Finish mining a Boulder that yields Nitre"),
    "rock2": ("挖尽金矿岩石", "Finish mining a Gold Vein"),
    "rock_flintless": ("挖尽圆形岩石（不产燧石）", "Finish mining a round Boulder that yields no Flint"),
    "marbleshrub": ("挖尽大理石灌木", "Finish mining a Marble Shrub"),
    "rock_moon_glass": ("挖尽月亮玻璃岩或月亮蘑菇林的月亮玻璃矿", "Finish mining a Moon Glass Rock or a Lunar Grotto glass formation"),
    "moonbase": ("在月亮石成功将唤星法杖转化为唤月法杖", "Use the Moon Stone to successfully convert a Star Caller’s Staff into a Moon Caller’s Staff"),
}

CREATURES = {
    "cave_vent_mite": ("地热螨", "Geothermite"),
    "minotaur": ("远古守护者", "Ancient Guardian"),
    "dragonfly": ("龙蝇", "Dragonfly"),
    "shadowthrall_hands": ("墨荒", "Ink Blight"),
    "shadowthrall_horns": ("墨荒", "Ink Blight"),
    "shadowthrall_wings": ("墨荒", "Ink Blight"),
    "shadowthrall_mouth": ("墨荒", "Ink Blight"),
    "lunarthrall_plant": ("致命亮茄", "Deadly Brightshade"),
    "alterguardian_phase4_lunarrift": ("天体后裔", "Celestial Scion"),
    "spider": ("蜘蛛", "Spider"),
    "spider_water": ("海黾", "Sea Strider"),
    "beefalo": ("皮弗娄牛", "Beefalo"),
    "spat": ("钢羊", "Ewecus"),
    "lightninggoat": ("未充电的伏特羊", "Uncharged Volt Goat"),
    "lightninggoat_charged": ("已充电的伏特羊", "Charged Volt Goat"),
    "rocky_acid": ("酸性石虾", "Acidic Rock Lobster"),
    "pigman": ("猪人", "Pig Man"),
    "leif": ("树精守卫", "Treeguard"),
    "leif_sparse": ("树精守卫", "Treeguard"),
    "catcoon": ("浣猫", "Catcoon"),
    "merm_lunar": ("月亮鱼人", "Lunar Merm"),
    "mermguard_lunar": ("月亮鱼人守卫", "Lunar Merm Guard"),
    "crawlinghorror": ("爬行恐惧", "Crawling Horror"),
    "terrorbeak": ("恐怖尖喙", "Terrorbeak"),
    "gnarwail": ("一角鲸", "Gnarwail"),
    "firehound": ("火焰猎犬", "Fire Hound"),
    "icehound": ("冰猎犬", "Ice Hound"),
    "moose": ("麋鹿鹅", "Moose/Goose"),
    "mossling": ("麋鹿鹅幼崽", "Mosling"),
    "knight_yoth": ("镀金骑士", "Gilded Knight"),
    "twins": ("双子魔眼", "Twins of Terror"),
    "daywalker2": ("拾荒疯猪", "Scrappy Werepig"),
}


def engraving_routes(config, language):
    """Index the new loose-card acquisition routes by card ID."""
    english = language == "en"
    locale = int(english)
    routes = defaultdict(list)
    for source, row in sorted(config.resources.items()):
        action = RESOURCE_ACTIONS[source][locale]
        pool = list(row.cards.values())
        rate = f"{100 * config.resource_rates[row.kind]:.3g}%"
        if english:
            outcome = ("chance to drop this card" if len(pool) == 1 else
                       "chance to draw one card from this source’s weighted pool, which includes this card")
            hint = f"Engraving drop · {action}. At the default multiplier, {rate} {outcome}."
        else:
            outcome = "掉落本卡" if len(pool) == 1 else "从该来源的卡池中按权重抽一张（含本卡）"
            hint = f"刻印掉落 · {action}。默认掉率倍率下有 {rate} 概率{outcome}。"
        for card_id in pool:
            routes[card_id].append(hint)

    for index in range(1, len(config.creatures) + 1):
        row = config.creatures[index]
        names = dict.fromkeys(CREATURES[prefab][locale] for prefab in row.prefabs.split())
        if english:
            hint = ("Engraving creature drop · " + ", ".join(names)
                    + ". This card is part of the creature’s weighted loose-card pool.")
        else:
            hint = "刻印生物掉落 · " + "、".join(names) + "的散卡池包含本卡，按权重抽取。"
        for card_id in row.cards.values():
            routes[card_id].append(hint)
    return routes
