-- EXPERIMENTAL. Restart DCS after edits. No live test has been performed.
return {
    mode='launch',    -- One experimental native release per press; 'preflight' performs checks only.
                      -- 'launch': explicitly permits ONE experimental native release per press.
    allowFAB=true,    -- FAB enabled; first verify a paired stock GBU-31 loadout.
    childIndex=0,     -- Native station convention is provisional: station0 = mission station - 1.
}
