#!/bin/bash
# For each (date, document_srl) in posts.tsv:
#   1) Download post HTML to html/post_<date>_<srl>.html
#   2) Extract image URLs from post body (xe_content div) -> images.tsv
#   3) Download images to images/<date>_<N>.jpg
set -e
cd "$(dirname "$0")"

mkdir -p images html
: > images.tsv
: > fetch.log

total=$(wc -l < posts.tsv)
i=0
while IFS=$'\t' read -r date srl; do
  i=$((i+1))
  post_html="html/post_${date}_${srl}.html"
  if [ ! -s "$post_html" ]; then
    curl -s "https://erum.cc/index.php?mid=board_UjKd88&document_srl=${srl}" -o "$post_html"
  fi

  # Extract image URLs inside post body (between BeforeDocument and AfterDocument markers)
  urls=$(perl -0777 -ne '
    if (m{<!--BeforeDocument\(\d+,\d+\)-->(.+?)<!--AfterDocument\(}s) {
      my $body = $1;
      while ($body =~ m{<img[^>]+src="(https?://erum\.cc/files/attach/images/[^"]+\.(?:jpg|jpeg|png|gif))"}gi) {
        print "$1\n";
      }
    }
  ' "$post_html")

  n=0
  while IFS= read -r url; do
    [ -z "$url" ] && continue
    n=$((n+1))
    printf "%s\t%d\t%s\n" "$date" "$n" "$url" >> images.tsv
    ext="${url##*.}"
    img_path="images/${date}_${n}.${ext}"
    if [ ! -s "$img_path" ]; then
      curl -s "$url" -o "$img_path"
      sz=$(stat -c%s "$img_path" 2>/dev/null || echo 0)
      echo "[$i/$total] $date #$n ($sz bytes)" >> fetch.log
    fi
  done <<< "$urls"

  [ $((i % 10)) -eq 0 ] && echo "progress: $i/$total"
done < posts.tsv

echo "DONE. Total images:"
wc -l < images.tsv
echo "Images per post (distribution):"
cut -f1 images.tsv | sort | uniq -c | awk '{print $1}' | sort | uniq -c
