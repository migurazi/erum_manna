#!/bin/bash
# Apply date corrections defined in corrections.tsv.
# Steps per row:
#   1) Rename image file:  images/<wrong_date>_N.<ext>  →  images/<correct_date>_N.<ext>
#   2) Rename HTML file:   html/post_<wrong_date>_<srl>.html → html/post_<correct_date>_<srl>.html
#   3) Update posts.tsv: replace <wrong_date>\t<srl> with <correct_date>\t<srl>
#
# Idempotent: skips rows already applied.
set -e
cd "$(dirname "$0")"

corrections="corrections.tsv"
posts="posts.tsv"

if [ ! -f "$corrections" ]; then
  echo "ERROR: $corrections not found" >&2
  exit 1
fi

# Skip header line, iterate data rows
tail -n +2 "$corrections" | while IFS=$'\t' read -r wrong correct srl reason; do
  [ -z "$wrong" ] && continue
  echo "[correct] $wrong → $correct (srl=$srl, $reason)"

  # --- (1) Image rename (preserve any _N and extension) ---
  moved=0
  for src in images/${wrong}_*; do
    [ -e "$src" ] || continue
    # Extract suffix (e.g. _1.jpg) by stripping leading "images/<wrong>"
    suffix="${src#images/${wrong}}"
    dst="images/${correct}${suffix}"
    if [ -e "$dst" ]; then
      echo "  skip image (target exists): $dst"
    else
      mv "$src" "$dst"
      echo "  moved: $src → $dst"
      moved=$((moved+1))
    fi
  done
  [ "$moved" -eq 0 ] && echo "  (no image rename needed)"

  # --- (2) HTML rename (srl is invariant) ---
  src_html="html/post_${wrong}_${srl}.html"
  dst_html="html/post_${correct}_${srl}.html"
  if [ -e "$src_html" ] && [ ! -e "$dst_html" ]; then
    mv "$src_html" "$dst_html"
    echo "  moved: $src_html → $dst_html"
  elif [ -e "$dst_html" ]; then
    echo "  skip html (target exists): $dst_html"
  else
    echo "  (no html rename needed)"
  fi

  # --- (3) posts.tsv update ---
  # Rewrite only rows whose srl matches AND date == wrong_date (date column anchored).
  # Using awk to avoid grep -P locale issues on Windows git-bash.
  awk -v w="$wrong" -v c="$correct" -v s="$srl" -F '\t' '
    BEGIN { OFS = "\t"; hit = 0 }
    {
      if ($1 == w && $2 == s) { $1 = c; hit = 1 }
      print
    }
    END { if (hit) { print "  posts.tsv: " w " → " c > "/dev/stderr" } else { print "  (posts.tsv already updated or line missing)" > "/dev/stderr" } }
  ' "$posts" > "${posts}.tmp" && mv "${posts}.tmp" "$posts"
done

# Re-sort posts.tsv to keep chronological order
sort -u -o "$posts" "$posts"
echo ""
echo "Done. posts.tsv now has $(wc -l < $posts) rows."
