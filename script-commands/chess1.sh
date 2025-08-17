#!/bin/bash

# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Chess Report
# @raycast.mode fullOutput

# Optional parameters:
# @raycast.icon ♟️

# Documentation:
# @raycast.description Get and sort Chess.com ratings for lightning mode
# @raycast.author Mattis C Hembre

# Color variable for numbers (orange)
orange_color="\033[38;5;208m"
reset_color="\033[0m"
green_color="\033[32m"
red_color="\033[31m"

# Arrow colors
up_arrow_color="\033[32m"     # Green
down_arrow_color="\033[31m"   # Red

get_rating() {
  local username="$1"
  local mode="$2"
  local threshold=800
  local stats_url="https://www.chess.com/callback/member/stats/$username"
  local stats_response
  stats_response=$(curl -s "$stats_url")
  local storage_file="./.${username}_${mode}_rating"

  if [[ $? -ne 0 || -z "$stats_response" ]]; then
    echo "$username|ERROR|❌ Error fetching data"
    return
  fi

  if ! echo "$stats_response" | jq -e . > /dev/null 2>&1; then
    echo "$username|ERROR|❌ Invalid JSON data"
    return
  fi

  local rating
  rating=$(echo "$stats_response" | jq -r --arg mode "$mode" 'try (.stats[] | select(.key == $mode) | .stats.rating) // empty')

  if [[ -z "$rating" || "$rating" == "null" ]]; then
    echo "$username|ERROR|⚠️  No rating found for mode '$mode'"
    return
  fi

  local diff_label=""
  local transition_msg=""
  local old_rating=""
  if [[ -f "$storage_file" ]]; then
    old_rating=$(<"$storage_file")
    diff=$((rating - old_rating))
    if (( diff > 0 )); then
      diff_label="${green_color}(+${diff})${reset_color}"
    elif (( diff < 0 )); then
      diff_label="${red_color}(${diff})${reset_color}"
    fi

    if (( old_rating < threshold && rating >= threshold )); then
      transition_msg=" - \033[32mWelcome to the club\033[0m"
    elif (( old_rating >= threshold && rating < threshold )); then
      transition_msg=" - \033[33mYoure out of the club\033[0m"
    fi
  fi

  echo "$rating" > "$storage_file"
  colored_rating="${orange_color}${rating}${reset_color}"

  if (( rating < threshold )); then
    echo "$username|$rating|👤 $username $colored_rating $diff_label ❌ $transition_msg"
  else
    echo "$username|$rating|👤 $username $colored_rating $diff_label ✅ $transition_msg"
  fi
}

get_status_info() {
  local username="$1"
  local url="https://www.chess.com/callback/user/popup/$username"
  local response=$(curl -s "$url")

  local status=$(echo "$response" | jq -r '.onlineStatus // "unknown"')

  case "$status" in
    "offline")
      color="$red_color"
      ;;
    "onlive")
      color="$green_color"
      ;;
    *)
      color="$orange_color"
      ;;
  esac

  echo -e "[${color}${status}${reset_color}]"
}

get_old_rank() {
  local user="$1"
  echo "$tmp_rank_data" | grep "^$user:" | cut -d':' -f2
}

# Header
echo -e "\033[0m\033[97m"
echo "     ⚔️  Chess report lightning   ⚔️"
echo -e "\033[90m-------------------------------------------\033[0m"

# Config
users=("sjakkmesteren442" "mattisczt" "sorknerl" "sjakkmesteren4231" "magnuscarlsen") #"mathiasbjonnes" 
mode="lightning"
threshold=800

# Fetch ratings
results=()
for user in "${users[@]}"; do
  result=$(get_rating "$user" "$mode")
  results+=("$result")
done

# Sort
sorted=$(printf '%s\n' "${results[@]}" | awk -F'|' '$2 ~ /^[0-9]+$/' | sort -t '|' -k2,2nr)
errors=$(printf '%s\n' "${results[@]}" | awk -F'|' '$2 == "ERROR"')

# Cut vs non-cut
cut_players=()
non_cut_players=()

while IFS= read -r line; do
  rating=$(echo "$line" | cut -d'|' -f2)
  if (( rating >= threshold )); then
    cut_players+=("$line")
  else
    non_cut_players+=("$line")
  fi
done <<< "$sorted"

# Rank tracking
rank_file="./.${mode}_ranks"
tmp_rank_data=""
if [[ -f "$rank_file" ]]; then
  tmp_rank_data=$(<"$rank_file")
fi
> "$rank_file"

# Output: cut players
i=1
for line in "${cut_players[@]}"; do
  username=$(echo "$line" | cut -d'|' -f1)
  output=$(echo "$line" | cut -d'|' -f3-)
  old_rank=$(get_old_rank "$username")
  if [[ -n "$old_rank" ]]; then
    change=$((old_rank - i))
    if (( change > 0 )); then
      rank_diff="${up_arrow_color}↑${reset_color}($change)${reset_color}"
    elif (( change < 0 )); then
      rank_diff="${down_arrow_color}↓${reset_color}($(( -change )))${reset_color}"
    else
      rank_diff="    "
    fi
  else
    rank_diff="(${orange_color}ny${reset_color})"
  fi

  echo "$username:$i" >> "$rank_file"
  status_info=$(get_status_info "$username")

  echo -e "$rank_diff ${orange_color}${i}.${reset_color} $output $status_info"
  ((i++))
done

# Colored threshold line
echo -e "(${threshold}) -------------------------------------"

# Output: non-cut players
for line in "${non_cut_players[@]}"; do
  username=$(echo "$line" | cut -d'|' -f1)
  output=$(echo "$line" | cut -d'|' -f3-)
  old_rank=$(get_old_rank "$username")
  if [[ -n "$old_rank" ]]; then
    change=$((old_rank - i))
    if (( change > 0 )); then
      rank_diff="${up_arrow_color}↑${reset_color}($change)${reset_color}"
    elif (( change < 0 )); then
      rank_diff="${down_arrow_color}↓${reset_color}($(( -change )))${reset_color}"
    else
      rank_diff="    "
    fi
  else
    rank_diff=""
  fi

  echo "$username:$i" >> "$rank_file"
  status_info=$(get_status_info "$username")

  echo -e "$rank_diff ${orange_color}${i}.${reset_color} $output $status_info"
  ((i++))
done

# Final
cut_count=${#cut_players[@]}
echo "-------------------------------------------"
echo -e "\033[96m🏁 $cut_count player(s) made the cut\033[0m"
echo -e "\n"
# Errors
if [[ -n "$errors" ]]; then
  while IFS= read -r err; do
    username=$(echo "$err" | cut -d'|' -f1)
    message=$(echo "$err" | cut -d'|' -f3)
    echo -e "❌ $username: $message"
  done <<< "$errors"
fi