extends RefCounted
## Every attack the Character Creator can give a unit, by the id it exports.
## To add one, add a row. The shapes are carried out by _use() in sim.gd.
##
## Shapes: weapon  a normal weapon attack with extra dice
##         bolts   one or more shots, "sure" ones get past any resistance
##         curse   picks out one or more foes
##         blast   everyone around the target
##         burst   everyone around the caster
##         cone, line   from the caster towards the target
##         chain   jumps between foes
##         zone    stays on the ground and hurts whoever is inside each round
##         spirit  a summoned thing that strikes one foe near it each round
##
## Conditions: stun, sleep (ends when hurt), root, slow, hex (a quarter less damage), weak (half damage),
##             fear (runs away), turn (fights for you), push, mark (the next blow does more)

const COLORS := {
	"force": Color("b48cff"), "fire": Color("ff7a24"), "cold": Color("7fd0ff"), "storm": Color("a8c8ff"), "acid": Color("b6e02c"),
	"poison": Color("7fc43a"), "death": Color("8f6bb0"), "holy": Color("ffd873"), "mind": Color("ff7ad0"), "wild": Color("7ea83c"), "steel": Color("d5d9e0"),
}
# Seconds between uses, by spell tier, unless a row says otherwise.
const EVERY := [2.0, 2.0, 2.5, 3.5, 4.0, 4.5, 5.0, 6.0, 7.0, 9.0]

