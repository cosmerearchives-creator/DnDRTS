#!/bin/bash
# Renders every sheet with Blender (about 25 minutes). Run from the project folder: bash tools/render_all.sh [sheet...]
B="${BLENDER:-/c/Program Files/Blender Foundation/Blender 5.3/blender.exe}"; O=build/render/out
ALL="forest:ground dead:ground snow:ground dirt:ground forest:nature dead:nature snow:nature forest:buildings snow:buildings forest:gloom snow:gloom forest:warlock forest:fighter forest:barbarian forest:bard forest:cleric forest:druid forest:monk forest:paladin forest:ranger forest:rogue forest:sorcerer forest:wizard forest:commoner forest:goblin forest:orc forest:ogre forest:wagon forest:skeleton forest:shaman forest:lich forest:troll forest:giant forest:dragon forest:crown snow:crown forest:hound forest:bear forest:mammoth forest:griffin forest:aurochs forest:ember snow:ember forest:brandguard forest:soulblade forest:cultist forest:demonlock forest:prophet forest:hellhound forest:imp forest:wyvern forest:colossus forest:fiend forest:powers snow:powers forest:ashwings forest:avatar forest:raven forest:leira forest:witch forest:horde snow:horde forest:skirmisher forest:bombardier forest:kobold forest:terazora forest:kicks forest:gobhound forest:gobbat forest:lights forest:beacons snow:beacons"
# Its own settings folder: with --factory-startup Blender clears the helper files of add-ons in yours.
export BLENDER_USER_RESOURCES="$(cygpath -m "$PWD" 2>/dev/null || echo "$PWD")/build/blender"; mkdir -p "$BLENDER_USER_RESOURCES"
for j in ${@:-$ALL}; do
  "$B" -b --factory-startup -P tools/render.py -- ${j%:*} ${j#*:} "$(cygpath -m "$PWD" 2>/dev/null || echo "$PWD")/$O" 40 2>&1 | grep -E "Error:|line [0-9]+, in|DONE"
done
