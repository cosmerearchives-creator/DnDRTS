extends RefCounted
## Every attack the Character Creator can give a unit, by the id it exports.
## To add one, add a row. The shapes are carried out by _use() in sim.gd.
##
## Shapes: weapon  a normal weapon attack with extra dice
##         bolts   one or more shots, each rolled to hit ("sure" never misses)
##         curse   picks out one or more foes, who may save
##         blast   everyone around the target
##         burst   everyone around the caster
##         cone, line   from the caster towards the target
##         chain   jumps between foes
##         zone    stays on the ground and hurts whoever is inside each round
##         spirit  a summoned thing that strikes one foe near it each round
##
## Conditions: stun, sleep (ends when hurt), root, slow, hex (worse aim), weak (half damage),
##             fear (runs away), turn (fights for you), push, mark (easier to hit next)

const COLORS := {
	"force": Color("b48cff"), "fire": Color("ff7a24"), "cold": Color("7fd0ff"), "storm": Color("a8c8ff"), "acid": Color("b6e02c"),
	"poison": Color("7fc43a"), "death": Color("8f6bb0"), "holy": Color("ffd873"), "mind": Color("ff7ad0"), "wild": Color("7ea83c"), "steel": Color("d5d9e0"),
}
# Seconds between uses, by spell tier, unless a row says otherwise.
const EVERY := [2.0, 2.0, 2.5, 3.5, 4.0, 4.5, 5.0, 6.0, 7.0, 9.0]