# id: [name, tier, shape, damage, more, colour, range, radius, condition, its seconds, extras]
# more = damage added per spell tier above its own. Extras: count / upcount = shots or targets,
#         sure = no resistance or tenacity helps, each = every hit of the round, drain, follow, kill, falls, every, lasts
const ROWS := {
	"spell_magic_missile": ["Seeking Motes", 1, "bolts", 4, 0, "force", 6.5, 0.0, "", 0.0, {"sure": true, "count": 3, "upcount": 1}],
	"spell_sleep": ["Slumber Mist", 1, "blast", 0, 0, "mind", 6.0, 2.0, "sleep", 8.0, {"every": 7.0}],
	"spell_burning_hands": ["Fan of Flame", 1, "cone", 11, 4, "fire", 2.6, 0.0, "", 0.0, {}],
	"spell_thunderwave": ["Shockburst", 1, "burst", 9, 5, "storm", 1.6, 2.0, "push", 1.0, {}],
	"spell_command": ["Kneel", 1, "curse", 0, 0, "holy", 5.5, 0.0, "stun", 2.0, {"upcount": 1, "every": 4.0}],
	"spell_guiding_bolt": ["Beacon Bolt", 1, "bolts", 15, 4, "holy", 6.5, 0.0, "mark", 0.0, {}],
	"spell_inflict_wounds": ["Withering Grip", 1, "bolts", 15, 6, "death", 1.3, 0.0, "", 0.0, {}],
	"spell_entangle": ["Snaring Roots", 1, "zone", 0, 0, "wild", 6.0, 2.0, "root", 2.2, {"lasts": 6.0, "every": 8.0}],
	"spell_hunters_mark": ["Marked Prey", 1, "weapon", 4, 0, "wild", 0.0, 0.0, "", 0.0, {"each": true}],
	"spell_hellish_rebuke": ["Infernal Reprisal", 1, "curse", 11, 6, "fire", 5.5, 0.0, "", 0.0, {}],
	"spell_bane": ["Ill Fortune", 1, "curse", 0, 0, "death", 5.5, 0.0, "hex", 8.0, {"count": 3, "upcount": 1, "every": 6.0}],
	"rts_sunlit_strike": ["Sunlit Strike", 1, "weapon", 9, 5, "holy", 0.0, 0.0, "", 0.0, {}],
	"rts_briar_shot": ["Briar Shot", 1, "weapon", 6, 6, "wild", 0.0, 0.0, "root", 1.5, {}],

	"spell_hold_person": ["Iron Stillness", 2, "curse", 0, 0, "mind", 5.5, 0.0, "stun", 4.0, {"upcount": 1, "every": 6.0}],
	"spell_acid_arrow": ["Caustic Shard", 2, "bolts", 15, 3, "acid", 6.0, 0.0, "", 0.0, {}],
	"spell_branding_smite": ["Searing Brand", 2, "weapon", 7, 4, "holy", 0.0, 0.0, "mark", 0.0, {}],
	"spell_flame_blade": ["Cinder Edge", 2, "bolts", 11, 4, "fire", 1.3, 0.0, "", 0.0, {"every": 2.0}],
	"spell_flaming_sphere": ["Rolling Pyre", 2, "zone", 7, 4, "fire", 6.0, 1.0, "", 0.0, {"lasts": 6.0, "every": 5.0}],
	"spell_heat_metal": ["Molten Grip", 2, "curse", 9, 5, "fire", 5.5, 0.0, "hex", 2.5, {}],
	"spell_moonbeam": ["Pale Moonfall", 2, "zone", 11, 6, "cold", 6.5, 0.9, "", 0.0, {"lasts": 6.0, "every": 5.0}],
	"spell_ray_of_enfeeblement": ["Sapping Ray", 2, "bolts", 0, 0, "death", 5.5, 0.0, "weak", 8.0, {"every": 5.0}],
	"spell_scorching_ray": ["Ember Volley", 2, "bolts", 7, 0, "fire", 6.5, 0.0, "", 0.0, {"count": 3, "upcount": 1}],
	"spell_shatter": ["Breaking Note", 2, "blast", 15, 5, "storm", 5.5, 1.3, "", 0.0, {}],
	"spell_spike_growth": ["Bramble Field", 2, "zone", 5, 3, "wild", 6.5, 2.2, "slow", 2.2, {"lasts": 8.0, "every": 7.0}],
	"spell_spiritual_weapon": ["Phantom Blade", 2, "spirit", 8, 5, "holy", 5.5, 2.0, "", 0.0, {"lasts": 10.0, "every": 5.0}],
	"spell_web": ["Silken Trap", 2, "zone", 0, 0, "steel", 5.5, 2.0, "root", 2.2, {"lasts": 8.0, "every": 9.0}],
	"rts_oathbound_blow": ["Oathbound Blow", 2, "weapon", 15, 5, "holy", 0.0, 0.0, "slow", 2.0, {}],
	"rts_piercing_volley": ["Piercing Volley", 2, "line", 15, 5, "steel", 7.0, 0.0, "", 0.0, {}],

	"spell_bestow_curse": ["Black Omen", 3, "curse", 5, 5, "death", 2.0, 0.0, "hex", 8.0, {"every": 2.5}],
	"spell_call_lightning": ["Skybrand", 3, "blast", 15, 6, "storm", 6.5, 1.0, "", 0.0, {"falls": "lightning", "every": 2.5}],
	"spell_conjure_animals": ["Ghost Pack", 3, "spirit", 10, 4, "wild", 5.5, 2.5, "", 0.0, {"lasts": 12.0, "every": 5.0}],
	"spell_fear": ["Dread Howl", 3, "cone", 0, 0, "mind", 4.0, 0.0, "fear", 4.0, {"every": 7.0}],
	"spell_fireball": ["Cinderburst", 3, "blast", 30, 4, "fire", 7.5, 2.0, "", 0.0, {"falls": "fireball", "every": 4.5}],
	"spell_lightning_bolt": ["Storm Lance", 3, "line", 30, 4, "storm", 7.0, 0.0, "", 0.0, {"every": 4.5}],
	"spell_spirit_guardians": ["Circling Spirits", 3, "zone", 15, 5, "holy", 2.0, 2.0, "slow", 2.2, {"follow": true, "lasts": 8.0, "every": 8.0}],
	"spell_vampiric_touch": ["Blood Siphon", 3, "bolts", 11, 4, "death", 1.3, 0.0, "", 0.0, {"drain": true, "every": 2.0}],
	"spell_wind_wall": ["Cutting Gale", 3, "line", 15, 5, "steel", 6.0, 0.0, "push", 1.5, {}],
	"rts_judgment_strike": ["Judgment Strike", 3, "weapon", 20, 5, "holy", 0.0, 0.0, "stun", 1.0, {"every": 3.0}],
	"rts_blazing_lance": ["Blazing Lance", 3, "line", 20, 5, "fire", 3.0, 0.0, "", 0.0, {}],

	"spell_banishment": ["Cast Out", 4, "curse", 0, 0, "force", 5.5, 0.0, "stun", 7.0, {"upcount": 1, "every": 7.0}],
	"spell_black_tentacles": ["Grasping Dark", 4, "zone", 11, 4, "death", 6.0, 1.7, "root", 2.2, {"lasts": 8.0, "every": 7.0}],
	"spell_blight": ["Wither", 4, "curse", 35, 5, "death", 4.5, 0.0, "", 0.0, {}],
	"spell_confusion": ["Addled Minds", 4, "blast", 0, 0, "mind", 6.0, 1.3, "turn", 4.0, {"every": 8.0}],
	"spell_conjure_woodland_beings": ["Grove Wardens", 4, "spirit", 15, 4, "wild", 5.5, 3.0, "", 0.0, {"lasts": 12.0, "every": 5.0}],
	"spell_guardian_of_faith": ["Silent Sentinel", 4, "zone", 20, 5, "holy", 4.5, 1.5, "", 0.0, {"lasts": 8.0, "every": 7.0}],
	"spell_ice_storm": ["Hailfall", 4, "blast", 25, 4, "cold", 7.5, 2.0, "slow", 3.0, {}],
	"spell_phantasmal_killer": ["Waking Nightmare", 4, "curse", 35, 6, "mind", 6.5, 0.0, "fear", 3.0, {}],
	"spell_wall_of_fire": ["Burning Ring", 4, "zone", 25, 5, "fire", 6.5, 1.5, "", 0.0, {"lasts": 6.0, "every": 7.0}],
	"rts_discordant_chorus": ["Discordant Chorus", 4, "burst", 25, 5, "mind", 3.0, 3.2, "hex", 3.0, {}],
	"rts_beacon_strike": ["Beacon Strike", 4, "weapon", 25, 5, "holy", 0.0, 1.6, "mark", 0.0, {"every": 3.0}],
	"rts_storm_arrow": ["Storm Arrow", 4, "weapon", 25, 5, "storm", 0.0, 1.6, "", 0.0, {"every": 3.0}],

	"spell_animate_objects": ["Flying Armory", 5, "spirit", 20, 4, "force", 6.5, 3.0, "", 0.0, {"lasts": 12.0, "every": 5.0}],
	"spell_arcane_hand": ["Giant's Grasp", 5, "spirit", 20, 9, "force", 6.5, 2.0, "root", 2.2, {"lasts": 10.0, "every": 6.0}],
	"spell_cloudkill": ["Death Fog", 5, "zone", 25, 5, "poison", 6.5, 2.0, "", 0.0, {"lasts": 6.0, "every": 7.0}],
	"spell_cone_of_cold": ["Winter's Breath", 5, "cone", 35, 5, "cold", 5.0, 0.0, "", 0.0, {}],
	"spell_contagion": ["Plague Touch", 5, "bolts", 15, 6, "poison", 1.3, 0.0, "weak", 8.0, {"every": 2.5}],
	"spell_dominate_person": ["Puppet Strings", 5, "curse", 0, 0, "mind", 5.5, 0.0, "turn", 12.0, {"every": 9.0}],
	"spell_flame_strike": ["Pillar of Dawn", 5, "blast", 30, 4, "holy", 5.5, 1.3, "", 0.0, {"falls": "fireball"}],
	"spell_geas": ["Binding Oath", 5, "curse", 30, 6, "mind", 5.5, 0.0, "stun", 3.0, {}],
	"spell_hold_monster": ["Stone Shackles", 5, "curse", 0, 0, "mind", 6.0, 0.0, "stun", 6.0, {"upcount": 1, "every": 7.0}],
	"spell_insect_plague": ["Devouring Swarm", 5, "zone", 20, 6, "poison", 7.5, 2.0, "slow", 2.2, {"lasts": 8.0, "every": 8.0}],
	"rts_dawn_hammer": ["Dawn Hammer", 5, "weapon", 30, 5, "holy", 0.0, 2.0, "stun", 1.0, {"every": 3.5}],
	"rts_skyfall_volley": ["Skyfall Volley", 5, "blast", 35, 5, "steel", 7.5, 2.0, "", 0.0, {"falls": "arrows"}],
	"rts_thorn_barrage": ["Thorn Barrage", 5, "cone", 35, 5, "wild", 5.0, 0.0, "slow", 3.0, {}],
	"rts_void_lance": ["Void Lance", 5, "line", 45, 6, "death", 7.0, 0.0, "", 0.0, {}],

	"spell_blade_barrier": ["Storm of Blades", 6, "zone", 35, 6, "steel", 6.0, 1.8, "", 0.0, {"lasts": 6.0, "every": 8.0}],
	"spell_chain_lightning": ["Leaping Arc", 6, "chain", 45, 0, "storm", 7.5, 3.0, "", 0.0, {"count": 4, "upcount": 1}],
	"spell_circle_of_death": ["Grave Tide", 6, "blast", 30, 7, "death", 7.5, 3.5, "", 0.0, {}],
	"spell_disintegrate": ["Unmaking Ray", 6, "curse", 75, 11, "acid", 5.5, 0.0, "", 0.0, {}],
	"spell_eyebite": ["Heavy Gaze", 6, "curse", 0, 0, "mind", 5.5, 0.0, "sleep", 12.0, {"count": 2, "every": 4.0}],
	"spell_harm": ["Ruin", 6, "curse", 50, 4, "death", 5.5, 0.0, "", 0.0, {}],
	"spell_irresistible_dance": ["Maddening Dance", 6, "curse", 0, 0, "mind", 4.5, 0.0, "stun", 9.0, {"every": 7.0}],
	"spell_sunbeam": ["Lance of Noon", 6, "line", 25, 5, "holy", 7.0, 0.0, "hex", 3.0, {"every": 3.0}],
	"spell_wall_of_thorns": ["Thorn Hedge", 6, "zone", 30, 5, "wild", 6.5, 1.8, "slow", 2.2, {"lasts": 6.0, "every": 8.0}],

	"spell_arcane_sword": ["Dancing Blade", 7, "spirit", 20, 6, "force", 5.5, 2.5, "", 0.0, {"lasts": 12.0, "every": 5.0}],
	"spell_delayed_blast_fireball": ["Great Cinderburst", 7, "blast", 50, 4, "fire", 7.5, 2.2, "", 0.0, {"falls": "fireball"}],
	"spell_divine_word": ["Word of Judgment", 7, "burst", 30, 6, "holy", 4.0, 4.0, "stun", 3.0, {"kill": 30, "every": 7.0}],
	"spell_finger_of_death": ["Reaper's Call", 7, "curse", 60, 5, "death", 5.5, 0.0, "", 0.0, {}],
	"spell_fire_storm": ["Rain of Embers", 7, "blast", 40, 6, "fire", 7.5, 3.0, "", 0.0, {"falls": "fireball"}],
	"spell_forcecage": ["Glass Prison", 7, "blast", 0, 0, "force", 6.0, 1.3, "stun", 9.0, {"every": 10.0}],
	"spell_prismatic_spray": ["Rainbow Burst", 7, "cone", 35, 4, "mind", 5.0, 0.0, "slow", 3.0, {}],
	"rts_thorn_cyclone": ["Thorn Cyclone", 7, "zone", 35, 5, "wild", 7.0, 2.2, "slow", 2.2, {"lasts": 6.0, "every": 8.0}],

	"spell_dominate_monster": ["Crown of Thralls", 8, "curse", 0, 0, "mind", 5.5, 0.0, "turn", 25.0, {"every": 10.0}],
	"spell_earthquake": ["Riven Earth", 8, "zone", 20, 4, "steel", 7.5, 4.0, "slow", 2.2, {"lasts": 8.0, "every": 9.0}],
	"spell_feeblemind": ["Hollow Mind", 8, "curse", 15, 4, "mind", 7.0, 0.0, "weak", 20.0, {"every": 3.0}],
	"spell_incendiary_cloud": ["Furnace Cloud", 8, "zone", 45, 5, "fire", 7.5, 2.0, "", 0.0, {"lasts": 6.0, "every": 9.0}],
	"spell_power_word_stun": ["Word of Silence", 8, "curse", 0, 0, "mind", 5.5, 0.0, "stun", 8.0, {"sure": true, "every": 5.0}],
	"spell_sunburst": ["Blinding Dawn", 8, "blast", 40, 4, "holy", 7.5, 3.5, "hex", 5.0, {}],
	"rts_sunlit_verdict": ["Sunlit Verdict", 8, "curse", 75, 6, "holy", 6.5, 0.0, "stun", 2.0, {}],

	"spell_meteor_swarm": ["Falling Stars", 9, "blast", 140, 4, "fire", 7.5, 3.5, "", 0.0, {"falls": "meteors", "every": 12.0}],
	"spell_power_word_kill": ["Word of Endings", 9, "curse", 40, 7, "death", 5.5, 0.0, "", 0.0, {"kill": 100, "sure": true, "every": 6.0}],
	"spell_prismatic_wall": ["Rainbow Veil", 9, "zone", 50, 4, "mind", 5.5, 2.2, "slow", 2.2, {"lasts": 8.0, "every": 10.0}],
	"spell_storm_of_vengeance": ["Wrathful Sky", 9, "zone", 35, 4, "storm", 7.5, 4.5, "slow", 2.2, {"lasts": 10.0, "every": 11.0}],
	"spell_true_polymorph": ["Harmless Shape", 9, "curse", 0, 0, "force", 5.0, 0.0, "stun", 30.0, {"every": 5.0}],
	"spell_weird": ["Shared Nightmare", 9, "blast", 55, 6, "mind", 6.5, 3.0, "fear", 4.0, {}],
	"rts_heavenfall": ["Heavenfall", 9, "blast", 110, 5, "holy", 7.5, 3.0, "", 0.0, {"falls": "meteors"}],
	"rts_radiant_tempest": ["Radiant Tempest", 9, "zone", 65, 5, "holy", 7.0, 3.0, "hex", 2.2, {"lasts": 6.0, "every": 10.0}],
	"rts_wrath_of_the_grove": ["Wrath of the Grove", 9, "zone", 65, 5, "wild", 7.0, 3.0, "root", 2.2, {"lasts": 6.0, "every": 10.0}],
}

