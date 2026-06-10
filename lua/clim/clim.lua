---@type ClimConfig
local config = require('clim.config')

local M = {}
M._initialized = nil

---@alias CmdlineType ':'|'>'|'/'|'?'|'@'|'-'|'='|''
local cmdline_type = '' ---@type CmdlineType
local original_ui_cmdline_pos = nil ---@type table|nil
local cmd_win_saved = nil ---@type table|nil
local ui2 = nil ---@type table|nil

---@param value string | integer
---@param max integer
---@return integer
-- パーセント文字列は利用可能な値に変換して、整数値は絶対値にする。
local function parse_dimension(value, max)
    if type(value) == "string" then
        local ratio = tonumber(value:match("^(%d+)%%$")) / 100
        return math.floor(max * ratio)
        -- return math.floor(available * tonumber(value:match("^(%d+)%%$")) / 100)
    end
    return math.floor(value)
end

---@return nil
-- cmdheightを0に設定する
local function set_cmdheight_0()
    vim._with({ noautocmd = true, o = { splitkeep = "screen" } }, function()
        vim.o.cmdheight = 0
    end)
end

---@return integer | nil
-- cmdlineのウィンドウIDを取得する
local function get_cmd_win()
    if not ui2 then
        local ok, mod = pcall(require, "vim._core.ui2")
        if not ok then
            return nil
        end
        ui2 = mod
    end
    local win = ui2.wins and ui2.wins.cmd
    return (win and vim.api.nvim_win_is_valid(win)) and win or nil
end

---@return table
--editor全体に対する相対カーソル位置を取得する。
local function get_cursor_pos()
    local winid = vim.api.nvim_get_current_win()
    local cursor = vim.api.nvim_win_get_cursor(winid)
    local row = cursor[1]
    local col = cursor[2] + 1 -- screenposは1始まりのバイト列を期待するため +1

    -- 指定した位置のスクリーン情報を辞書で取得
    local pos_info = vim.fn.screenpos(winid, row, col)
    return pos_info
end

---@param cfg ClimOpt
---@param win integer
---@param win_cfg_org vim.api.keyset.win_config
---@return table,table
---コマンドラインのウィンドウ位置及びui_cmdline_posを計算する。
local function calc_placement(cfg, win, win_cfg_org)
    local bottom_ui_height = (vim.o.laststatus >= 2 and 1 or 0) + vim.o.cmdheight
    local cols, lines = vim.o.columns, vim.o.lines
    local border_offset = cfg.cmdline.window.border == "none" and 0 or 2 --ボーダーあり0, なし2
    local width = math.max(
        cfg.cmdline.width.min,
        math.min(cfg.cmdline.width.max, parse_dimension(cfg.cmdline.width.value, cols))
    )
    width = math.min(width, cols - 4)

    -- 除外するコマンドタイプの場合
    if vim.tbl_contains(cfg.cmdline.exclude_types, cmdline_type) then
        local max_row = math.max(0, vim.o.lines - bottom_ui_height)
        pcall(vim.api.nvim_win_set_config, win, {
            relative = "editor",
            row = max_row,
            col = 0,
            width = vim.o.columns,
            border = "none",
        })
        -- end
        pcall(vim.api.nvim_win_set_config, win, win_cfg_org)
        vim.g.ui_cmdline_pos = original_ui_cmdline_pos
    end

    local crow, ccol
    local wrow, wcol
    if (cfg.cmdline.window.relative == 'cursor') then
        local cursor_pos = get_cursor_pos()
        -- TODO
        crow = math.min(lines - bottom_ui_height, cursor_pos.row + cfg.cmdline.position.row)
        wrow = cfg.cmdline.position.row - border_offset / 2
        ccol = cursor_pos.col + cfg.cmdline.position.col
        wcol = cfg.cmdline.position.col - border_offset / 2
    else
        crow = math.max(0, parse_dimension(cfg.cmdline.position.y, lines - bottom_ui_height - border_offset))
        wrow = math.max(0, parse_dimension(cfg.cmdline.position.y, lines - bottom_ui_height - border_offset))
        ccol = math.max(0, parse_dimension(cfg.cmdline.position.x, cols - width - border_offset))
        wcol = math.max(0, parse_dimension(cfg.cmdline.position.x, cols - width - border_offset))
    end
    local cmdline_pos = { crow, ccol }
    local win_cfg = {
        relative = cfg.cmdline.window.relative,
        row = wrow,
        col = wcol,
        width = width,
        border = cfg.cmdline.window.border,
    }
    -- WINOPT
    return win_cfg, cmdline_pos
