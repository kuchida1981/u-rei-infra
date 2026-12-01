#!/usr/bin/env bash
# Compare every u-rei.com record (values and TTL) between two authoritative
# nameservers. Exits non-zero on any difference or missing answer.
# Usage: compare-dns.sh <old-nameserver> <new-nameserver>
set -euo pipefail

old=${1:?old nameserver}
new=${2:?new nameserver}

records="
u-rei.com A
u-rei.com TXT
_dmarc.u-rei.com TXT
www.u-rei.com CNAME
skk.u-rei.com CNAME
contents.u-rei.com CNAME
brevo1._domainkey.u-rei.com CNAME
brevo2._domainkey.u-rei.com CNAME
n8n.u-rei.com A
vaultwarden.u-rei.com A
"

query() {
  dig +norecurse +noall +answer "@$1" "$2" "$3" | awk '{$1=$1; print}' | LC_ALL=C sort
}

failed=0
while read -r name type; do
  [ -n "$name" ] || continue
  a=$(query "$old" "$name" "$type")
  b=$(query "$new" "$name" "$type")
  if [ -n "$a" ] && [ "$a" = "$b" ]; then
    echo "OK   $name $type"
  else
    echo "DIFF $name $type"
    printf '  %s:\n%s\n  %s:\n%s\n' "$old" "${a:-(no answer)}" "$new" "${b:-(no answer)}"
    failed=1
  fi
done <<<"$records"
exit $failed
