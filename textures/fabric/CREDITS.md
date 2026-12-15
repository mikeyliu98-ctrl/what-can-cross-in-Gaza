# Fabric scans

Poly Haven publishes the following material assets under [CC0 1.0 Universal](https://creativecommons.org/publicdomain/zero/1.0/). See [Poly Haven's license statement](https://polyhaven.com/license). Credit is provided for provenance. The artists have no affiliation with this game.

| Atlas quadrant | Source | Contributors | In the game |
| --- | --- | --- | --- |
| Upper left | [Cotton Jersey](https://polyhaven.com/a/cotton_jersey) | colormass, photography and Rico Cilliers, processing | Shirts, head coverings, embroidered garments and medical uniforms |
| Upper right | [Denim Fabric 03](https://polyhaven.com/a/denim_fabric_03) | colormass, photography and Rico Cilliers, processing | Jeans and heavy work clothes |
| Lower left | [Rough Linen](https://polyhaven.com/a/rough_linen) | colormass, photography and Rico Cilliers, processing | Coarse utility fabric on the work vest, daypack and its raised pocket |
| Lower right | [Brown Leather](https://polyhaven.com/a/brown_leather) | Rob Tuytel | Shoes and boots |

## Reproducing the material data

The input files are the 1K JPG variants for nor_gl, Rough, AO and Diffuse from each Poly Haven material. Their MD5 digests were checked against the public file manifests (https://api.polyhaven.com/files/{asset_id}). Each swatch is the central 160 by 160 samples of those registered maps. The channels of weave.png hold the OpenGL normal X and Y, roughness, and the mean of the red channels of AO and Diffuse. The shader removes the base fabric colour before applying the game's dyes. Sample as linear data, with mipmaps enabled. There is no transparency mask in the alpha channel.
