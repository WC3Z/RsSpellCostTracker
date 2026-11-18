-- What the plugin does when something happens (a spell is cast, the game clock moves on, the
-- player starts a new session or changes a setting, the game account changes), and what its page
-- and windows show. main.lua makes the parts and hands them over, so everything here can be
-- tested with stand-ins for the game and the windows.
local totals_text = require("src/tracker/totals_text")
local session_text = require("src/tracker/session_text")
local shop_cost = require("src/tracker/shop_cost")

-- The parts the app works with. Each is the module or object of that name; see there for what
-- its functions do.
---@class AppParts
---@field spells Spell[] The spells that are tracked
---@field fallback_prices table<RuneName, number> Rough prices, for runes with no shop price
---@field get_store_price PriceLookup Gives the shop price of a rune
---@field tracker SpellTracker Every cast since the plugin was installed
---@field session Session The casts of the current session
---@field saved_totals table src/game/saved_totals
---@field session_history table src/game/session_history
---@field game_clock table src/game/game_clock
---@field equipment table src/game/equipment
---@field player_settings table src/interface/player_settings
---@field content_view table src/interface/content_view
---@field cost_tracker_window table src/interface/cost_tracker_window
---@field session_history_window table src/interface/session_history_window

---@class App: AppParts
local App = {}
App.__index = App

---@param parts AppParts
---@return App
function App.new(parts)
    local self = setmetatable({}, App)
    for name, part in pairs(parts) do
        self[name] = part
    end
    return self
end

-- The totals as they're shown. The tracker and the session keep the Grand Exchange cost; with
-- "Iron btw" on, the totals are shown at shop prices instead, for earlier casts too.
---@param from SpellTracker | Session
---@return SpellTotals[]
function App:priced_totals(from)
    if self.player_settings.iron_btw() then
        return shop_cost.reprice(from:totals(), self.get_store_price, self.fallback_prices)
    end
    return from:totals()
end

-- What the cost tracker window shows: the parts the player picked on the plugin's page, for all
-- casts on one tab and for the session on the other.
---@return WindowPages
function App:window_pages()
    local shown_parts = self.player_settings.shown()
    local session_lines = totals_text.lines(self:priced_totals(self.session), shown_parts)
    table.insert(session_lines, 1, session_text.status(self.session:state(), self.session:minutes()))
    return {
        total = totals_text.lines(self:priced_totals(self.tracker), shown_parts),
        session = session_lines,
        session_state = self.session:state(),
    }
end

-- The plugin's page always shows the cost of every spell cast.
---@return Line[]
function App:page_lines()
    return totals_text.cost_lines(self:priced_totals(self.tracker))
end

---@return Line[]
function App:history_lines()
    return session_text.history_lines(self.session_history.list())
end

-- Shows the latest totals on the plugin's page and in the window, if they are open.
function App:refresh_views()
    self.content_view.refresh()
    self.cost_tracker_window.refresh(self:window_pages())
end

function App:open_cost_tracker()
    self.cost_tracker_window.open(self:window_pages())
end

function App:show_history()
    self.session_history_window.open(self:history_lines())
end

-- The player changed a setting on the plugin's page.
function App:settings_changed()
    self.cost_tracker_window.set_transparent(self.player_settings.transparent_window())
    self:refresh_views()
end

-- The cost of everything cast in the session, as it is shown (so at shop prices with "Iron btw"
-- on).
---@return number
function App:session_gp()
    local gp = 0
    for _, totals in ipairs(self:priced_totals(self.session)) do
        gp = gp + totals.gp
    end
    return gp
end

-- Moves the current session to the history, if there's anything in it, and starts a new one from
-- zero.
function App:new_session()
    local session = self.session
    if session:has_anything() then
        self.session_history.add({ started_at = session:started_at(), minutes = session:minutes(), gp = self:session_gp() })
        self.session_history_window.refresh(self:history_lines())
    end
    session:start(self.game_clock.now())
    self:refresh_views()
end

function App:pause_session()
    self.session:pause()
    self:refresh_views()
end

function App:resume_session()
    self.session:resume()
    self:refresh_views()
end

-- The game clock moved on: counts the session's running time, and shows it in the window.
---@param minutes integer
function App:on_clock(minutes)
    self.session:on_clock(minutes)
    self.cost_tracker_window.refresh(self:window_pages())
end

-- A spell was cast. A cast the tracker doesn't count (see SpellTracker:on_cast) isn't saved or
-- counted in the session either.
---@param spell Spell
---@param casts integer
function App:on_cast(spell, casts)
    local worn_item_ids = self.equipment.worn_item_ids()
    if not self.tracker:on_cast(spell, worn_item_ids, casts) then
        return
    end
    self.saved_totals.save(spell, self.tracker:spell_totals(spell))
    self.session:on_cast(spell, worn_item_ids, casts)
    self:refresh_views()
end

-- Each game account has its own totals, session and settings, so they're loaded again whenever
-- the account changes, like logging into another one.
function App:load_account()
    self.tracker:restore(self.saved_totals.load(self.spells))
    self.session:reload()
    self.cost_tracker_window.set_transparent(self.player_settings.transparent_window())
    self:refresh_views()
    self.session_history_window.refresh(self:history_lines())
end

return App