# id: [name, tier, shape, dice, sides, colour, range, radius, condition, its seconds, extras]
# Extras: up = dice added per spell tier above its own (1), count / upcount = shots or targets, plus = flat damage,
#         none = a save avoids all damage, sure, each = every hit of the round, drain, follow, kill, falls, every, lasts
const ROWS := {
	"spell_magic_missile": ["Magic Missile", 1, "bolts", 1, 4, "force", 6.5, 0.0, "", 0.0, {"sure": true, "count": 3, "upcount": 1, "up": 0, "plus": 1}],
	"spell_sleep": ["Sleep", 1, "blast", 0, 0, "mind", 6.0, 2.0, "sleep", 8.0, {"every": 7.0}],
	"spell_burning_hands": ["Burning Hands", 1, "cone", 3, 6, "fire", 2.6, 0.0, "", 0.0, {}],
	"spell_thunderwave": ["Thunderwave", 1, "burst", 2, 8, "storm", 1.6, 2.0, "push", 1.0, {}],
	"spell_command": ["Command", 1, "curse", 0, 0, "holy", 5.5, 0.0, "stun", 2.0, {"upcount": 1, "every": 4.0}],
	"spell_guiding_bolt": ["Guiding Bolt", 1, "bolts", 4, 6, "holy", 6.5, 0.0, "mark", 0.0, {}],
	"spell_inflict_wounds": ["Inflict Wounds", 1, "bolts", 3, 10, "death", 1.3, 0.0, "", 0.0, {}],
	"spell_entangle": ["Entangle", 1, "zone", 0, 0, "wild", 6.0, 2.0, "root", 2.2, {"lasts": 6.0, "every": 8.0}],
	"spell_hunters_mark": ["Hunter's Mark", 1, "weapon", 1, 6, "wild", 0.0, 0.0, "", 0.0, {"each": true, "up": 0}],
	"spell_hellish_rebuke": ["Hellish Rebuke", 1, "curse", 2, 10, "fire", 5.5, 0.0, "", 0.0, {}],
	"spell_bane": ["Bane", 1, "curse", 0, 0, "death", 5.5, 0.0, "hex", 8.0, {"count": 3, "upcount": 1, "every": 6.0}],
	"rts_sunlit_strike": ["Sunlit Strike", 1, "weapon", 2, 8, "holy", 0.0, 0.0, "", 0.0, {}],
	"rts_briar_shot": ["Briar Shot", 1, "weapon", 1, 10, "wild", 0.0, 0.0, "root", 1.5, {}],

	"spell_hold_person": ["Hold Person", 2, "curse", 0, 0, "mind", 5.5, 0.0, "stun", 4.0, {"upcount": 1, "every": 6.0}],
	"spell_acid_arrow": ["Acid Arrow", 2, "bolts", 6, 4, "acid", 6.0, 0.0, "", 0.0, {}],
	"spell_branding_smite": ["Branding Smite", 2, "weapon", 2, 6, "holy", 0.0, 0.0, "mark", 0.0, {}],
	"spell_flame_blade": ["Flame Blade", 2, "bolts", 3, 6, "fire", 1.3, 0.0, "", 0.0, {"every": 2.0}],
	"spell_flaming_sphere": ["Flaming Sphere", 2, "zone", 2, 6, "fire", 6.0, 1.0, "", 0.0, {"lasts": 6.0, "every": 5.0}],
	"spell_heat_metal": ["Heat Metal", 2, "curse", 2, 8, "fire", 5.5, 0.0, "hex", 2.5, {}],
	"spell_moonbeam": ["Moonbeam", 2, "zone", 2, 10, "cold", 6.5, 0.9, "", 0.0, {"lasts": 6.0, "every": 5.0}],
	"spell_ray_of_enfeeblement": ["Ray of Enfeeblement", 2, "bolts", 0, 0, "death", 5.5, 0.0, "weak", 8.0, {"every": 5.0}],
	"spell_scorching_ray": ["Scorching Ray", 2, "bolts", 2, 6, "fire", 6.5, 0.0, "", 0.0, {"count": 3, "upcount": 1, "up": 0}],
	"spell_shatter": ["Shatter", 2, "blast", 3, 8, "storm", 5.5, 1.3, "", 0.0, {}],
	"spell_spike_growth": ["Spike Growth", 2, "zone", 2, 4, "wild", 6.5, 2.2, "slow", 2.2, {"lasts": 8.0, "every": 7.0}],
	"spell_spiritual_weapon": ["Spiritual Weapon", 2, "spirit", 1, 8, "holy", 5.5, 2.0, "", 0.0, {"plus": 3, "lasts": 10.0, "every": 5.0}],
	"spell_web": ["Web", 2, "zone", 0, 0, "steel", 5.5, 2.0, "root", 2.2, {"lasts": 8.0, "every": 9.0}],
	"rts_oathbound_blow": ["Oathbound Blow", 2, "weapon", 3, 8, "holy", 0.0, 0.0, "slow", 2.0, {}],
	"rts_piercing_volley": ["Piercing Volley", 2, "line", 3, 8, "steel", 7.0, 0.0, "", 0.0, {}],

	"spell_bestow_curse": ["Bestow Curse", 3, "curse", 1, 8, "death", 2.0, 0.0, "hex", 8.0, {"none": true, "every": 2.5}],
	"spell_call_lightning": ["Call Lightning", 3, "blast", 3, 10, "storm", 6.5, 1.0, "", 0.0, {"falls": "lightning", "every": 2.5}],
	"spell_conjure_animals": ["Conjure Animals", 3, "spirit", 2, 6, "wild", 5.5, 2.5, "", 0.0, {"plus": 3, "lasts": 12.0, "every": 5.0}],
	"spell_fear": ["Fear", 3, "cone", 0, 0, "mind", 4.0, 0.0, "fear", 4.0, {"every": 7.0}],
	"spell_fireball": ["Fireball", 3, "blast", 8, 6, "fire", 7.5, 2.0, "", 0.0, {"falls": "fireball", "every": 4.5}],
	"spell_lightning_bolt": ["Lightning Bolt", 3, "line", 8, 6, "storm", 7.0, 0.0, "", 0.0, {"every": 4.5}],
	"spell_spirit_guardians": ["Spirit Guardians", 3, "zone", 3, 8, "holy", 2.0, 2.0, "slow", 2.2, {"follow": true, "lasts": 8.0, "every": 8.0}],
	"spell_vampiric_touch": ["Vampiric Touch", 3, "bolts", 3, 6, "death", 1.3, 0.0, "", 0.0, {"drain": true, "every": 2.0}],
	"spell_wind_wall": ["Wind Wall", 3, "line", 3, 8, "steel", 6.0, 0.0, "push", 1.5, {}],
	"rts_judgment_strike": ["Judgment Strike", 3, "weapon", 4, 8, "holy", 0.0, 0.0, "stun", 1.0, {"every": 3.0}],
	"rts_blazing_lance": ["Blazing Lance", 3, "line", 4, 8, "fire", 3.0, 0.0, "", 0.0, {}],

	"spell_banishment": ["Banishment", 4, "curse", 0, 0, "force", 5.5, 0.0, "stun", 7.0, {"upcount": 1, "every": 7.0}],
	"spell_black_tentacles": ["Black Tentacles", 4, "zone", 3, 6, "death", 6.0, 1.7, "root", 2.2, {"lasts": 8.0, "every": 7.0}],
	"spell_blight": ["Blight", 4, "curse", 8, 8, "death", 4.5, 0.0, "", 0.0, {}],
	"spell_confusion": ["Confusion", 4, "blast", 0, 0, "mind", 6.0, 1.3, "turn", 4.0, {"every": 8.0}],
	"spell_conjure_woodland_beings": ["Conjure Woodland Beings", 4, "spirit", 3, 6, "wild", 5.5, 3.0, "", 0.0, {"plus": 3, "lasts": 12.0, "every": 5.0}],
	"spell_guardian_of_faith": ["Guardian of Faith", 4, "zone", 4, 8, "holy", 4.5, 1.5, "", 0.0, {"lasts": 8.0, "every": 7.0}],
	"spell_ice_storm": ["Ice Storm", 4, "blast", 6, 7, "cold", 7.5, 2.0, "slow", 3.0, {}],
	"spell_phantasmal_killer": ["Phantasmal Killer", 4, "curse", 6, 10, "mind", 6.5, 0.0, "fear", 3.0, {"none": true}],
	"spell_wall_of_fire": ["Wall of Fire", 4, "zone", 5, 8, "fire", 6.5, 1.5, "", 0.0, {"lasts": 6.0, "every": 7.0}],
	"rts_discordant_chorus": ["Discordant Chorus", 4, "burst", 5, 8, "mind", 3.0, 3.2, "hex", 3.0, {}],
	"rts_beacon_strike": ["Beacon Strike", 4, "weapon", 5, 8, "holy", 0.0, 1.6, "mark", 0.0, {"every": 3.0}],
	"rts_storm_arrow": ["Storm Arrow", 4, "weapon", 5, 8, "storm", 0.0, 1.6, "", 0.0, {"every": 3.0}],

	"spell_animate_objects": ["Animate Objects", 5, "spirit", 4, 6, "force", 6.5, 3.0, "", 0.0, {"plus": 4, "lasts": 12.0, "every": 5.0}],
	"spell_arcane_hand": ["Arcane Hand", 5, "spirit", 4, 8, "force", 6.5, 2.0, "root", 2.2, {"up": 2, "lasts": 10.0, "every": 6.0}],
	"spell_cloudkill": ["Cloudkill", 5, "zone", 5, 8, "poison", 6.5, 2.0, "", 0.0, {"lasts": 6.0, "every": 7.0}],
	"spell_cone_of_cold": ["Cone of Cold", 5, "cone", 8, 8, "cold", 5.0, 0.0, "", 0.0, {}],
	"spell_contagion": ["Contagion", 5, "bolts", 3, 10, "poison", 1.3, 0.0, "weak", 8.0, {"every": 2.5}],
	"spell_dominate_person": ["Dominate Person", 5, "curse", 0, 0, "mind", 5.5, 0.0, "turn", 12.0, {"every": 9.0}],
	"spell_flame_strike": ["Flame Strike", 5, "blast", 8, 6, "holy", 5.5, 1.3, "", 0.0, {"falls": "fireball"}],
	"spell_geas": ["Geas", 5, "curse", 5, 10, "mind", 5.5, 0.0, "stun", 3.0, {"none": true}],
	"spell_hold_monster": ["Hold Monster", 5, "curse", 0, 0, "mind", 6.0, 0.0, "stun", 6.0, {"upcount": 1, "every": 7.0}],
	"spell_insect_plague": ["Insect Plague", 5, "zone", 4, 10, "poison", 7.5, 2.0, "slow", 2.2, {"lasts": 8.0, "every": 8.0}],
	"rts_dawn_hammer": ["Dawn Hammer", 5, "weapon", 7, 8, "holy", 0.0, 2.0, "stun", 1.0, {"every": 3.5}],
	"rts_skyfall_volley": ["Skyfall Volley", 5, "blast", 8, 8, "steel", 7.5, 2.0, "", 0.0, {"falls": "arrows"}],
	"rts_thorn_barrage": ["Thorn Barrage", 5, "cone", 8, 8, "wild", 5.0, 0.0, "slow", 3.0, {}],
	"rts_void_lance": ["Void Lance", 5, "line", 8, 10, "death", 7.0, 0.0, "", 0.0, {}],

	"spell_blade_barrier": ["Blade Barrier", 6, "zone", 6, 10, "steel", 6.0, 1.8, "", 0.0, {"lasts": 6.0, "every": 8.0}],
	"spell_chain_lightning": ["Chain Lightning", 6, "chain", 10, 8, "storm", 7.5, 3.0, "", 0.0, {"up": 0, "count": 4, "upcount": 1}],
	"spell_circle_of_death": ["Circle of Death", 6, "blast", 8, 6, "death", 7.5, 3.5, "", 0.0, {"up": 2}],
	"spell_disintegrate": ["Disintegrate", 6, "curse", 10, 6, "acid", 5.5, 0.0, "", 0.0, {"plus": 40, "none": true, "up": 3}],
	"spell_eyebite": ["Eyebite", 6, "curse", 0, 0, "mind", 5.5, 0.0, "sleep", 12.0, {"count": 2, "every": 4.0}],
	"spell_harm": ["Harm", 6, "curse", 14, 6, "death", 5.5, 0.0, "", 0.0, {}],
	"spell_irresistible_dance": ["Irresistible Dance", 6, "curse", 0, 0, "mind", 4.5, 0.0, "stun", 9.0, {"every": 7.0}],
	"spell_sunbeam": ["Sunbeam", 6, "line", 6, 8, "holy", 7.0, 0.0, "hex", 3.0, {"every": 3.0}],
	"spell_wall_of_thorns": ["Wall of Thorns", 6, "zone", 7, 8, "wild", 6.5, 1.8, "slow", 2.2, {"lasts": 6.0, "every": 8.0}],

	"spell_arcane_sword": ["Arcane Sword", 7, "spirit", 3, 10, "force", 5.5, 2.5, "", 0.0, {"plus": 5, "lasts": 12.0, "every": 5.0}],
	"spell_delayed_blast_fireball": ["Delayed Blast Fireball", 7, "blast", 14, 6, "fire", 7.5, 2.2, "", 0.0, {"falls": "fireball"}],
	"spell_divine_word": ["Divine Word", 7, "burst", 5, 10, "holy", 4.0, 4.0, "stun", 3.0, {"kill": 30, "every": 7.0}],
	"spell_finger_of_death": ["Finger of Death", 7, "curse", 7, 8, "death", 5.5, 0.0, "", 0.0, {"plus": 30}],
	"spell_fire_storm": ["Fire Storm", 7, "blast", 7, 10, "fire", 7.5, 3.0, "", 0.0, {"falls": "fireball"}],
	"spell_forcecage": ["Forcecage", 7, "blast", 0, 0, "force", 6.0, 1.3, "stun", 9.0, {"every": 10.0}],
	"spell_prismatic_spray": ["Prismatic Spray", 7, "cone", 10, 6, "mind", 5.0, 0.0, "slow", 3.0, {}],
	"rts_thorn_cyclone": ["Thorn Cyclone", 7, "zone", 8, 8, "wild", 7.0, 2.2, "slow", 2.2, {"lasts": 6.0, "every": 8.0}],

	"spell_dominate_monster": ["Dominate Monster", 8, "curse", 0, 0, "mind", 5.5, 0.0, "turn", 25.0, {"every": 10.0}],
	"spell_earthquake": ["Earthquake", 8, "zone", 5, 6, "steel", 7.5, 4.0, "slow", 2.2, {"lasts": 8.0, "every": 9.0}],
	"spell_feeblemind": ["Feeblemind", 8, "curse", 4, 6, "mind", 7.0, 0.0, "weak", 20.0, {"every": 3.0}],
	"spell_incendiary_cloud": ["Incendiary Cloud", 8, "zone", 10, 8, "fire", 7.5, 2.0, "", 0.0, {"lasts": 6.0, "every": 9.0}],
	"spell_power_word_stun": ["Power Word Stun", 8, "curse", 0, 0, "mind", 5.5, 0.0, "stun", 8.0, {"sure": true, "every": 5.0}],
	"spell_sunburst": ["Sunburst", 8, "blast", 12, 6, "holy", 7.5, 3.5, "hex", 5.0, {}],
	"rts_sunlit_verdict": ["Sunlit Verdict", 8, "curse", 14, 10, "holy", 6.5, 0.0, "stun", 2.0, {}],

	"spell_meteor_swarm": ["Meteor Swarm", 9, "blast", 40, 6, "fire", 7.5, 3.5, "", 0.0, {"falls": "meteors", "every": 12.0}],
	"spell_power_word_kill": ["Power Word Kill", 9, "curse", 6, 12, "death", 5.5, 0.0, "", 0.0, {"kill": 100, "sure": true, "every": 6.0}],
	"spell_prismatic_wall": ["Prismatic Wall", 9, "zone", 14, 6, "mind", 5.5, 2.2, "slow", 2.2, {"lasts": 8.0, "every": 10.0}],
	"spell_storm_of_vengeance": ["Storm of Vengeance", 9, "zone", 10, 6, "storm", 7.5, 4.5, "slow", 2.2, {"lasts": 10.0, "every": 11.0}],
	"spell_true_polymorph": ["True Polymorph", 9, "curse", 0, 0, "force", 5.0, 0.0, "stun", 30.0, {"every": 5.0}],
	"spell_weird": ["Weird", 9, "blast", 10, 10, "mind", 6.5, 3.0, "fear", 4.0, {"none": true}],
	"rts_heavenfall": ["Heavenfall", 9, "blast", 24, 8, "holy", 7.5, 3.0, "", 0.0, {"falls": "meteors"}],
	"rts_radiant_tempest": ["Radiant Tempest", 9, "zone", 14, 8, "holy", 7.0, 3.0, "hex", 2.2, {"lasts": 6.0, "every": 10.0}],
	"rts_wrath_of_the_grove": ["Wrath of the Grove", 9, "zone", 14, 8, "wild", 7.0, 3.0, "root", 2.2, {"lasts": 6.0, "every": 10.0}],
}

