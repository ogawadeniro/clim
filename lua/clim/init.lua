-- ==============================================================================
-- Clim エントリポイント
-- 公開APIを提供する
-- ==============================================================================
local cfg = require('clim.config')

local M = {}

-- ユーザー設定をマージして、初期化
function M.setup(opts)
    cfg.setup(opts)
    require('clim.clim').init()
end

return M
