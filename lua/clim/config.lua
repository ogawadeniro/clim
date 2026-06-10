-- ==============================================================================
-- 設定モジュール
-- デフォルト値を持ち、setup() でユーザー設定をマージする
-- ==============================================================================

---@class ClimConfig
local M = {}

---@class ClimOptWidth
---@field value string
---@field max integer
---@field min integer

---@class ClimOptPos
---@field x? string
---@field y? string
---@field row? integer
---@field col? integer

---@class ClimOptCmdline
---@field window vim.api.keyset.win_config
---@field width ClimOptWidth
---@field position ClimOptPos
---@field keymaps table<string, string>
---@field exclude_types string[]
---@field menu_col_offset integer

-- historyオプションの型
---@class ClimOptHistory
---@field capacity integer
---@field keymaps table<string, string>

---@class ClimOptHl
---@field normal vim.api.keyset.highlight
---@field border vim.api.keyset.highlight

-- Climのコンフィグ全体の型
---@class ClimOpt
---@field cmdline ClimOptCmdline
---@field history ClimOptHistory
---@field highlight ClimOptHl


---@type ClimOpt
local defaults = {
    -- コマンドラインのオプション
    cmdline = {
        -- フロートウィンドウの設定 (nvim_open_win に渡す)
        window = {
            relative = 'cursor', -- editor | cursor
            -- relative = 'editor', -- editor | cursor
            border = 'rounded',
            -- style = 'minimal',
            -- anchor = 'SW',
        },
        width = {
            value = "60%",
            min = 40,
            max = 80
        },
        position = {
            -- window relative windowのときはx, yに%
            x = "50%",
            y = "50%",
            -- cursorのときはrow, colに数値で指定
            row = 2,
            col = 0,
        },
        -- キーマップ設定
        keymaps = {
            open_history = "<C-r>",
        },
        -- ターゲットにするコマンドタイプを設定
        -- target_types = { ":"},
        exclude_types = { "/", '?', '>', '=', '@' },
        -- 補完メニューのオフセット
        menu_col_offset = 0,
    },
    -- コマンド履歴検索のオプション
    history = {
        -- 履歴をどこまで遡るか
        capacity = 10,
        -- キーマップ設定
        keymaps = {
            apply = "<CR>",
            select_next = "<C-n>",
            select_prev = "<C-p>",
            close = "<Esc>"
        },
    },
    -- ハイライト設定
    highlight = {
        normal = { link = "MsgArea", default = true },
        border = { link = "FloatBorder", default = true },
    },
}

local cfg = vim.deepcopy(defaults)

---@param opts ClimOpt
function M.setup(opts)
    cfg = vim.tbl_deep_extend('force', cfg, opts or {})
end

---@return ClimOpt
function M.get()
    return cfg
end

return M
