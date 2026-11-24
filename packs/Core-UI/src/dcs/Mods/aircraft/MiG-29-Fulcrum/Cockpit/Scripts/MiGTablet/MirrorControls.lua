local M = {}
-- One row below the preview; the shell owns the separate home bar.
M.top, M.bottom = .78, .90
M.buttons = {
    {label='LEFT',  x0=.03, x1=.20, arg=692, command='CenterMirrorRotHor', step=-.10},
    {label='RIGHT', x0=.22, x1=.39, arg=692, command='CenterMirrorRotHor', step=.10},
    {label='UP',    x0=.41, x1=.55, arg=693, command='CenterMirrorRotVer', step=-.10},
    {label='DOWN',  x0=.57, x1=.73, arg=693, command='CenterMirrorRotVer', step=.10},
    {label='FLIP IMAGE', x0=.75, x1=.97}
}

function M.hit(x,y)
    if y < M.top or y > M.bottom then return end
    for _,button in ipairs(M.buttons) do
        if x >= button.x0 and x <= button.x1 then return button end
    end
end

function M.adjust(button)
    local value = get_cockpit_draw_argument_value(button.arg)
    local mechanism = GetDevice(devices.CPT_MECH)
    if mechanism and type(value)=='number' then
        local nextValue = math.max(-1, math.min(1, value + button.step))
        mechanism:performClickableAction(cpt_mech_commands[button.command], nextValue)
    end
end
return M