# Techniques of the classes that fight without spells, in the same form, but the number after the name is the level that
# teaches it. The newest one is used whenever it is ready, with normal attacks in between. More extras: blows = added
# attacks, twice = twice the attacks, leap = jumps to the target first, look = how it is drawn, step = levels per added die.
const MARTIAL := {
	"rts_trip_attack": ["Trip Attack", 3, "weapon", 1, 8, "steel", 0.0, 0.0, "stun", 1.5, {"every": 6.0}],
	"rts_sweeping_attack": ["Sweeping Attack", 6, "cone", 3, 8, "steel", 1.7, 0.0, "", 0.0, {"look": "sweep", "every": 6.0}],
	"rts_action_surge": ["Action Surge", 10, "weapon", 1, 8, "holy", 0.0, 0.0, "", 0.0, {"each": true, "twice": true, "every": 8.0}],
	"rts_whirlwind": ["Whirlwind", 15, "burst", 9, 8, "steel", 1.8, 2.4, "slow", 2.0, {"look": "spin", "every": 6.0}],
	"rts_champions_onslaught": ["Champion's Onslaught", 20, "weapon", 4, 8, "holy", 4.5, 1.8, "stun", 1.5, {"each": true, "twice": true, "leap": true, "every": 8.0}],

	"rts_reckless_blow": ["Reckless Blow", 3, "weapon", 1, 12, "fire", 0.0, 0.0, "mark", 0.0, {"every": 5.0}],
	"rts_cleave": ["Cleave", 6, "cone", 3, 10, "steel", 1.8, 0.0, "", 0.0, {"look": "sweep", "every": 6.0}],
	"rts_ground_slam": ["Ground Slam", 10, "burst", 5, 10, "steel", 1.8, 2.4, "slow", 3.0, {"look": "slam", "every": 7.0}],
	"rts_leaping_slam": ["Leaping Slam", 15, "burst", 7, 12, "fire", 5.0, 2.4, "stun", 1.0, {"look": "slam", "leap": true, "every": 8.0}],
	"rts_world_breaker": ["World Breaker", 20, "burst", 11, 12, "fire", 5.5, 3.0, "stun", 1.0, {"look": "slam", "leap": true, "every": 9.0}],

	"rts_flurry_of_blows": ["Flurry of Blows", 3, "weapon", 0, 0, "holy", 0.0, 0.0, "", 0.0, {"blows": 1, "every": 5.0}],
	"rts_whirling_kick": ["Whirling Kick", 6, "burst", 4, 8, "wild", 1.4, 1.8, "slow", 2.0, {"look": "spin", "every": 6.0}],
	"rts_flying_kick": ["Flying Kick", 10, "weapon", 4, 10, "storm", 5.0, 0.0, "stun", 1.5, {"leap": true, "every": 6.0}],
	"rts_hundred_fists": ["Hundred Fists", 15, "weapon", 1, 10, "holy", 5.0, 0.0, "stun", 1.0, {"each": true, "blows": 6, "leap": true, "every": 6.0}],
	"rts_quivering_palm": ["Quivering Palm", 20, "weapon", 16, 10, "force", 5.5, 2.4, "stun", 2.0, {"kill": 100, "blows": 2, "leap": true, "every": 5.0}],

	"rts_crippling_strike": ["Crippling Strike", 3, "weapon", 1, 6, "death", 0.0, 0.0, "slow", 4.0, {"every": 5.0}],
	"rts_poisoned_edge": ["Poisoned Edge", 6, "weapon", 4, 6, "poison", 0.0, 0.0, "weak", 5.0, {"every": 6.0}],
	"rts_fan_of_knives": ["Fan of Knives", 10, "cone", 6, 6, "steel", 4.5, 0.0, "", 0.0, {"look": "knives", "every": 6.0}],
	"rts_shadow_strike": ["Shadow Strike", 15, "weapon", 12, 6, "death", 0.0, 0.0, "hex", 6.0, {"every": 5.0}],
	"rts_assassinate": ["Assassinate", 20, "weapon", 22, 6, "death", 0.0, 0.0, "stun", 1.5, {"kill": 120, "every": 6.0}],
}
const TEACHES := {
	"fighter": ["rts_trip_attack", "rts_sweeping_attack", "rts_action_surge", "rts_whirlwind", "rts_champions_onslaught"],
	"barbarian": ["rts_reckless_blow", "rts_cleave", "rts_ground_slam", "rts_leaping_slam", "rts_world_breaker"],
	"monk": ["rts_flurry_of_blows", "rts_whirling_kick", "rts_flying_kick", "rts_hundred_fists", "rts_quivering_palm"],
	"rogue": ["rts_crippling_strike", "rts_poisoned_edge", "rts_fan_of_knives", "rts_shadow_strike", "rts_assassinate"],
}

