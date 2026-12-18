$origin 0 0 0 -90
$modelname "smashtube/v_hammer.mdl"
$body "hammer" "hammer.smd"
$cdmaterials "models/smashtube/"
$surfaceprop "metal"
$sequence "idle" "idle.smd" fps 30 loop ACT_VM_IDLE 1
$sequence "draw" "idle.smd" fps 30 ACT_VM_DRAW 1
$sequence "swing" "idle.smd" fps 30 ACT_VM_PRIMARYATTACK 1
