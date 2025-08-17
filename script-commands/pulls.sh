#!/bin/bash

# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title HVILKEN UKE
# @raycast.mode silent

# Optional parameters:
# @raycast.icon 📅

# Documentation:
# @raycast.description test
# @raycast.author Mattis C Hembre

quotes=("gay" "bra" "fin" "super" "jækla fin" "kjempebra" "helt grei" "ok" "dårlig" "skikkelig dårlig" "helt jævlig" "dritdårlig" "jævlig dårlig" "helt ok" "helt greit" "greit nok" "greit" "greit nokk")
echo Uke $(date +'%V') - Ha en ${quotes[$((RANDOM % ${#quotes[@]}))]} dag


