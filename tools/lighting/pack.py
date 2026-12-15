"""Pack Embree's linear irradiance planes into a single, filterable texture."""
from PIL import Image, ImageFilter
import sys

data = Image.frombytes('RGBA', (1984, 1408), open(sys.argv[1], 'rb').read())
# The fourth channel is independent data. Never resample as premultiplied RGBA.
def denoise(bounds, radius):
    channels = data.crop(bounds).split()
    out = [c.filter(ImageFilter.GaussianBlur(radius if i == 0 else radius * 2.2))
           for i, c in enumerate(channels)]
    # Give shadow gradients seven bits and each square-root encoded
    # diffuse bounce six. This reduces entropy in the download and keeps
    # the maximum error in a quarter-strength bounce below .008.
    out = [c.point(lambda v: round(v / step) * step)
           for c, step in zip(out, (2, 4, 4, 4))]
    data.paste(Image.merge('RGBA', out), bounds)
denoise((0, 0, 1280, 1408), .86)
for k in range(32):
    left = 1280 + 176 * (k % 4)
    top = 176 * (k // 4)
    denoise((left, top, left + 176, top + 176), .48)
data.save(sys.argv[2])
