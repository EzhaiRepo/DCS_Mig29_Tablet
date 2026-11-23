-- Exact C-130J HDD atlas geometry and sequential character mapping.
local chars={}
for i=1,250 do chars[i]={31+i,128,128} end
return {texture=LockOn_Options.script_path..'MiG29Rwr/assets/hdd_font.dds',
 size={16,16},resolution={2048,2048},default={128,128},chars=chars}
