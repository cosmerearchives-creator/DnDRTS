#!/bin/bash
# Renders every sheet with Blender (about 20 minutes). Run from the project folder: bash tools/render_all.sh [sheet...]
B="${BLENDER:-/c/Program Files/Blender Foundation/Blender 5.3/blender.exe}"; O=build/render/out
ALL="forest:ground dead:ground snow:ground dirt:ground forest:nature dead:nature snow:nature forest:buildings snow:buildings forest:warlock forest:fighter forest:commoner forest:goblin forest:orc forest:ogre forest:wagon"
for j in ${@:-$ALL}; do
  "$B" -b --factory-startup -P tools/render.py -- ${j%:*} ${j#*:} "$(cygpath -m "$PWD" 2>/dev/null || echo "$PWD")/$O" 40 2>&1 | grep -E "Error:|line [0-9]+, in|DONE"
done
