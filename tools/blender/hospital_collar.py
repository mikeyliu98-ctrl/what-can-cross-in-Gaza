"""Close the open shoulders on the hospital crew's base layers.

Use 'blender -b --python tools/blender/hospital_collar.py'. The cutting
and weight transfer are shared with the shirt under the field daypack.
"""
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).parent))
from tailor import Cloth, wearer
from daypack import collar


def fit(body):
    source = wearer(body)
    cloth = Cloth()
    collar(cloth,source)
    # A shallow navy shirt beneath the white coat and a darker inset
    # beneath work clothes. Keep the rig and drop all unneeded geometry.
    source["jacket"].name="collar"
    cloth.export(source["collar"],"models/hospital/collar_"+body+".glb")


if __name__=="__main__":
    for body_type in ("man","elder_man"):
        fit(body_type)