# Techniques of the classes that fight without spells, in the same form, but the number after the name is the level that
# teaches it. The newest one is used whenever it is ready, with normal attacks in between. More extras: blows = added
# attacks, twice = twice the attacks, leap = jumps to the target first, look = how it is drawn, more = damage added every two levels.
const MARTIAL := {
	"rts_trip_attack": ["Leg Sweep", 3, "weapon", 5, 5, "steel", 0.0, 0.0, "stun", 1.5, {"every": 6.0}],
	"rts_sweeping_attack": ["Wide Arc", 6, "cone", 15, 5, "steel", 1.7, 0.0, "", 0.0, {"look": "sweep", "every": 6.0}],
	"rts_action_surge": ["Battle Rush", 10, "weapon", 5, 5, "holy", 0.0, 0.0, "", 0.0, {"each": true, "twice": true, "every": 8.0}],
	"rts_whirlwind": ["Steel Tempest", 15, "burst", 40, 5, "steel", 1.8, 2.4, "slow", 2.0, {"look": "spin", "every": 6.0}],
	"rts_champions_onslaught": ["Champion's Onslaught", 20, "weapon", 20, 5, "holy", 4.5, 1.8, "stun", 1.5, {"each": true, "twice": true, "leap": true, "every": 8.0}],

	"rts_reckless_blow": ["Wild Swing", 3, "weapon", 7, 7, "fire", 0.0, 0.0, "mark", 0.0, {"every": 5.0}],
	"rts_cleave": ["Hew", 6, "cone", 15, 6, "steel", 1.8, 0.0, "", 0.0, {"look": "sweep", "every": 6.0}],
	"rts_ground_slam": ["Ground Slam", 10, "burst", 30, 6, "steel", 1.8, 2.4, "slow", 3.0, {"look": "slam", "every": 7.0}],
	"rts_leaping_slam": ["Leaping Slam", 15, "burst", 45, 7, "fire", 5.0, 2.4, "stun", 1.0, {"look": "slam", "leap": true, "every": 8.0}],
	"rts_world_breaker": ["World Breaker", 20, "burst", 70, 7, "fire", 5.5, 3.0, "stun", 1.0, {"look": "slam", "leap": true, "every": 9.0}],

	"rts_flurry_of_blows": ["Rapid Fists", 3, "weapon", 0, 0, "holy", 0.0, 0.0, "", 0.0, {"blows": 1, "every": 5.0}],
	"rts_whirling_kick": ["Whirling Kick", 6, "burst", 20, 5, "wild", 1.4, 1.8, "slow", 2.0, {"look": "spin", "every": 6.0}],
	"rts_flying_kick": ["Flying Kick", 10, "weapon", 20, 6, "storm", 5.0, 0.0, "stun", 1.5, {"leap": true, "every": 6.0}],
	"rts_hundred_fists": ["Hundred Fists", 15, "weapon", 6, 6, "holy", 5.0, 0.0, "stun", 1.0, {"each": true, "blows": 6, "leap": true, "every": 6.0}],
	"rts_quivering_palm": ["Heartstopper", 20, "weapon", 90, 6, "force", 5.5, 2.4, "stun", 2.0, {"kill": 100, "blows": 2, "leap": true, "every": 5.0}],

	"rts_crippling_strike": ["Crippling Strike", 3, "weapon", 4, 4, "death", 0.0, 0.0, "slow", 4.0, {"every": 5.0}],
	"rts_poisoned_edge": ["Venomed Edge", 6, "weapon", 15, 4, "poison", 0.0, 0.0, "weak", 5.0, {"every": 6.0}],
	"rts_fan_of_knives": ["Spray of Knives", 10, "cone", 20, 4, "steel", 4.5, 0.0, "", 0.0, {"look": "knives", "every": 6.0}],
	"rts_shadow_strike": ["Shadow Strike", 15, "weapon", 40, 4, "death", 0.0, 0.0, "hex", 6.0, {"every": 5.0}],
	"rts_assassinate": ["Killing Stroke", 20, "weapon", 75, 4, "death", 0.0, 0.0, "stun", 1.5, {"kill": 120, "every": 6.0}],
}
const TEACHES := {
	"fighter": ["rts_trip_attack", "rts_sweeping_attack", "rts_action_surge", "rts_whirlwind", "rts_champions_onslaught"],
	"barbarian": ["rts_reckless_blow", "rts_cleave", "rts_ground_slam", "rts_leaping_slam", "rts_world_breaker"],
	"monk": ["rts_flurry_of_blows", "rts_whirling_kick", "rts_flying_kick", "rts_hundred_fists", "rts_quivering_palm"],
	"rogue": ["rts_crippling_strike", "rts_poisoned_edge", "rts_fan_of_knives", "rts_shadow_strike", "rts_assassinate"],
}

