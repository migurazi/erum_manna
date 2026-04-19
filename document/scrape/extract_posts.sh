#!/bin/bash
# Extract (date, document_srl) from list HTML files for 교회소식 posts only
set -e
cd "$(dirname "$0")"

out="posts.tsv"
: > "$out"

for f in html/list_p*.html; do
  # Match <a href=...document_srl=NNN> followed by "YYYY년 M월 DD일 교회소식"
  # Use perl for multiline regex
  perl -0777 -ne '
    while (m{document_srl=(\d+)[^>]*>\s*(\d{4})년\s*(\d+)월\s*(\d+)일\s*교회소식}g) {
      printf("%04d-%02d-%02d\t%d\n", $2, $3, $4, $1);
    }
  ' "$f" >> "$out"
done

sort -u -o "$out" "$out"
wc -l "$out"
head -5 "$out"
echo "---"
tail -5 "$out"
