-- The stock HUD common page has already initialized the milliradian scale and mask.
local root = create_HD_element("ceSimple")
root.name = "MIGTAB_FPV_ROOT"
local frame = create_HD_element("ceSimple")
frame.name = "MIGTAB_HUD_REFERENCE"
frame.element_params = {"MIGTAB_HUD_ORIGIN","MIGTAB_HUD_ORIGIN_X"}
frame.controllers = {{"move_up_down_using_parameter",0,1},{"move_left_right_using_parameter",1,1}}
Add(frame)
root.parent_element = frame.name
root.level = HD_DEFAULT_LEVEL
root.h_clip_relation = h_clip_relations.COMPARE
root.element_params = {"MIGTAB_FPV_VALID", "MIGTAB_FPV_X", "MIGTAB_FPV_Y"}
root.controllers = {{"parameter_in_range",0,0.5,1.5},
                    {"move_left_right_using_parameter",1,1},
                    {"move_up_down_using_parameter",2,1}}
Add(root)

local glyph = create_HD_element("ceSMultiLine")
-- Use the same material, color controller and clip level as the horizon strokes.
setStrokeCommonProperties(glyph, "MIGTAB_FPV_STROKES", root.name)
local vertices, indices = {}, {}
for i=0,31 do
    local angle = 2 * math.pi * i / 32
    vertices[i+1] = {3.4 * math.cos(angle), 3.4 * math.sin(angle)}
    indices[#indices+1] = i
    indices[#indices+1] = (i+1) % 32
end
local function appendLine(x1,y1,x2,y2)
    local n = #vertices
    vertices[n+1], vertices[n+2] = {x1,y1}, {x2,y2}
    indices[#indices+1] = n
    indices[#indices+1] = n+1
end
appendLine(-8,0,-3.4,0)
appendLine(3.4,0,8,0)
appendLine(0,3.4,0,7)
-- Enlarge the symbol around its own center in HUD angular coordinates.
local markerScale = 1.20
for _, point in ipairs(vertices) do
    point[1] = point[1] * markerScale
    point[2] = point[2] * markerScale
end
glyph.vertices, glyph.indices = vertices, indices
Add(glyph)

-- The horizon uses the MiG indicator's render-time attitude controllers.
-- Keep the optical origin outside the attitude transform so trim stays in glass axes.
local datum = create_HD_element("ceSimple")
datum.name = "MIGTAB_LADDER_DATUM"
datum.element_params = {"MIGTAB_HUD_TRUE", "MIGTAB_LADDER_DATUM_X", "MIGTAB_LADDER_DATUM_Y"}
datum.controllers = {{"parameter_in_range",0,0.5,1.5},
                     {"move_left_right_using_parameter",1,1}, {"move_up_down_using_parameter",2,1}}
Add(datum)

-- The stock Roll controller banks the aircraft symbol. Change its coordinate
-- basis to turn the earth in the opposite direction, then restore the text basis.
local function reverseRollAxis(name, parent)
    local basis = create_HD_element("ceSimple")
    basis.name = name
    basis.parent_element = parent
    basis.init_rot = {0,180,0}
    Add(basis)
    return basis
end
local bankBasis = reverseRollAxis("MIGTAB_BANK_BASIS", datum.name)
local bank = addPlaceholderEx("MIGTAB_AIRCRAFT_BANK", {0,0}, bankBasis.name, {{"Roll"}})
local earth = reverseRollAxis("MIGTAB_EARTH_BANK", bank.name)
-- Pitch consumes HUD units per degree. Place each bar in those same units.
local ladder = addPlaceholderEx("MIGTAB_TRUE_LADDER", {0,0}, earth.name, {{"Pitch",to_mr(1)}})
for degrees = -90,90,5 do
    local tick = create_HD_element("ceSimple")
    tick.name = "MIGTAB_LADDER_"..tostring(degrees)
    tick.parent_element = ladder.name
    tick.init_pos = {0,to_mr(degrees),0}
    if degrees % 10 ~= 0 then
        tick.element_params = {"MIGTAB_LADDER_FINE"}
        tick.controllers = {{"parameter_in_range",0,0.5,1.5}}
    end
    Add(tick)
    if degrees == 0 then
        addStrokeLineEx("MIGTAB_HORIZON",{{-6,0},{6,0}},tick.name)
        for i=-1,1 do
            local x = i*2.7
            addStrokeLineEx("MIGTAB_HORIZON_TICK_"..i,{{x,-0.13},{x,0.13}},tick.name)
        end
    else
        addStrokeLineEx(tick.name.."_L",{{-1.6,0},{-0.6,0}},tick.name)
        addStrokeLineEx(tick.name.."_R",{{0.6,0},{1.6,0}},tick.name)
        addStrokeTextEx(tick.name.."_N",tostring(degrees),2,"LeftCenter",{1.8,0},tick.name)
    end
end

local readouts = addPlaceholderEx("MIGTAB_FLIGHT_READOUTS",{-3.7,-2.0},nil)
-- Use a separate visibility root so the readouts remain upright during roll.
local panel = create_HD_element("ceSimple")
panel.name = "MIGTAB_FLIGHT_READOUT_PANEL"
panel.parent_element = readouts.name
panel.element_params = {"MIGTAB_HUD_TRUE","MIGTAB_HUD_ATTITUDE"}
panel.controllers = {{"parameter_in_range",0,0.5,1.5},{"parameter_in_range",1,0.5,1.5}}
Add(panel)
-- Draw lowercase alpha as a stroke so it also works with the stock HUD font.
local alphaStroke = {{0.26,0.12},{0.19,-0.02},{0.12,-0.12},{0.05,-0.12},{0,-0.06},{0,0.04},{0.05,0.11},{0.12,0.12},{0.18,0.07},{0.22,-0.07},{0.28,-0.12}}
for _, point in ipairs(alphaStroke) do
    point[1] = point[1] * 1.35
    point[2] = point[2] * 1.70
end
addStrokeLineEx("MIGTAB_ALPHA",alphaStroke,panel.name)
addStrokeTextEx("MIGTAB_G_LABEL","G",2,"LeftCenter",{0,-0.78},panel.name)
local function value(name,param,y)
    local text = create_HD_element("ceStringSLine")
    text.stringdefs = stringdefs[2]
    setStrokeCommonProperties(text,name,panel.name,{{"text_using_parameter",0,0}},current_font_s)
    text.element_params = {param}
    text.formats = {"%.1f"}
    setSymbolAlignment(text,"LeftCenter")
    text.init_pos = {to_mr(0.66),to_mr(y),0}
    Add(text)
end
value("MIGTAB_ALPHA_VALUE","MIGTAB_HUD_ALPHA",0)
value("MIGTAB_G_VALUE","MIGTAB_HUD_LOAD",-0.78)