# What monsters can do, in the same form. sim.gd carries out raise_dead by itself.
const BEASTS := {
	"chain_lightning": ["Chain Lightning", 3, "chain", 3, 8, "storm", 6.0, 2.5, "", 0.0, {"count": 3, "every": 7.0}],
	"stomp": ["Stomp", 5, "burst", 3, 10, "cold", 2.0, 2.2, "push", 1.0, {"every": 9.0}],
	"death_wave": ["Circle of Death", 6, "blast", 8, 6, "death", 7.0, 2.6, "", 0.0, {"every": 8.0}],
	"raise_dead": ["Raise Dead", 6, "raise", 0, 0, "death", 9.0, 0.0, "", 0.0, {"every": 12.0}],
	"fire_breath": ["Fire Breath", 9, "cone", 18, 6, "fire", 5.5, 0.0, "", 0.0, {"every": 12.0}],
}

const WORDS := {"stun": "holds them still", "sleep": "puts them to sleep", "root": "roots them", "slow": "slows them", "hex": "spoils their aim",
	"weak": "halves their damage", "fear": "scares them off", "turn": "makes them fight for you", "push": "pushes them back", "mark": "makes them easier to hit"}


## Damage never varies: dice always count as their average, with halves rounded up.
static func average(dice: Array) -> int:
	return roundi(dice[0] * (dice[1] + 1) * 0.5) if dice[0] > 0 else 0


