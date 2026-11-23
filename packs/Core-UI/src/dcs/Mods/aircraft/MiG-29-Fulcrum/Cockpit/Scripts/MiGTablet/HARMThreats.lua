-- DCS F-16C manual Appendix B ALIC IDs; supported ground-radar subset only.
-- Codes as in DCS Scripts/Aircrafts/_Common/Cockpit/AN_ALR_HarmIDs.lua, except 136 (P-14 Tall King),
-- which that table does not list: 136 is a tablet-only code (unused by DCS).
-- sys/role (Core UI 0.6.28): which system the radar belongs to and what it does, shown on the map and
-- in the AD detail line. SR = search radar, TR = tracking radar, STR = search+track, LN = launcher with
-- its own radar. Entries without sys/role keep their old display.
local M={}
M.entries={
 -- SA-2
 {code=126,sys='SA-2',role='TR',label='SA-2 FAN SONG',names={'SNR_75V'},seeds={}},
 -- SA-2 / SA-3 shared search radar
 {code=122,sys='SA-2/3',role='SR',label='SA-2/3 FLAT FACE',names={'p-19 s-125 sr'},seeds={75}},
 -- SA-3
 {code=123,sys='SA-3',role='TR',label='SA-3 LOW BLOW',names={'snr s-125 tr'},seeds={73}},
 -- SA-5
 {code=129,sys='SA-5',role='TR',label='SA-5 SQUARE PAIR',names={'RPC_5N62V'},seeds={}},
 {code=130,sys='SA-5',role='SR',label='SA-5 TIN SHIELD',names={'RLS_19J6'},seeds={}},
 {code=136,sys='SA-5',role='SR',label='SA-5 TALL KING',names={'P14_SR'},seeds={}},
 -- SA-6
 {code=108,sys='SA-6',role='STR',label='SA-6 STRAIGHT FLUSH',names={'Kub 1S91 str'},seeds={21}},
 -- SA-10
 {code=103,sys='SA-10',role='SR',label='SA-10 CLAM SHELL',names={'S-300PS 40B6MD sr'},seeds={5}},
 {code=104,sys='SA-10',role='SR',label='SA-10 BIG BIRD',names={'S-300PS 64H6E sr'},seeds={7}},
 {code=130,sys='SA-10',role='SR',label='SA-10 TIN SHIELD',names={'S-300PS 40B6MD sr_19J6'},seeds={}},
 {code=110,sys='SA-10',role='TR',label='SA-10 FLAP LID',names={'S-300PS 40B6M tr','S-300PS 5H63C 30H6_tr'},seeds={4,6}},
 -- SA-11
 {code=107,sys='SA-11',role='SR',label='SA-11 SNOW DRIFT',names={'SA-11 Buk SR 9S18M1'},seeds={18}},
 {code=115,sys='SA-11',role='LN',label='SA-11 FIRE DOME',names={'SA-11 Buk LN 9A310M1'},seeds={19}},
 -- others: display unchanged
 {code=117,label='SA-8 OSA',names={'Osa 9A33 ln'},seeds={23}},
 {code=119,label='SA-15 TOR',names={'Tor 9A331'},seeds={28}},
 {code=120,label='SA-19 TUNGUSKA',names={'2S6 Tunguska'},seeds={29}},
 {code=132,label='SA-15 TOR M2',names={'CHAP_TorM2'},seeds={}},
 {code=134,label='SA-22 TRICK SHOT',names={'CHAP_PantsirS1'},seeds={}},
}
function M.get(code)for _,v in ipairs(M.entries)do if v.code==tonumber(code)then return v end end end
function M.normal(s)return tostring(s or ''):lower():gsub('[^%w]','')end
M.byName={}
M.entryByName={}
for _,v in ipairs(M.entries)do for _,name in ipairs(v.names)do
 M.byName[M.normal(name)]=v.code;M.entryByName[M.normal(name)]=v
end end
-- The catalog entry for an exact unit type name (one code can cover radars of two systems, e.g. 130).
function M.entryFor(name)return M.entryByName[M.normal(name)]end
return M
