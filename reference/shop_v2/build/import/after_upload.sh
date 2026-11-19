#!/bin/zsh
# after the 2 shine uploads: $1 = the upload_image JSON result
cd "/Users/liamsantos/Roblox Splatoon/reference/shop_v2/build/import" || exit 1
echo "$1" > upl_20.json
python3 merge_up.py
python3 -c "import json; u=json.load(open('uploads.json')); print({k: u.get(k) for k in ('K_ShineLegendary','K_ShineWideLegendary')})"
python3 gen_parts.py code/plan_template.lua WeaponShopScreen_Page "1598:738 FinalShop (Splatoon UI > InkShot), runtime template (CONTRACT 3)" code/build_template.lua 2160
python3 make_calls.py template
python3 check/luau_blocks.py stage_out/build_template_call.lua
