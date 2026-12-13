-- luacheck settings for ShadyDealer (WoW addon, Lua 5.1).
-- The WoW API is huge, so reading unknown globals (113) is allowed; writing a global
-- by accident (111, 112) is not: everything lives in the addon's private table.
std = "lua51"
max_line_length = false
codes = true
exclude_files = { "tools", ".luarocks", ".install" }
ignore = {
    "113",      -- reading a global: the WoW API
    "211/_.*",  -- unused variables named _something
    "212",      -- unused arguments (event handlers)
    "213",      -- unused loop variables
    "432/self", -- a handler's own self inside another handler
}
globals = {
    "ShadyDealerDB", "ShadyDealerGlobalDB",
    "SLASH_SHADYDEALER1", "SLASH_SHADYDEALER2", "SLASH_SHADYDEALER3",
    "SlashCmdList",
    "ShadyDealer_OnAddonCompartmentClick",
}
