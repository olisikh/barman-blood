local plugin = { items = {} }
local format = "%H:%M:%S"

local function content()
    return { type = "text", text = os.date(format) }
end

function plugin.init(config)
    format = config.format or format
    plugin.items = { { id = "time", content = content() } }
end

function plugin.on_event(event)
    if event.type == "tick" then
        return { { id = "time", content = content() } }
    end
end

return plugin
