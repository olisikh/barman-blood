local dir = assert(os.getenv('BARMAN_POINTER_SMOKE'))
return {
  items = {{
    id = 'widget',
    content = {type='text', id='bar-node', action='bar-action', text='Pointer smoke widget target'},
    popup = {trigger='click', content={type='text', id='popup-node', action='popup-action', text='Popup target'}},
    menu = {{id='choice', title='Choose'}},
  }},
  on_event = function(e)
    if e.type ~= 'tick' and e.type ~= 'animation' then
      local f = assert(io.open(dir .. '/events', 'a'))
      f:write(table.concat({e.type or '', e.item or '', e.target or '', e.action or ''}, '|'), '\n')
      f:close()
    end
  end,
}
