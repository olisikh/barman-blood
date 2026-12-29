local dir = assert(os.getenv('BARMAN_POINTER_SMOKE'))
local function record(e)
  local f = assert(io.open(dir .. '/events', 'a'))
  f:write(table.concat({e.type or '', e.item or '', e.target or '', e.action or ''}, '|'), '\n')
  f:close()
end
return {
  items = {{
    id = 'widget',
    content = {type='text', id='bar-node', action='bar-action', text='Pointer smoke widget target'},
    popup = {trigger='click', content={type='text', id='popup-node', action='popup-action', text='Popup target'}},
    menu = {{id='choice', title='Choose'}},
  }},
  handlers = { widget = { click=record, hover_enter=record, hover_leave=record, menu_action=record } },
}