# What monsters can do, in the same form. sim.gd carries out raise_dead by itself.
const BEASTS := {
	"chain_lightning": ["Leaping Arc", 3, "chain", 15, 5, "storm", 6.0, 2.5, "", 0.0, {"count": 3, "every": 7.0}],
	"stomp": ["Stomp", 5, "burst", 15, 6, "cold", 2.0, 2.2, "push", 1.0, {"every": 9.0}],
	"fire_stomp": ["Burning Stomp", 5, "burst", 26, 6, "fire", 2.2, 2.8, "", 0.0, {"every": 7.0}],
	"fire_storm_stomp": ["Wrath of the Burning God", 7, "burst", 45, 6, "fire", 2.8, 3.8, "", 0.0, {"every": 6.0}],
	"death_wave": ["Grave Tide", 6, "blast", 30, 4, "death", 7.0, 2.6, "", 0.0, {"every": 8.0}],
	"raise_dead": ["Call the Fallen", 6, "raise", 0, 0, "death", 9.0, 0.0, "", 0.0, {"every": 12.0}],
	"fire_breath": ["Fire Breath", 9, "cone", 65, 4, "fire", 5.5, 0.0, "", 0.0, {"every": 12.0}],
}

# What the unit builder says about each one.
const TEXT := {
	"spell_magic_missile": "Glowing motes that slip past any protection.",
	"spell_sleep": "A drowsy haze. Whoever breathes it drops until something wakes them.",
	"spell_burning_hands": "A short sweep of fire for anyone who gets too close.",
	"spell_thunderwave": "A blast of pressure that throws back everyone around the caster.",
	"spell_command": "One word, spoken so that the body obeys before the mind can object.",
	"spell_guiding_bolt": "A lance of light that leaves its target glowing for the next attacker.",
	"spell_inflict_wounds": "A touch that ages flesh by years in a moment.",
	"spell_entangle": "Roots burst from the soil and hold whoever stands there.",
	"spell_hunters_mark": "The hunter studies one foe, and every arrow finds the weak spot.",
	"spell_hellish_rebuke": "Dark fire answers an insult.",
	"spell_bane": "A muttered jinx that makes hands slip and blades turn.",
	"rts_sunlit_strike": "A weapon blow with a flash of morning behind it.",
	"rts_briar_shot": "The arrow sprouts thorny vines where it lands.",
	"spell_hold_person": "Muscles lock as if cast in iron.",
	"spell_acid_arrow": "A splinter of green glass that eats through armor.",
	"spell_branding_smite": "A glowing seal is burned into the foe for all to see.",
	"spell_flame_blade": "A curved blade of live coals, swung by hand.",
	"spell_flaming_sphere": "A ball of fire that settles in one spot and keeps burning.",
	"spell_heat_metal": "Armor and weapons glow red in their owner's hands.",
	"spell_moonbeam": "A cold column of moonlight that burns what it touches.",
	"spell_ray_of_enfeeblement": "A gray thread that drains the strength from an arm.",
	"spell_scorching_ray": "A handful of burning streaks, each free to pick a target.",
	"spell_shatter": "One pure, terrible note that cracks stone and bone.",
	"spell_spike_growth": "The ground turns to hidden thorns that slow and cut.",
	"spell_spiritual_weapon": "A ghostly weapon that fights on without a hand to hold it.",
	"spell_web": "Thick strands drop from nowhere and stick fast.",
	"rts_oathbound_blow": "A sworn promise given weight. The foe staggers under it.",
	"rts_piercing_volley": "Arrows driven hard enough to pass through a whole line.",
	"spell_bestow_curse": "A mark of bad luck that aches and saps the arm.",
	"spell_call_lightning": "The caster points, and the clouds strike there.",
	"spell_conjure_animals": "Spectral wolves that harry one foe after another.",
	"spell_fear": "A cry that empties the mind of everything except running.",
	"spell_fireball": "A small spark, a short silence, then a roar of flame.",
	"spell_lightning_bolt": "A straight stroke of lightning through everyone in its way.",
	"spell_spirit_guardians": "Bright shapes orbit the caster and strike whoever comes near.",
	"spell_vampiric_touch": "Steals life by touch and gives it to the caster.",
	"spell_wind_wall": "A blade of wind that slices a path and shoves foes aside.",
	"rts_judgment_strike": "A verdict delivered by weapon. The guilty stand stunned.",
	"rts_blazing_lance": "A spear of fire thrust through the front rank.",
	"spell_banishment": "The foe is pushed outside the world for a while.",
	"spell_black_tentacles": "Shadows rise from the floor, seize and squeeze.",
	"spell_blight": "Draws all the water out of a living thing at once.",
	"spell_confusion": "Friend and foe trade places in their heads.",
	"spell_conjure_woodland_beings": "Old keepers of the forest step out to defend it.",
	"spell_guardian_of_faith": "A tall figure of light that guards one place and forgives nothing.",
	"spell_ice_storm": "Fist-sized ice hammers an area and leaves it slick.",
	"spell_phantasmal_killer": "The foe meets the thing they fear most. Nobody else sees it.",
	"spell_wall_of_fire": "A circle of high flames that refuses to die down.",
	"rts_discordant_chorus": "A choir of wrong notes that hurts to hear and saps the will.",
	"rts_beacon_strike": "A blow that bursts into light and exposes everyone nearby.",
	"rts_storm_arrow": "An arrow with a thunderhead packed behind its point.",
	"spell_animate_objects": "Loose blades, pots and shields take off and attack.",
	"spell_arcane_hand": "An enormous glowing fist that pounds and pins.",
	"spell_cloudkill": "A low yellow fog. Nobody should be standing in it.",
	"spell_cone_of_cold": "A whole winter let out in one breath.",
	"spell_contagion": "A sickness that ruins strength within seconds.",
	"spell_dominate_person": "The foe's body changes sides. The foe can only watch.",
	"spell_flame_strike": "A column of holy fire falls straight from the sky.",
	"spell_geas": "A command that punishes the slightest thought of refusing.",
	"spell_hold_monster": "Even the largest beasts stop dead, held by bands of stone.",
	"spell_insect_plague": "A biting cloud that covers the ground and everyone on it.",
	"rts_dawn_hammer": "A hammer of sunlight that stuns all around the point of impact.",
	"rts_skyfall_volley": "So many arrows that they arrive as a shadow first.",
	"rts_thorn_barrage": "A wide spray of thorns that leaves foes limping.",
	"rts_void_lance": "A line of pure nothing, drawn through the enemy ranks.",
	"spell_blade_barrier": "A spinning wall of razors that stays where it is put.",
	"spell_chain_lightning": "Lightning that jumps to the next foe, and the next.",
	"spell_circle_of_death": "A dark wave that rolls out and puts out lives like candles.",
	"spell_disintegrate": "A thin green line. What it touches becomes dust.",
	"spell_eyebite": "Meet the caster's eyes and yours fall shut.",
	"spell_harm": "Every old wound opens at the same time.",
	"spell_irresistible_dance": "The feet dance and will not stop, whatever the head says.",
	"spell_sunbeam": "The midday sun in one narrow, blinding line.",
	"spell_wall_of_thorns": "A hedge as thick as a fortress wall, grown in a breath.",
	"spell_arcane_sword": "A master's sword without the master.",
	"spell_delayed_blast_fireball": "The same spark as its little sister, fed until it cannot be held.",
	"spell_divine_word": "A word that stuns the strong and ends the weak.",
	"spell_finger_of_death": "The caster names one foe, and something comes to collect.",
	"spell_fire_storm": "The sky opens and burning coals pour down.",
	"spell_forcecage": "Clear walls snap shut. No blade can crack them from inside.",
	"spell_prismatic_spray": "Seven colors, and each of them hurts differently.",
	"rts_thorn_cyclone": "A whirlwind with briars in its teeth.",
	"spell_dominate_monster": "An unseen crown. Whoever wears it serves the caster.",
	"spell_earthquake": "The ground splits, heaves and will not hold still.",
	"spell_feeblemind": "Leaves the body standing and very little inside.",
	"spell_incendiary_cloud": "Smoke that is hotter on the inside than any forge.",
	"spell_power_word_stun": "After this word there is only ringing in the ears. No one resists it.",
	"spell_sunburst": "A sunrise in the wrong place, much too close.",
	"rts_sunlit_verdict": "The sun itself passes sentence on one foe.",
	"spell_meteor_swarm": "The caster picks a place, and the night sky comes down on it.",
	"spell_power_word_kill": "The wounded simply stop. The strong wish they had.",
	"spell_prismatic_wall": "A shimmering curtain that burns, freezes and slows in turn.",
	"spell_storm_of_vengeance": "A storm as wide as a village, and it is angry.",
	"spell_true_polymorph": "A small, soft, confused animal cannot swing an axe.",
	"spell_weird": "One bad dream for an entire army, all at the same time.",
	"rts_heavenfall": "A piece of heaven breaks off and lands.",
	"rts_radiant_tempest": "A storm of light that sears and dazzles whoever is caught in it.",
	"rts_wrath_of_the_grove": "The forest has been patient for long enough.",
	"rts_trip_attack": "Takes the foe off their feet.",
	"rts_sweeping_attack": "One long swing across the whole front.",
	"rts_action_surge": "A burst of effort: twice as many blows, each a little harder.",
	"rts_whirlwind": "A full spin that catches everyone in reach.",
	"rts_champions_onslaught": "Leaps in and does not stop swinging.",
	"rts_reckless_blow": "All strength, no guard.",
	"rts_cleave": "A blow meant for three.",
	"rts_ground_slam": "The earth jumps and foes stumble.",
	"rts_leaping_slam": "Comes down in the middle of them.",
	"rts_world_breaker": "Lands like a falling mountain.",
	"rts_flurry_of_blows": "One more strike than anyone expects.",
	"rts_whirling_kick": "A spinning kick that clears a circle.",
	"rts_flying_kick": "Crosses the gap feet first.",
	"rts_hundred_fists": "Too fast to count, though nobody has dared to try.",
	"rts_quivering_palm": "One quiet touch, right over the heart.",
	"rts_crippling_strike": "A cut behind the knee.",
	"rts_poisoned_edge": "The cut is shallow. The poison is not.",
	"rts_fan_of_knives": "Empties the whole belt at once.",
	"rts_shadow_strike": "The foe hears it after it lands.",
	"rts_assassinate": "The one they trained for.",
}

