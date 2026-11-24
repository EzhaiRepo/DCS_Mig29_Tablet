local StationDisplay = {}

local rows = {
    {station=3, name='STOREL', count='COUNTL', selected='LEFT_SELECTED'},
    {station=5, name='STORER', count='COUNTR', selected='RIGHT_SELECTED'}
}

function StationDisplay.tap(station, priority, stores)
    if station == priority then return 0 end
    local item = stores and stores[station]
    if item and (tonumber(item.count) or 0) > 0 then return station end
end

function StationDisplay.update(snapshot, priority, shortName, put)
    local stores = snapshot.stores
    local hasInventory = type(stores) == 'table'
        and (type(snapshot.currentStation) == 'number' or next(stores) ~= nil)
    local emptySelection
    for _, row in ipairs(rows) do
        local item = hasInventory and stores[row.station]
        local count = type(item) == 'table' and tonumber(item.count)
        local loaded = count and count > 0
        local selected = priority == row.station
        local empty = selected and hasInventory and (item == nil or count == 0)
        if empty then emptySelection = row.station end
        put(row.name, loaded and shortName(item.name) or (empty and 'EMPTY' or 'N/A'))
        put(row.count, loaded and string.format('QTY %d', count) or ' ')
        put(row.selected, selected and loaded and 1 or 0)
    end
    return emptySelection
end

return StationDisplay
