# Walkabout mirrors

Self-hosted data services for [Walkabout](https://github.com/Scouting-HB/Walkabout), so
it doesn't lean on the free public Overpass and Open-Meteo servers.

| Service | Container | Private network (testing) | Public (via reverse proxy) |
|---|---|---|---|
| Overpass API: OSM `highway=*` ways from the Geofabrik extract `$GEOFABRIK_REGION` | `walkabout-overpass:80` | `http://$TAILNET_IP:8491/api/interpreter` | `https://$OVERPASS_HOSTNAME/api/interpreter` |
| OpenTopoData: Copernicus GLO-30 (30 m) DEM for the `DEM_*` bounds | `walkabout-elevation:5000` | `http://$TAILNET_IP:8492/v1/copernicus30m` | `https://$ELEVATION_HOSTNAME/v1/copernicus30m` |

## Hosting your own

1. Copy `.env.example` to `.env` and fill it in. `.env` is gitignored, so your
   deployment details stay out of the repo.
   - **Region:** set `GEOFABRIK_REGION` to an extract path from
     [Geofabrik](https://download.geofabrik.de/), e.g. `europe/germany` for
     `europe/germany-latest.osm.pbf`. Pick the smallest extract that covers your area,
     since import time grows with its size. Then set `DEM_LAT_*` and `DEM_LON_*` to the
     same area in signed whole degrees (south and west negative). Each value is a 1°×1°
     tile's south-west corner, so `DEM_LAT_MAX=40` covers up to 41° N.
   - **Deployment:** your public hostnames, an optional private-network IP, and the
     sites allowed to use the mirrors.
2. Create the external Docker network the reverse proxy shares: `docker network create web`.
3. Build the data (see [Rebuilding](#rebuilding)), then `docker compose up -d`.
4. In your reverse proxy, point `$OVERPASS_HOSTNAME` at `walkabout-overpass:80` and
   `$ELEVATION_HOSTNAME` at `walkabout-elevation:5000` (see [Reverse proxy](#reverse-proxy)).

## Updates

- **Overpass** applies Geofabrik's diffs for the region automatically. Geofabrik publishes
  daily, and the container checks every hour (`OVERPASS_UPDATE_SLEEP`).
- **Elevation** never needs updating, because terrain doesn't change.

## Rebuilding

Overpass (a few hours):

```sh
docker compose stop overpass
sudo rm -rf overpass-db/*        # root-owned files from the container
source .env
docker run --rm -v "$PWD/overpass-db:/db" --entrypoint curl wiktorn/overpass-api:v0.7.62.9 \
  -L -o /db/extract.osm.pbf "https://download.geofabrik.de/$GEOFABRIK_REGION-latest.osm.pbf"
docker compose up -d overpass    # filters to highways, imports, then keeps updating
```

Elevation tiles:

```sh
elevation/fetch-tiles.sh   # reads the DEM_* bounds from .env; skips ocean-only tiles
docker run --rm -v "$PWD/elevation/data:/data" -v "$PWD/elevation/retile.py:/retile.py:ro" \
  --entrypoint python walkabout-opentopodata:1.10.0 /retile.py /data/copernicus30m
docker compose restart elevation
```

`retile.py` rewrites the tiles uncompressed with 256×256 blocks. The original 1024×1024
DEFLATE blocks cost about 24 ms per point; the retiled ones take about 1 ms.

## Reverse proxy

This deployment uses Nginx Proxy Manager (NPM). Both hosts accept only browser requests
from the origins in `$ALLOWED_ORIGINS`, rate-limited per visitor. The shared map and limit
zones live in NPM's `data/nginx/custom/http_top.conf`, and each proxy host's Advanced tab
holds its own `if`/`limit_req` lines.

The origin check only stops other websites from using the mirrors in a browser. Scripts
can send any `Origin` they like, so the per-visitor rate limit is the real protection.