const WORDS := {"stun": "holds them still", "sleep": "puts them to sleep", "root": "roots them", "slow": "slows them", "hex": "saps a quarter of their damage",
	"weak": "halves their damage", "fear": "scares them off", "turn": "makes them fight for you", "push": "pushes them back", "mark": "makes the next blow on them stronger"}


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


## An attack as someone of this class and level uses it. Higher tiers add damage, shots or targets.
static func at(id: String, kind: String, level: int) -> Dictionary:
	return _read(id, ROWS[id], maxi(0, slot(kind, level) - ROWS[id][1]))


## The name of any attack a build can have.
static func title(id: String) -> String:
	return (ROWS[id] if ROWS.has(id) else MARTIAL[id])[0]


## Its description and numbers, for the unit builder.
static func about(id: String, kind: String, level: int) -> String:
	var facts := describe(at(id, kind, level)).get_slice(":", 1).strip_edges()
	return TEXT[id] + "\n" + facts.left(1).to_upper() + facts.substr(1) + "."


## The newest technique a class knows at this level, or nothing.
static func technique(kind: String, level: int) -> Dictionary:
	var now := {}
	for id in TEACHES.get(kind, []):
		if MARTIAL[id][1] <= level:
			now = martial(id, level)
	return now


## It grows every two levels past the one that taught it.
static func martial(id: String, level: int) -> Dictionary:
	var s := _read(id, MARTIAL[id], floori(maxi(0, level - MARTIAL[id][1]) / 2.0))
	s["martial"] = true
	return s


