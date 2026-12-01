#!/usr/bin/env bash
# Download Copernicus GLO-30 DEM tiles (public AWS open data) for the area set in ../.env
# (DEM_LAT_MIN..DEM_LAT_MAX, DEM_LON_MIN..DEM_LON_MAX: signed whole degrees naming each
# tile's south-west corner) and rename them to the N38W079.tif scheme OpenTopoData expects.
# Ocean-only tiles don't exist and are skipped. Safe to re-run: existing tiles are kept.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
env_file="$here/../.env"
[[ -f $env_file ]] || { echo "missing $env_file (copy .env.example)" >&2; exit 1; }
set -a; source "$env_file"; set +a
: "${DEM_LAT_MIN:?set in .env}" "${DEM_LAT_MAX:?set in .env}" "${DEM_LON_MIN:?set in .env}" "${DEM_LON_MAX:?set in .env}"

out="$here/data/copernicus30m"
mkdir -p "$out"
for lat in $(seq "$DEM_LAT_MIN" "$DEM_LAT_MAX"); do
  for lon in $(seq "$DEM_LON_MIN" "$DEM_LON_MAX"); do
    if (( lat >= 0 )); then ns=N; else ns=S; fi
    if (( lon >= 0 )); then ew=E; else ew=W; fi
    la=$(printf %02d "${lat#-}"); lo=$(printf %03d "${lon#-}")
    name="$ns$la$ew$lo"
    dest="$out/$name.tif"
    [[ -s $dest ]] && continue
    id="Copernicus_DSM_COG_10_${ns}${la}_00_${ew}${lo}_00_DEM"
    if curl -fsS -o "$dest.part" "https://copernicus-dem-30m.s3.amazonaws.com/$id/$id.tif"; then
      mv "$dest.part" "$dest"; echo "got $name"
    else
      rm -f "$dest.part"; echo "none $name"
    fi
  done
done
