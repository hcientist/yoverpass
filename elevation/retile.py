# Rewrite Copernicus COG tiles as uncompressed GeoTIFFs with 256x256 blocks, so an
# OpenTopoData lookup reads a few KB instead of inflating a 4 MB 1024x1024 DEFLATE
# block (24 ms/point -> well under 1 ms/point). Costs ~52 MB per tile.
# Run inside the walkabout-elevation container (it has rasterio):
#   docker run --rm -v "$PWD/data:/data" -v "$PWD/retile.py:/retile.py:ro" --entrypoint python walkabout-opentopodata:1.10.0 /retile.py
import glob, os, sys
import rasterio

src_dir = sys.argv[1] if len(sys.argv) > 1 else '/data/copernicus30m'
for path in sorted(glob.glob(os.path.join(src_dir, '*.tif'))):
    with rasterio.open(path) as src:
        if src.profile.get('blockxsize') == 256 and not src.profile.get('compress'):
            continue
        profile = {k: v for k, v in src.profile.items() if k not in ('compress', 'predictor')}
        profile |= dict(tiled=True, blockxsize=256, blockysize=256)
        tmp = path + '.tmp'
        with rasterio.open(tmp, 'w', **profile) as dst:
            dst.write(src.read())
    os.replace(tmp, path)
    print('retiled', os.path.basename(path), flush=True)