static func beast(id: String) -> Dictionary:
	return _read(id, BEASTS[id], 0)


static func _read(id: String, r: Array, above: int) -> Dictionary:
	var x: Dictionary = r[10]
	return {"id": id, "name": r[0], "tier": r[1], "shape": r[2], "damage": r[3] + above * r[4], "col": r[5],
		"range": r[6], "r": r[7], "does": r[8], "secs": r[9], "count": x.get("count", 1) + above * x.get("upcount", 0),
		"sure": x.has("sure"), "each": x.has("each"), "drain": x.has("drain"),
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
		if s.damage > 0:
			parts.append(("+" if s.shape == "weapon" else "") + "%d damage" % s.damage + (" to all around" if s.shape == "burst" else (" to all in front" if s.shape == "cone" else (" a hit" if s.each else ""))))
		if s.kill > 0:
			parts.append("kills below %d HP" % s.kill)
		if s.does != "":
			parts.append(WORDS[s.does])
		return text + " " + ", ".join(parts)
	if s.damage > 0:
		text += " %s%s%d damage" % ["%d x " % s.count if s.count > 1 else "", "+" if s.shape == "weapon" else "", s.damage]
	if s.does != "":
		text += (", " if s.damage > 0 else " ") + WORDS[s.does]
	if s.kill > 0:
		text += ", kills below %d HP" % s.kill
	return text