end

-- Climのウィンドウを再配置する
local function reposition()
    local cfg = config.get()
    if cmdline_type == '' then
        return
    end

    -- 現在のコマンドラインウィンドウのIDを取得
    local win = get_cmd_win()
    if not win then
        return
    end

    -- nvimオリジナルのCmdlineWindowオプションを取得
    local win_cfg_org = vim.api.nvim_win_get_config(win)

    -- コマンドラインを初めて開いたときだけ実行される。
    -- オリジナルのオプションを保持しておき、これをCmdlineLeave 時に復元することで、
    -- コマンド実行後のメッセージはnvimオリジナルの仕様になるようにする(下部に表示される)
    if not cmd_win_saved then
        cmd_win_saved = { -- climで変更される部分のみ保持すれば良い
            anchor = win_cfg_org.anchor,
            border = win_cfg_org.border,
            col = win_cfg_org.col,
            row = win_cfg_org.row,
            width = win_cfg_org.width,
            relative = win_cfg_org.relative,
        }
        vim.wo[win].winhighlight = "Normal:ClimNormal,FloatBorder:ClimBorder"
    end

    -- ウィンドウオプション、cmdlineの位置を計算して設定
    local win_cfg, cmdline_pos = calc_placement(cfg, win, win_cfg_org)
    vim.g.ui_cmdline_pos = cmdline_pos
    pcall(vim.api.nvim_win_set_config, win, win_cfg)
    -- vim.g.ui_cmdline_pos = { row + bottom_ui_height + buf_offset, col + buf_offset + cfg.cmdline.menu_col_offset } -- blink.cmp / nvim-cmp anchor
end

--- cmdline_showをラップする
local wrapped = false
local function wrap_cmdline_show()
    local cfg = config.get()
    if wrapped then
        return
    end
    local ok, cmdline = pcall(require, "vim._core.ui2.cmdline")
    if not ok then
        return
    end
    local orig = cmdline.cmdline_show
    cmdline.cmdline_show = function(...)
        local r = orig(...)
        if cmdline_type == '' then
            return r
        end

        -- 検索タイプの場合、IncSearchを安定して描画するためにcmdheight=1が必要。
        local is_search = cmdline_type == "/" or cmdline_type == "?"
        if not is_search and not vim.tbl_contains(cfg.cmdline.exclude_types, cmdline_type) then
            set_cmdheight_0()
        end
        reposition()
        return r
    end
    wrapped = true
end

local function wrap_and_reposition()
    wrap_cmdline_show()
    reposition()
end

--- Clim初期化
function M.init()
    local cfg = config.get()
    if M._initialized then
        return
    end
    M._initialized = true

    -- バージョン警告
    if vim.fn.has("nvim-0.12") == 0 then
        vim.notify("clim.nvim requires Neovim >= 0.12", vim.log.levels.WARN)
        return
    end

    -- ハイライト設定
    vim.api.nvim_set_hl(0, "ClimNormal", cfg.highlight.normal)
    vim.api.nvim_set_hl(0, "ClimBorder", cfg.highlight.border)

    original_ui_cmdline_pos = vim.g.ui_cmdline_pos
    cmd_win_saved = nil

    -- autocmd作成
    local group = vim.api.nvim_create_augroup("clim", { clear = true })

    vim.api.nvim_create_autocmd("CmdlineEnter", {
        group = group,
        callback = function()
            cmdline_type = vim.fn.getcmdtype()
        end,
    })

    vim.api.nvim_create_autocmd("FileType", {
        group = group,
        pattern = "cmd",
        callback = function()
            vim.schedule(wrap_and_reposition)
        end,
    })

    vim.api.nvim_create_autocmd("CmdlineLeave", {
        group = group,
        callback = function()
            cmdline_type = ''
            -- applied_title = nil
            vim.g.ui_cmdline_pos = original_ui_cmdline_pos

            local win = get_cmd_win()
            if win and cmd_win_saved then
                -- restore original position so post-command messages render at the bottom
                pcall(vim.api.nvim_win_set_config, win, cmd_win_saved)
                cmd_win_saved = nil
            end

            -- defer so ui2's OptionSet doesn't re-bump cmdheight after leaving search/native types
            vim.schedule(set_cmdheight_0)
        end,
    })

    vim.api.nvim_create_autocmd({ "VimResized", "TabEnter" }, {
        group = group,
        callback = function()
            vim.schedule(function()
                reposition()
            end)
        end,
    })

    vim.schedule(wrap_and_reposition)
end

return M
