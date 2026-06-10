local cfg = {
    history = {
        capacity = 100,
        -- キーマップを<C-:>とかにして検索対象の履歴を制限するほうがいいかも。
        -- open_historyの設定が要らなくなる。
        target_types = { ":", "/", "?", "=", "@", ">" },
    }
}
local historys = {}
for _, type in ipairs(cfg.history.target_types) do
    for i = 1, cfg.history.capacity, 1 do
        table.insert(historys, vim.fn.histget(type, i * -1))
    end
end

vim.print(historys)
