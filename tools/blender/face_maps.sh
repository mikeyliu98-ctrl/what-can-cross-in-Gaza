#!/bin/bash
# Run from the project root with the two CC0 packs listed in
# textures/people/CREDITS.md. Only the head rectangle leaves the pipe.
set -euo pipefail
out=textures/people
extract_face() {
  unzip -p "$1" "$2" |
    convert - -resize '4096x4096!' -crop 1152x1344+2944+1440 +repage -strip png:- |
    convert - -alpha off -resize '768x896!' -strip -sampling-factor 4:4:4 -quality 96 "$out/$3.jpg"
}
extract_face "$1" skins/cutoff3d_indian_female_skin/indian_skin2e.png face_a
extract_face "$2" skins/toigo_light_skin_male_freckles/young_lightskinned_male_diffuse_Freckles.png face_b
extract_face "$1" skins/onlytheghosts_middle_aged_eurasian_female/middleage_eurasian_female_diffuse.png face_c
extract_face "$1" skins/onlytheghosts_old_eurasian_female/old_eurasian_female_diffuse.png face_d
extract_face "$2" skins/onlytheghosts_old_eurasian_male/old_eurasian_male_diffuse.png face_e
extract_face "$2" skins/mindfront_skin_male_african_middleage/skin_male_african_middleage_NRM.png face_normal
