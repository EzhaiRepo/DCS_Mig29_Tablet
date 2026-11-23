-- F-16 ALR-56 raster font layout from the locally installed cockpit fonts.lua.
local codes={32,45,47,48,49,50,51,52,53,54,55,56,57,58}
for code=65,90 do codes[#codes+1]=code end
local chars={}
for i,code in ipairs(codes)do chars[i]={code,68,73}end
return {texture=LockOn_Options.script_path..'MiG29Rwr/assets/f16_rwr_font.tga',
 size={7,7},resolution={512,512},default={68,73},chars=chars}