## The best spell tier someone of this class can cast.
static func slot(kind: String, level: int) -> int:
	match kind:
		"paladin", "ranger":
			return 0 if level < 2 else mini(5, 1 + floori((level - 1) / 4.0))
		"warlock":
			return mini(5, floori((level + 1) / 2.0))
	return mini(9, floori((level + 1) / 2.0))


## An attack as someone of this class and level uses it. Stronger slots add dice, shots or targets.
static func at(id: String, kind: String, level: int) -> Dictionary:
	return _read(id, ROWS[id], maxi(0, slot(kind, level) - ROWS[id][1]))


## The name of any attack a build can have.
static func title(id: String) -> String:
	return (ROWS[id] if ROWS.has(id) else MARTIAL[id])[0]


## The newest technique a class knows at this level, or nothing.
static func technique(kind: String, level: int) -> Dictionary:
	var now := {}
	for id in TEACHES.get(kind, []):
		if MARTIAL[id][1] <= level:
			now = martial(id, level)
	return now


## One die is added for every two levels past the one that taught it.
static func martial(id: String, level: int) -> Dictionary:
	var s := _read(id, MARTIAL[id], floori(maxi(0, level - MARTIAL[id][1]) / 2.0))
	s["martial"] = true
	return s


static func beast(id: String) -> Dictionary:
	return _read(id, BEASTS[id], 0)


