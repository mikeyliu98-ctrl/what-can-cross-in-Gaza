"""Generate optical depth and sky exposure for four turbulent volumes.

Run from the project root with NumPy, SciPy and Pillow. No source artwork.
This is a numerical lookup table for the spatial shader, not a color map.
"""
import numpy as np
from scipy.ndimage import map_coordinates, gaussian_filter
from PIL import Image

N = 144


def integrate(seed):
    rng = np.random.default_rng(seed)
    axis = np.linspace(-1, 1, N, dtype=np.float32)
    y, x, z = np.meshgrid(axis, axis, axis, indexing='ij', sparse=True)

    def noise(size, coords):
        field = rng.standard_normal((size,)*3, dtype=np.float32)
        return map_coordinates(field, coords*(size-1), order=1, mode='reflect')

    xyz = np.stack(np.broadcast_arrays(y, x, z))
    p = xyz * .5 + .5
    warp = np.stack([noise(5, p) for _ in range(3)])
    warped = (xyz + .21 * warp) * .5 + .5
    fbm = sum(noise(k, warped) * a for k, a in
              [(6, .24), (11, .13), (24, .085), (49, .045), (96, .024)])
    d = .66 - np.linalg.norm(xyz, axis=0)
    # Uneven overlapping lobes. Keep the edges of every tile clear.
    for _ in range(13):
        v = rng.standard_normal(3)
        v *= rng.uniform(.32,.54)/np.linalg.norm(v)
        r = rng.uniform(.2, .4)
        lobe = r - np.sqrt((y-v[0])**2+(x-v[1])**2+(z-v[2])**2)
        d = np.maximum(d, lobe)
    edge = np.clip((1-np.linalg.norm(xyz,axis=0))*6,0,1)
    rho = np.clip((d+fbm-.108)*3.3,0,1) * edge**2
    # Integrate incoming sunlight through the volume from above left.
    shadow = np.zeros_like(rho)
    for row in range(1,N):
        previous = shadow[row-1] + rho[row-1]
        shadow[row,1:,:-1] = (.45 * previous[1:,:-1] + .32 * previous[:-1,:-1]
                             + .23 * previous[1:,1:])
    light = .81*np.exp(-shadow*.103) + .19*np.exp(-shadow*.012)
    trans = np.exp(-np.cumsum(rho,axis=2)*.072)
    w = trans * rho
    shade = (w*light).sum(axis=2) / np.maximum(.001,w.sum(axis=2))
    alpha = 1 - trans[:,:,-1]
    result = np.stack((alpha,shade,gaussian_filter(alpha,4)), axis=2)
    return np.round(result*255).astype(np.uint8)


if __name__ == '__main__':
    tiles = [integrate(278+i) for i in range(4)]
    field = np.vstack((np.hstack(tiles[:2]),np.hstack(tiles[2:])))
    Image.fromarray(field).save('textures/dust_fields.png', optimize=True)
