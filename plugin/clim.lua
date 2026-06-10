vim.api.nvim_create_autocmd("UIEnter", {
    once = true,
    callback = function()
        local ok, clim = pcall(require, "clim")
        if not ok then
            vim.notify('プラグインの読み込みに失敗しました')
            return
        end
        if clim._initialized then return end
        local opts = type(vim.g.clim) == "table" and vim.g.clim or {}
        clim.setup(opts)
    end,
})