static func _read(id: String, r: Array, above: int) -> Dictionary:
	var x: Dictionary = r[10]
	return {"id": id, "name": r[0], "tier": r[1], "shape": r[2], "dice": [r[3] + (above * x.get("up", 1) if r[3] > 0 else 0), r[4]], "col": r[5],
		"range": r[6], "r": r[7], "does": r[8], "secs": r[9], "count": x.get("count", 1) + above * x.get("upcount", 0),
		"plus": x.get("plus", 0), "none": x.has("none"), "sure": x.has("sure"), "each": x.has("each"), "drain": x.has("drain"),
		"follow": x.has("follow"), "kill": x.get("kill", 0), "falls": x.get("falls", ""), "every": x["every"] if x.has("every") else EVERY[r[1]], "lasts": x.get("lasts", 0.0),
		"blows": x.get("blows", 0), "twice": x.has("twice"), "leap": x.has("leap"), "look": x.get("look", ""), "martial": false}


static func describe(s: Dictionary) -> String:
	var text: String = s.name + ":"
	if s.martial:
		var parts: Array = []
		if s.leap:
			parts.append("leaps in")
		if s.twice:
			parts.append("twice the blows")
		if s.blows > 0:
			parts.append("%d more blow%s" % [s.blows, "s" if s.blows > 1 else ""])
		if s.dice[0] > 0:
			parts.append(("+" if s.shape == "weapon" else "") + "%d damage" % (average(s.dice) + s.plus) + (" to all around" if s.shape == "burst" else (" to all in front" if s.shape == "cone" else (" a hit" if s.each else ""))))
		if s.kill > 0:
			parts.append("kills below %d HP" % s.kill)
		if s.does != "":
			parts.append(WORDS[s.does])
		return text + " " + ", ".join(parts)
	if s.dice[0] > 0:
		text += " %s%s%d damage" % ["%d x " % s.count if s.count > 1 else "", "+" if s.shape == "weapon" else "", average(s.dice) + s.plus]
	if s.does != "":
		text += (", " if s.dice[0] > 0 else " ") + WORDS[s.does]
	return text
