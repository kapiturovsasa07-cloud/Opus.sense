-- language: Lua, file: penablox_aa_aim_v1, target: Penablox (Roblox-подобный движок, API: game, menu, aa, rage, plist, trace, entity, movement, weapon, sounds, clantag, render, client, events, globals)
-- допущение: Penablox использует тот же набор API, что и opussense/cyan.none; имена модулей (entity, movement, weapon, rage, aa, plist, trace, client, menu, render, events) доступны глобально, как в исходном скрипте
-- непроверяемое: конкретные сигнатуры API Penablox — сверить с документацией движка; оффсеты не требуются

local abs = math.abs
local sin = math.sin
local cos = math.cos
local rad = math.rad
local atan2 = math.atan2
local floor = math.floor
local rand = math.random
local clamp = math.clamp or function(v, lo, hi) return math.max(lo, math.min(hi, v)) end
local VEC_HEAD_UP = Vector3.new(0, 4.5, 0)

-- ============================================================
-- КОНСТАНТЫ
-- ============================================================
local HIST = 16
local FD_HIST = 12
local MEM_TTL = 64 * 60
local BAD_TTL = 64 * 20
local CUSTOM_SOUNDS = {}

local BUILD_FOR = "nine angels"
local CLANTAG_TEXT = "opussense"
local CLANTAG_FRAMES = {
    "o","op","opu","opus","opuss","opusse","opussen","opussens","opussense",
    "opussense","opussense","opussense","opussens","opussen","opusse",
    "opuss","opus","opu","op","o","",
}

local JITTER_STAND  = { 24, -20, 32, -26, 18, -28, 26, -22, 30, -18, 22, -26 }
local JITTER_MOVE   = { 28, -34, 32, -24, 36, -28, 22, -32, 34, -26, 30, -36 }
local JITTER_CROUCH = { 16, -12, 20, -16, 14, -18, 12, -16, 18, -14, 16, -20 }
local JITTER_AIR    = { 50, -44, 56, -48, 42, -54, 48, -46, 54, -42, 46, -52 }
local FAKE_PITCH_8  = { -20, 18, -14, 20, -18, 12, -20, 16 }
local ANTIBF_OFFSETS = { 0, 24, -24, 16, -16, 30, -30 }

local STATE_MULT = { Standing = 1.0, Running = 1.15, Crouching = 0.7, InAir = 1.5 }

local PRESET_PROFILE = {
    ["Meta v27"]          = { desync = 1.00, flip = "rand",   width_jitter = true },
    ["Static Meta"]       = { desync = 1.00, flip = "hold",   force86 = true },
    ["Meta Delay Jitter"] = { desync = 1.00, flip = "jitter" },
    ["Meta Distortion"]   = { desync = 1.00, flip = "jitter" },
    ["Meta Warp"]         = { desync = 1.00, flip = "fast" },
    ["Meta 3-Way Delay"]  = { desync = 0.80, flip = "jitter" },
    ["64Hz Phase"]        = { desync = 1.00, flip = "fast" },
    ["Sway Desync"]       = { desync = 0.60, flip = "slow" },
    ["Tank 86°"]          = { desync = 1.00, flip = "hold" },
    ["Static"]            = { desync = 1.00, flip = "hold" },
}

local HITBOX_ALL = { "head", "chest", "pelvis", "arms", "legs" }
local BRUTE_STAND  = { -58, 58, -40, 40, -86, 86, -72, 72, 0 }
local BRUTE_MOVE   = { -44, 44, -58, 58, -28, 28, -72, 72, 0 }
local BRUTE_CROUCH = { -86, 86, -58, 58, -40, 40, -72, 72, 0 }
local BRUTE_AIR    = { -58, 58, -86, 86, -40, 40, 0 }
local KILL_SAYS = { "1", "cyan none", "ping diff", "cfg issue", "aa diff" }

pcall(function() if type(render) == "table" and render.clear then render.clear() end end)

-- ============================================================
-- КОНФИГ (улучшенный)
-- ============================================================
local cfg = {
    aa_enable = true,
    aa_preset = "Meta Delay Jitter",
    aa_pitch = "Down",
    aa_desync = 86,
    aa_opposite_fake = true,
    aa_sync_inv = false,
    aa_crouch_tank = true,
    aa_crouch_roll = 65,
    aa_jitter = 34,
    aa_v27_flip = 8,
    aa_v27_mindesync = 50,
    rage_spread_guard = 80,
    aa_delay = 2,
    aa_delay_rand = true,
    aa_roll = 0,
    aa_fakelag = 9,
    aa_high_ping_opt = true,
    aa_pre_unchoke = true,
    aa_peek_mode = "Shoot First",
    aa_ab_min_dist = 25,
    aa_defensive = true,
    aa_auto_dt = true,
    aa_def_mode = "Air Only",
    aa_def_ticks = 12,
    aa_lc_break = true,
    aa_lc_break_aggr = false,
    aa_antibf = true,
    aa_freestand = true,
    aa_targets = true,
    aa_combo_mode = "Dual Phase",
    aa_combo_phase_ticks = 3,
    aa_micro_jitter = 6,
    aa_dist_adapt = true,
    aa_dist_near = 40,
    aa_dist_far = 86,
    res_enable = true,
    res_mode = "Meta v27",
    res_dt_hedge = true,
    res_freestand = true,
    res_memory = true,
    res_baim = 2,
    res_low_hp = 0,
    res_safe_air = true,
    res_safepoint = true,
    res_anti_fd = true,
    res_pitch = true,
    rage_enable = true,
    rage_lethal_baim = true,
    rage_zero_spread = true,
    rage_unchoke_shot = true,
    rage_hc_base = 80,
    rage_hc_head = 88,
    rage_hc_air = 72,
    rage_jumpscout = true,
    rage_close = true,
    rage_close_dist = 15,
    rage_ping_comp = true,
    rage_ping_comp_str = 100,
    lc_adapt = true,
    lc_adapt_str = 100,
    rage_hc_jump = 58,
    rage_air_loose = 60,
    rage_base_dmg = 0,
    rage_ov_dmg = 30,
    rage_on_peek = true,
    aa_adaptive_fl = true,
    rage_wb_filter = true,
    rage_wb_dmg = 90,
    rage_hb_gate = true,
    rage_strict_mdmg = false,
    rage_antispray = true,
    rage_multipoint = true,
    rage_strict_hold = 40,
    warn_behind = true,
    warn_behind_dist = 200,
    warn_behind_ang = 100,
    warn_behind_snd = true,
    rage_anti_dt = true,
    rage_ad_hc = 50,
    rage_ad_jump = 12,
    rage_fs_hc = 30,
    rage_fs_dmg = 1,
    res_global_mem = true,
    aa_onshot_flick = true,
    aa_flick_mode = "Pitch Up",
    aa_flick_angle = 120,
    aa_preshot_flick = true,
    aa_flick_recover = true,
    show_ind = true,
    show_logs = true,
    clantag_en = true,
    clantag_src = "Custom",
    clantag_custom = "TheKuCJloTa",
    clantag_anim_t = "Static",
    clantag_speed = 0.25,
    hitsound = "skeet",
    killsound = "fatality",
    snd_vol = 1.3,
    killsay = false,
}

-- ============================================================
-- УТИЛИТЫ
-- ============================================================
local function sign(x)
    if x > 0 then return 1 elseif x < 0 then return -1 end
    return 0
end

local function norm_yaw(d)
    d = d % 360
    if d > 180 then d = d - 360 end
    if d < -180 then d = d + 360 end
    return d
end

local function bucket(off)
    return floor(off / 10 + 0.5)
end

local function state_key_of(in_air, is_ducking, is_moving)
    if in_air then return "air" end
    if is_ducking then return "duck" end
    if is_moving then return "move" end
    return "stand"
end

local function log_msg(r, g, b, text)
    if not cfg.show_logs then return end
    if type(client) == "table" and type(client.color_log) == "function" then
        pcall(function() client.color_log(r, g, b, "[cyan.none] " .. text) end)
    elseif type(client) == "table" and type(client.log) == "function" then
        pcall(function() client.log("[cyan.none] " .. text) end)
    end
end

local function resolve_sound(choice)
    return CUSTOM_SOUNDS[choice] or choice
end

local function apply_game_sounds()
    pcall(function()
        if type(sounds) ~= "table" then return end
        if cfg.hitsound == "Off" then
            if sounds.reset_hitsound then sounds.reset_hitsound() end
        else
            if sounds.override_hitsound then
                sounds.override_hitsound(resolve_sound(cfg.hitsound), cfg.snd_vol, 1.0)
            end
        end
        if cfg.killsound == "Off" then
            if sounds.reset_killsound then sounds.reset_killsound() end
        else
            if sounds.override_killsound then
                sounds.override_killsound(resolve_sound(cfg.killsound), cfg.snd_vol, 1.0)
            end
        end
    end)
end

local function make_frames(txt)
    local f = {}
    for i = 1, #txt do f[#f + 1] = string.sub(txt, 1, i) end
    for _ = 1, 3 do f[#f + 1] = txt end
    for i = #txt - 1, 1, -1 do f[#f + 1] = string.sub(txt, 1, i) end
    f[#f + 1] = ""
    return f
end

local function apply_clantag()
    pcall(function()
        if type(clantag) ~= "table" then return end
        if not cfg.clantag_en then
            if clantag.reset then clantag.reset() end
            return
        end
        local txt = (cfg.clantag_src == "Custom") and tostring(cfg.clantag_custom or "") or CLANTAG_TEXT
        txt = string.sub(txt, 1, 32)
        if txt == "" then
            if clantag.reset then clantag.reset() end
            return
        end
        local spd = cfg.clantag_speed
        local at = cfg.clantag_anim_t
        if at == "Typewriter" then
            if clantag.set then clantag.set(txt, "typewriter", spd) end
        elseif at == "Marquee" then
            if clantag.set then clantag.set(txt, "marquee", spd) end
        elseif at == "Build+Delete" and clantag.set_frames then
            clantag.set_frames(make_frames(txt), spd)
        else
            if clantag.set then clantag.set(txt, "static") end
        end
    end)
end

apply_game_sounds()
apply_clantag()

-- ============================================================
-- СОСТОЯНИЕ
-- ============================================================
local records = {}
local active_shots = {}
local global_mem = {}

local cur_tick = 0
local cur_move_state = "Standing"
local cur_def_active = false
local cur_crouch_tank = false
local cur_antibf_off = 0
local cur_jitter_sign = 1
local cur_enemy_peeking = false
local cur_closest_dist = 9999
local cur_ping_cut = 0
local cur_dist_scale = 1.0

local dj_side = 1
local dj_next = 0
local dj_last_t = -1
local dj_amp_mul = 1.0
local dj_3way = 1
local dist_amp = 1.0

local ping_ms = 170
local ping_ticks = 11

local manual_dir = nil
local flick_until = 0
local flick_side = 1
local flick_pending = false
local flick_main_until = 0
local last_preflick_tick = -1000
local flick_recover_until = 0

local antibf_phase = 1
local antibf_until_tick = 0

local target_hp = 0
local target_fd = false
local fd_name = nil
local force_shot = false

local peek_priority_until = 0
local peek_enemy_slot = nil
local aggro_until = 0
local local_deaths = 0
local spread_penalty = 0
local lc_extra = 0
local is_nospread_srv = false

local ad_until = 0
local ad_slot = nil

local last_rage_hc = nil
local last_rage_head_hc = nil
local last_rage_dmg = nil
local last_hb_gate = nil
local last_rage_prio_mode = nil

local cached_enemies = {}

-- HAS-флаги под API Penablox
local has_predict    = (type(movement) == "table" and type(movement.predict_position) == "function")
local has_speed      = (type(entity) == "table" and type(entity.get_player_speed) == "function")
local has_get_prop   = (type(entity) == "table" and type(entity.get_prop) == "function")
local has_get_info   = (type(entity) == "table" and type(entity.get_info) == "function")
local has_cam_deg    = (type(client) == "table" and type(client.get_camera_angles_deg) == "function")
local has_wep_active = (type(weapon) == "table" and type(weapon.get_active) == "function")
local has_wep_inacc  = (type(weapon) == "table" and type(weapon.get_inaccuracy) == "function")
local has_ov_hc      = (type(rage) == "table" and type(rage.override_hitchance) == "function")
local has_ov_hb_hc   = (type(rage) == "table" and type(rage.override_hitbox_hitchance) == "function")
local has_ov_dmg     = (type(rage) == "table" and type(rage.override_min_damage) == "function")
local has_ov_hb_dmg  = (type(rage) == "table" and type(rage.override_hitbox_min_damage) == "function")
local has_get_mdmg   = (type(rage) == "table" and type(rage.get_min_damage) == "function")
local has_ov_hb_prio = (type(rage) == "table" and type(rage.override_hitbox_priority) == "function")
local has_get_dmg    = (type(rage) == "table" and type(rage.get_damage) == "function")
local has_player_name= (type(entity) == "table" and type(entity.get_player_name) == "function")
local has_set_hbcfg  = (type(rage) == "table" and type(rage.set_hitbox_config) == "function")
local has_fake_pitch = (type(aa) == "table" and type(aa.override_fake_pitch) == "function")
local has_get_target = (type(rage) == "table" and type(rage.get_target) == "function")

-- ============================================================
-- ХЕЛПЕРЫ API
-- ============================================================
local function safe_hitbox(target, hb)
    if type(entity) ~= "table" or type(entity.get_player_hitbox_position) ~= "function" then return nil end
    local ok, pos = pcall(entity.get_player_hitbox_position, target, hb)
    if ok then return pos end
    return nil
end

local function safe_damage(from, target, hb)
    if not has_get_dmg then return 0 end
    local ok, dmg = pcall(rage.get_damage, from, target, hb)
    if ok and type(dmg) == "number" then return dmg end
    return 0
end

local function safe_damage_full(from, target, hb)
    if not has_get_dmg then return 0, false, 0 end
    local ok, dmg, is_wb, walls = pcall(rage.get_damage, from, target, hb)
    if ok and type(dmg) == "number" then
        return dmg, (is_wb == true), (tonumber(walls) or 0)
    end
    return 0, false, 0
end

local function effective_min_dmg()
    if cfg.rage_base_dmg > 0 then return cfg.rage_base_dmg end
    if has_get_mdmg then
        local ok, v = pcall(rage.get_min_damage)
        if ok and type(v) == "number" and v > 0 then return v end
    end
    return 0
end

local function safe_predict(target, ticks)
    if not has_predict then return nil end
    local ok, pos = pcall(movement.predict_position, target, ticks)
    if ok then return pos end
    return nil
end

local function player_name(target)
    if has_player_name then
        local ok, n = pcall(entity.get_player_name, target)
        if ok and n then return tostring(n) end
    end
    return "Slot " .. tostring(target)
end

local function safe_slot(enemy)
    if type(entity) ~= "table" or type(entity.get_player_slot) ~= "function" then return nil end
    local ok, slot = pcall(entity.get_player_slot, enemy)
    if ok then return slot end
    return nil
end

local function safe_alive(enemy)
    if type(entity) ~= "table" or type(entity.is_alive) ~= "function" then return false end
    local ok, alive = pcall(entity.is_alive, enemy)
    return ok and alive or false
end

local function safe_anim(enemy)
    if type(entity) ~= "table" or type(entity.get_anim_state) ~= "function" then return nil end
    local ok, anim = pcall(entity.get_anim_state, enemy)
    if ok then return anim end
    return nil
end

local function safe_hp(enemy)
    if type(entity) ~= "table" or type(entity.get_player_health) ~= "function" then return 0 end
    local ok, hp = pcall(entity.get_player_health, enemy)
    if ok and type(hp) == "number" then return hp end
    return 0
end

local function safe_grounded(enemy)
    if type(movement) ~= "table" or type(movement.is_grounded) ~= "function" then return true end
    local ok, g = pcall(movement.is_grounded, enemy)
    if ok then return g end
    return true
end

-- ============================================================
-- ЗАПИСЬ ПЛЕЕРА
-- ============================================================
local function get_record(slot)
    local r = records[slot]
    if not r then
        r = {
            misses = 0, occ_misses = 0, unknown_misses = 0,
            fs_invert = false, fs_side = 0,
            is_lethal_body = false, wb_weak = false, wb_walls = 0,
            dk = {}, hh = {}, dk_i = 0, fd_until = 0,
            s_tick_upd = -1, hold = 0,
            jit_track = false, jit_track_sign = 1, jit_track_amp = 0,
            ent = nil, conf = 50, hedge_until = 0,
            ph = {}, pf_until = 0, pf_block_until = 0,
            p_fpitch = nil, p_fpv = nil,
            last_valid_off = 0,
            dh = {}, dh_i = 0, s_last = nil, s_tick = -1,
            last_sign = 1, def_until = 0,
            aa_type = "Static", jit_amp = 0, stage = 1,
            mem = {}, bad = {},
            polarity = 1, side_bias = 0,
            src = "-", state_key = "stand",
            p_force = nil, p_off = nil, p_baim = nil, p_safe = nil,
            p_mdmg = nil, p_prio = nil, p_wl = nil,
            strict_since = nil,
        }
        records[slot] = r
    end
    return r
end

-- ============================================================
-- СЭМПЛ И КЛАССИФИКАЦИЯ AA ВРАГА
-- ============================================================
local function read_eye_yaw(enemy)
    if has_get_prop then
        local ok, y = pcall(entity.get_prop, enemy, "eye_angles_y")
        if ok and type(y) == "number" then return y end
    end
    local anim = safe_anim(enemy)
    return anim and anim.eye_angles_y or nil
end

local function sample_enemy(enemy, tick)
    local slot = safe_slot(enemy)
    if not slot then return end
    local rec = get_record(slot)
    if rec.s_tick == tick then return end
    local y = read_eye_yaw(enemy)
    if not y then return end
    local d = 0
    if rec.s_last ~= nil and rec.s_tick == tick - 1 then
        d = norm_yaw(y - rec.s_last)
    end
    rec.s_last = y
    rec.s_tick = tick
    rec.dh_i = (rec.dh_i % HIST) + 1
    rec.dh[rec.dh_i] = d
    local ad = abs(d)
    if ad > 120 then
        rec.def_until = tick + 6 + floor(ping_ticks * 0.5)
    elseif ad > 8 then
        rec.last_sign = (d > 0) and 1 or -1
    end
end

local function classify(rec)
    local flips, n, amp_sum, pos, neg, big = 0, 0, 0, 0, 0, 0
    local prev = 0
    for k = 1, HIST do
        local i = ((rec.dh_i + k - 1) % HIST) + 1
        local d = rec.dh[i]
        if d then
            local ad = abs(d)
            if ad > 120 then
                big = big + 1
            elseif ad > 8 then
                n = n + 1
                amp_sum = amp_sum + ad
                if d > 0 then pos = pos + 1 else neg = neg + 1 end
                if prev ~= 0 and (d * prev) < 0 then flips = flips + 1 end
                prev = d
            end
        end
    end
    if big >= 2 then rec.aa_type = "Defensive"
    elseif n < 3 then rec.aa_type = "Static"
    elseif flips >= (n - 1) * 0.6 then rec.aa_type = "Jitter"
    elseif n >= 8 and (pos >= n * 0.85 or neg >= n * 0.85) then rec.aa_type = "Spin"
    else rec.aa_type = "Random" end
    rec.jit_amp = (n > 0) and (amp_sum / n) or 0
end

-- ============================================================
-- УЛУЧШЕННЫЙ AA: ядро
-- ============================================================
local function next_delay()
    local d = cfg.aa_delay
    if cfg.aa_delay_rand then d = d + rand(-1, 1) end
    return clamp(d, 1, 8)
end

local function compute_dist_scale()
    if not cfg.aa_dist_adapt then return 1.0 end
    local d = cur_closest_dist
    if d == nil or d >= 9999 then return 1.0 end
    local near, far = cfg.aa_dist_near, cfg.aa_dist_far
    if d <= near then return 1.0 end
    if d >= far then return 0.55 end
    local t = (d - near) / (far - near)
    return 1.0 - 0.45 * t
end

local function combo_phase(t)
    local p = floor(t / cfg.aa_combo_phase_ticks) % 2
    return p == 0 and 1 or -1
end

local function native_aa_yaw(t, _baseYaw)
    if not cfg.aa_enable then return 0 end
    local flip = (t % 2 == 0)
    local idx = (t % 12) + 1
    local phase_drift = ((floor(t / 17) % 2 == 0) and 4 or -4)
    local out = 0
    local preset = cfg.aa_preset

    if t < dj_last_t then dj_next = 0; flick_until = 0 end
    dj_last_t = t

    local dj_step = false
    if t >= dj_next then
        dj_side = -dj_side
        dj_3way = (dj_3way % 3) + 1
        dj_next = t + next_delay()
        dj_amp_mul = 0.82 + rand() * 0.36
        dj_step = true
    end
    if flick_pending then
        flick_pending = false
        flick_until = t + 5
        dj_side = flick_side
        dj_next = t + 5 + next_delay()
        flick_recover_until = flick_until + 2
    end
    if cfg.aa_flick_recover and t >= flick_recover_until and t < flick_until then
        flick_until = t
    end

    local dscale = cur_dist_scale or 1.0
    local micro_range = cfg.aa_micro_jitter

    if cfg.aa_onshot_flick and cfg.aa_flick_mode == "Yaw" and t < flick_until then
        out = flick_side * cfg.aa_flick_angle
        cur_jitter_sign = flick_side
        return out
    elseif cur_def_active then
        out = flip and 146 or -146
    elseif manual_dir ~= nil then
        if preset == "Static Meta" or preset == "Static" then out = 0
        else out = flip and 6 or -6 end
    elseif cfg.aa_combo_mode == "Dual Phase" and preset == "Meta Delay Jitter" then
        local ph = combo_phase(t)
        local amp = cfg.aa_jitter * (STATE_MULT[cur_move_state] or 1.0) * dj_amp_mul * dscale
        local micro = (rand() * micro_range * 2) - micro_range
        out = floor(ph * dj_side * amp + micro + 0.5)
    elseif cur_crouch_tank
        and preset ~= "Meta Delay Jitter"
        and preset ~= "Meta 3-Way Delay"
        and preset ~= "Meta Distortion"
        and preset ~= "Meta Warp"
        and preset ~= "Meta v27"
        and preset ~= "Static Meta" then
        out = floor(JITTER_CROUCH[idx] * dscale)
    elseif preset == "Meta Distortion" then
        if dj_step then
            if rand() < 0.3 then dj_side = -dj_side end
            dist_amp = 0.65 + rand() * 0.7
        end
        local amp = cfg.aa_jitter * (STATE_MULT[cur_move_state] or 1.0) * dist_amp * dscale
        local micro = (rand() * micro_range * 2) - micro_range
        out = floor(dj_side * amp + sin(t * 0.9) * 6 + micro + 0.5)
    elseif preset == "Meta Warp" then
        local base = cfg.aa_jitter * (STATE_MULT[cur_move_state] or 1.0) * dscale
        local big = (floor(t / 6) % 4 == 0)
        local amp = big and clamp(base * 1.9, 0, 86) or (base * dj_amp_mul)
        local micro = (t % 2 == 0) and 5 or -5
        out = floor(dj_side * amp + micro + 0.5)
    elseif preset == "Meta v27" then
        if dj_step then
            if rand() < 0.35 then dj_side = -dj_side end
            dist_amp = 0.70 + rand() * 0.60
        end
        local amp = cfg.aa_jitter * (STATE_MULT[cur_move_state] or 1.0) * dist_amp * dscale
        local micro = (rand() * micro_range * 2) - micro_range
        out = floor(dj_side * amp + micro + 0.5)
    elseif preset == "Meta Delay Jitter" then
        local amp = cfg.aa_jitter * (STATE_MULT[cur_move_state] or 1.0) * dj_amp_mul * dscale
        local micro = (rand() * micro_range * 2) - micro_range
        out = floor(dj_side * amp + micro + 0.5)
    elseif preset == "Meta 3-Way Delay" then
        local amp = cfg.aa_jitter * (STATE_MULT[cur_move_state] or 1.0) * dj_amp_mul * dscale
        local way = (dj_3way == 1 and -1) or (dj_3way == 2 and 0) or 1
        out = floor(way * amp + 0.5)
        if way == 0 then out = dj_side * 4 end
    elseif preset == "64Hz Phase" then
        local scale = cfg.aa_jitter / 32
        if cur_move_state == "InAir" then
            out = floor(JITTER_AIR[idx] * dscale)
        elseif cur_move_state == "Running" then
            out = floor(JITTER_MOVE[idx] * scale * dscale) + phase_drift
        else
            out = floor(JITTER_STAND[idx] * scale * dscale) + phase_drift
        end
    elseif preset == "Sway Desync" then
        out = floor(sin(t * 0.28) * cfg.aa_jitter * dscale) + (flip and 8 or -8)
    elseif preset == "Tank 86°" then
        local m = t % 3
        out = (m == 0 and -cfg.aa_jitter) or (m == 1 and cfg.aa_jitter) or (flip and 24 or -24)
        out = floor(out * dscale)
    end

    if manual_dir == nil then out = out + cur_antibf_off end
    cur_jitter_sign = (out >= 0) and 1 or -1
    return out
end

-- ============================================================
-- ФЛИК
-- ============================================================
local function start_flick(len)
    flick_main_until = cur_tick + (len or 6)
    if cfg.aa_flick_mode == "Pitch Up" then
        if has_fake_pitch then
            pcall(function() aa.override_fake_pitch("Up") end)
        end
        return
    end
    flick_side = -cur_jitter_sign
    flick_pending = true
    flick_main_until = cur_tick + (len or 6)
end

-- ============================================================
-- РЕЗОЛВЕР
-- ============================================================
local function count_swings(buf, idx, thresh)
    local swings, last_dir, prev = 0, 0, nil
    for k = 1, FD_HIST do
        local i = ((idx + k - 1) % FD_HIST) + 1
        local v = buf[i]
        if v then
            if prev then
                local diff = v - prev
                if math.abs(diff) > thresh then
                    local dir = (diff > 0) and 1 or -1
                    if dir ~= last_dir then
                        if last_dir ~= 0 then swings = swings + 1 end
                        last_dir = dir
                    end
                end
            end
            prev = v
        end
    end
    return swings
end

local function meta_offset(rec, anim, max_d, fs, tick)
    if cfg.res_memory and rec.misses == 0 then
        local m = rec.mem[rec.state_key]
        if m and (tick - m.tick) < MEM_TTL then
            rec.src = "MEM"
            return clamp(m.off, -max_d, max_d)
        end
    end
    local vote = 0
    local lbyd, ds = 0, 0
    if anim then
        if anim.goal_feet_yaw and anim.eye_angles_y then
            lbyd = norm_yaw(anim.goal_feet_yaw - anim.eye_angles_y)
        end
        ds = anim.desync or 0
    end
    if abs(lbyd) > 18 then vote = vote + sign(lbyd) * 1.2 end
    if abs(ds) > 15 then vote = vote - sign(ds) * 1.0 end
    if fs ~= 0 then vote = vote + fs * 0.8 end
    if rec.aa_type == "Jitter" then vote = vote - rec.last_sign * 1.5 end
    vote = vote * rec.polarity
    rec.vote_sign = sign(vote)
    if vote == 0 and rec.misses == 0 and rec.aa_type == "Static" then
        rec.src = "NATIVE"
        return nil
    end
    local amp
    if rec.aa_type == "Jitter" then amp = clamp(floor(rec.jit_amp * 0.6), 30, max_d)
    elseif rec.aa_type == "Spin" or rec.aa_type == "Random" then amp = max_d
    elseif abs(lbyd) > 18 then amp = clamp(floor(abs(lbyd)), 25, max_d)
    elseif abs(ds) > 15 then amp = clamp(floor(abs(ds) * 0.94), 25, max_d)
    else amp = clamp(58, 25, max_d) end
    local s = (vote >= 0) and 1 or -1
    local half = floor(amp * 0.5)
    local cands = { s * amp, -s * amp, s * max_d, -s * max_d, s * half, -s * half, 0 }
    for i = 1, #cands do
        local c = cands[i]
        local exp = rec.bad[bucket(c)]
        if not exp or exp < tick then
            rec.src = (i == 1) and "VOTE" or ("BRUTE" .. i)
            return c
        end
    end
    rec.bad = {}
    rec.src = "RESET"
    return cands[1]
end

local function meta27_offset(rec, anim, max_d, fs, tick)
    local off = meta_offset(rec, anim, max_d, fs, tick)
    if off == nil or off == 0 then return off end
    local guessing = (rec.src == "RESET") or (string.sub(rec.src or "", 1, 5) == "BRUTE")
    if guessing and abs(rec.side_bias or 0) >= 2 then
        local want = (rec.side_bias > 0) and 1 or -1
        if sign(off) ~= want then
            off = -off
            rec.src = (rec.src or "?") .. "+BIAS"
        end
    end
    return off
end

local function resolve_enemy(enemy, my_eye, force_baim_hold, mdmg_ov, do_4hz, tick)
    if not enemy or not safe_alive(enemy) then return end
    local slot = safe_slot(enemy)
    if not slot then return end

    local rec = get_record(slot)
    classify(rec)

    local anim = safe_anim(enemy)
    local hp = safe_hp(enemy)
    local in_air = not safe_grounded(enemy)
    local speed = has_speed and (entity.get_player_speed(enemy) or 0) or 0
    local anim_desync = anim and (anim.desync or 0) or 0
    local is_ducking = anim and ((anim.duck_amount or 0) > 0.5) or false
    local enemy_defensive = (tick < rec.def_until)

    rec.dk_i = (rec.dk_i % FD_HIST) + 1
    rec.dk[rec.dk_i] = anim and (anim.duck_amount or 0) or 0
    local feet = nil
    if type(entity) == "table" and type(entity.get_player_position) == "function" then
        local okf, f = pcall(entity.get_player_position, enemy)
        if okf then feet = f end
    end
    local head = safe_hitbox(enemy, "head")
    rec.hh[rec.dk_i] = (feet and head) and (head.Y - feet.Y) or nil

    if cfg.res_anti_fd and not in_air and speed < 20 then
        local sw = math.max(count_swings(rec.dk, rec.dk_i, 0.2), count_swings(rec.hh, rec.dk_i, 0.45))
        if sw >= 2 then
            if tick >= rec.fd_until then
                fd_name = player_name(enemy)
                log_msg(255, 120, 220, "FAKE DUCK: " .. fd_name .. " -> body + safe point + fast shot")
            end
            rec.fd_until = tick + 96
        end
    end
    local enemy_fd = cfg.res_anti_fd and (tick < rec.fd_until)

    local pitch = nil
    if has_get_info then
        local okp, pinfo = pcall(entity.get_info, enemy)
        if okp and type(pinfo) == "table" and type(pinfo.pitch) == "number" then
            pitch = pinfo.pitch
        end
    end
    rec.ph[rec.dk_i] = pitch
    local want_fp = nil
    if cfg.res_pitch and tick >= rec.pf_block_until then
        local maxabs = 0
        for i = 1, FD_HIST do
            local v = rec.ph[i]
            if v and math.abs(v) > maxabs then maxabs = math.abs(v) end
        end
        local is_rad = (maxabs > 0 and maxabs <= 1.6)
        if pitch and count_swings(rec.ph, rec.dk_i, is_rad and 1.0 or 55) >= 2 then
            if tick >= rec.pf_until then
                log_msg(160, 200, 255, "PITCH FLICK: " .. player_name(enemy) .. " -> using his real pitch")
            end
            rec.pf_until = tick + 128
        end
        if tick < rec.pf_until then
            local pn, ps, nn, ns = 0, 0, 0, 0
            for i = 1, FD_HIST do
                local v = rec.ph[i]
                if v then
                    if v >= 0 then pn, ps = pn + 1, ps + v
                    else nn, ns = nn + 1, ns + v end
                end
            end
            if pn > 0 and pn >= nn then want_fp = ps / pn
            elseif nn > 0 then want_fp = ns / nn end
            if want_fp and not is_rad then want_fp = floor(want_fp + 0.5) end
        end
    end
    local fp_on = (want_fp ~= nil)
    if rec.p_fpitch ~= fp_on then
        pcall(function() plist.set(enemy, "Force pitch", fp_on) end)
        rec.p_fpitch = fp_on
        if not fp_on then rec.p_fpv = nil end
    end
    if fp_on and rec.p_fpv ~= want_fp then
        pcall(function() plist.set(enemy, "Force pitch value", want_fp) end)
        rec.p_fpv = want_fp
    end

    if do_4hz and my_eye then
        if cfg.res_freestand then
            local en_head = safe_hitbox(enemy, "head")
            if en_head then
                local dx = en_head.X - my_eye.X
                local dz = en_head.Z - my_eye.Z
                local yaw_to_en = atan2(-dx, -dz)
                local rx = cos(yaw_to_en) * 2.6
                local rz = -sin(yaw_to_en) * 2.6
                local ok_l, frac_l = pcall(trace.line, my_eye, Vector3.new(en_head.X - rx, en_head.Y, en_head.Z - rz))
                local ok_r, frac_r = pcall(trace.line, my_eye, Vector3.new(en_head.X + rx, en_head.Y, en_head.Z + rz))
                if ok_l and ok_r then
                    if frac_l < 0.88 and frac_r >= 0.88 then rec.fs_side = -1
                    elseif frac_r < 0.88 and frac_l >= 0.88 then rec.fs_side = 1
                    else rec.fs_side = 0 end
                end
            end
        end
        if cfg.rage_enable and has_get_dmg then
            local body_dmg, body_wb = safe_damage_full(my_eye, enemy, "chest")
            local head_dmg, head_wb, head_walls = safe_damage_full(my_eye, enemy, "head")
            rec.is_lethal_body = (cfg.rage_lethal_baim and hp > 0 and body_dmg >= hp)
            rec.wb_weak = false
            rec.wb_walls = head_walls
            if cfg.rage_wb_filter then
                local best = math.max(head_dmg, body_dmg)
                local through_wall = (head_wb or body_wb)
                if through_wall and best < cfg.rage_wb_dmg and not (hp > 0 and best >= hp) then
                    rec.wb_weak = true
                end
            end
        else
            rec.is_lethal_body = false
            rec.wb_weak = false
        end
    end

    local fs = rec.fs_invert and -rec.fs_side or rec.fs_side
    local is_moving = (speed > 13 and not in_air and not is_ducking)
    rec.state_key = state_key_of(in_air, is_ducking, is_moving)
    rec.ent = enemy
    rec.jit_track = false

    if cfg.res_enable then
        local max_desync = is_moving and 58 or 86
        local brute_tbl = is_ducking and BRUTE_CROUCH or (in_air and BRUTE_AIR or (is_moving and BRUTE_MOVE or BRUTE_STAND))
        local offset = nil

        if cfg.res_mode == "Pure Bruteforce" then
            offset = brute_tbl[((rec.stage - 1) % #brute_tbl) + 1] or 0
            rec.src = "BRUTE"
        elseif cfg.res_mode == "Animstate Delta" then
            if abs(anim_desync) > 15 or rec.misses > 0 then
                local est = clamp(anim_desync, -max_desync, max_desync)
                offset = (rec.misses % 2 == 0) and -est or est
            end
            rec.src = "ANIM"
        elseif cfg.res_mode == "Meta v27" then
            if enemy_defensive and rec.misses == 0 then
                offset = rec.last_valid_off
                rec.src = "DEF"
            else
                offset = meta27_offset(rec, anim, max_desync, fs, tick)
            end
        else
            offset = meta_offset(rec, anim, max_desync, fs, tick)
        end

        local want_force = (offset ~= nil)
        if want_force and not enemy_defensive then rec.last_valid_off = offset end
        if want_force and tick < rec.hedge_until then offset = -offset end
        if rec.p_force ~= want_force then
            pcall(function() plist.set(enemy, "Force body yaw", want_force) end)
            rec.p_force = want_force
        end
        if want_force and rec.p_off ~= offset then
            pcall(function() plist.set(enemy, "Override yaw offset", offset) end)
            rec.p_off = offset
        end
    elseif rec.p_force ~= false then
        pcall(function() plist.set(enemy, "Force body yaw", false) end)
        rec.p_force = false
    end

    do
        local src = rec.src or "-"
        local conf = 50
        if src == "MEM" then conf = 90
        elseif src == "GLOBAL" then conf = 80
        elseif src == "NATIVE" then conf = 70
        elseif string.sub(src, 1, 3) == "JIT" then conf = 75
        elseif src == "VOTE" then conf = 65
        elseif src == "DEF" then conf = 40
        elseif src == "RESET" then conf = 25
        elseif string.sub(src, 1, 5) == "BRUTE" then conf = 35 end
        if rec.aa_type == "Random" or rec.aa_type == "Spin" then conf = conf - 20 end
        conf = conf - rec.misses * 15
        rec.conf = clamp(conf, 0, 100)
    end

    local is_low_hp = (cfg.res_low_hp > 0 and hp > 0 and hp <= cfg.res_low_hp)
    local want_baim = force_baim_hold
        or rec.is_lethal_body
        or is_low_hp
        or enemy_defensive
        or enemy_fd
        or (rec.aa_type == "Defensive" and rec.unknown_misses >= 1)
        or (cfg.res_enable and rec.misses >= cfg.res_baim)
        or (rec.unknown_misses >= 2)

    local want_safe = cfg.res_safepoint and (
        (cfg.res_safe_air and in_air)
        or enemy_defensive
        or enemy_fd
        or (rec.misses >= 2)
        or (rec.occ_misses >= 1)
        or (rec.aa_type == "Random")
        or (rec.conf < 35)
    )

    local baim_str = want_baim and "Force" or "-"
    if rec.p_baim ~= baim_str then
        pcall(function() plist.set(enemy, "Override prefer body aim", baim_str) end)
        rec.p_baim = baim_str
    end
    local safe_str = want_safe and "Force" or "-"
    if rec.p_safe ~= safe_str then
        pcall(function() plist.set(enemy, "Override safe point", safe_str) end)
        rec.p_safe = safe_str
    end

    if cfg.rage_enable then
        local want_mdmg = nil
        if force_shot then want_mdmg = cfg.rage_fs_dmg
        elseif mdmg_ov then want_mdmg = cfg.rage_ov_dmg
        else
            local eff = effective_min_dmg()
            if eff > 0 then want_mdmg = eff end
        end
        if rec.wb_weak and not mdmg_ov and not force_shot then
            local floor_dmg = math.max(cfg.rage_wb_dmg, want_mdmg or 0)
            want_mdmg = math.min(floor_dmg, 100)
        end
        if want_mdmg and hp > 0 and want_mdmg > hp then want_mdmg = hp end

        local want_wl = false
        if cfg.rage_strict_mdmg and not force_shot and want_mdmg and want_mdmg > 0 and my_eye then
            local hd = safe_damage(my_eye, enemy, "head")
            local bd = safe_damage(my_eye, enemy, "chest")
            local best = math.max(hd, bd)
            local close = cfg.rage_close and cur_closest_dist < cfg.rage_close_dist
            if best > 0 and best < want_mdmg and not close then
                if not rec.strict_since then rec.strict_since = tick end
                want_wl = (tick - rec.strict_since) < cfg.rage_strict_hold
            else
                rec.strict_since = nil
            end
        else
            rec.strict_since = nil
        end
        if cfg.rage_antispray and tick < (rec.weak_bench_until or 0) then want_wl = true end
        rec.strict_hold = want_wl
        if rec.p_wl ~= want_wl then
            pcall(function() plist.set(enemy, "Whitelist", want_wl) end)
            rec.p_wl = want_wl
        end
        if rec.p_mdmg ~= want_mdmg then
            pcall(function() plist.set(enemy, "Override min damage", want_mdmg) end)
            rec.p_mdmg = want_mdmg
        end
        local want_prio = in_air
            or rec.is_lethal_body
            or enemy_fd
            or (cfg.rage_on_peek and slot == peek_enemy_slot and cur_tick < peek_priority_until)
            or (cfg.rage_anti_dt and slot == ad_slot and cur_tick < ad_until)
        if rec.p_prio ~= want_prio then
            pcall(function() plist.set(enemy, "High priority", want_prio) end)
            rec.p_prio = want_prio
        end
    end
end

-- ============================================================
-- RAGEBOT
-- ============================================================
local function update_custom_ragebot(lp, move_state, force_baim_hold, mdmg_ov)
    if not cfg.rage_enable then return end

    if has_ov_dmg then
        local want_dmg = mdmg_ov and cfg.rage_ov_dmg or cfg.rage_base_dmg
        if force_shot then want_dmg = cfg.rage_fs_dmg end
        if last_rage_dmg ~= want_dmg then
            pcall(function()
                if want_dmg > 0 then rage.override_min_damage(want_dmg)
                else rage.override_min_damage(nil) end
            end)
            last_rage_dmg = want_dmg
        end
    end

    if cfg.rage_hb_gate and has_ov_hb_dmg then
        local gate = mdmg_ov and cfg.rage_ov_dmg or effective_min_dmg()
        if force_shot then gate = cfg.rage_fs_dmg end
        if target_hp > 0 and target_hp < gate then gate = target_hp end
        if last_hb_gate ~= gate then
            pcall(function()
                for i = 1, #HITBOX_ALL do
                    rage.override_hitbox_min_damage(HITBOX_ALL[i], gate)
                end
            end)
            last_hb_gate = gate
        end
    end

    local want_hc = cfg.rage_hc_base
    local want_head_hc = cfg.rage_hc_head

    if is_nospread_srv then
        want_hc = 15
        want_head_hc = 15
    else
        local is_sniper, is_scout = false, false
        if has_wep_active then
            local wep = weapon.get_active(lp)
            if wep and wep.name then
                local wn = string.lower(wep.name)
                if string.find(wn, "awp") or string.find(wn, "ssg") or string.find(wn, "scout") then
                    is_sniper = true
                    is_scout = (string.find(wn, "ssg") or string.find(wn, "scout")) and true or false
                    want_hc = clamp(want_hc + 8, 40, 98)
                    want_head_hc = clamp(want_head_hc + 6, 50, 99)
                elseif string.find(wn, "scar") or string.find(wn, "g3sg1") then
                    want_hc = clamp(want_hc + 2, 40, 96)
                end
            end
        end

        local lp_speed = has_speed and (entity.get_player_speed(lp) or 0) or 0
        if move_state == "InAir" then
            want_hc = cfg.rage_hc_air
            want_head_hc = clamp(cfg.rage_hc_air + 10, 40, 97)
        elseif cfg.rage_zero_spread and lp_speed > 14 and move_state ~= "Crouching" then
            want_hc = clamp(want_hc + 10, 40, 98)
            want_head_hc = clamp(want_head_hc + 10, 50, 99)
        end

        local jump_scout = cfg.rage_jumpscout and move_state == "InAir"
        if jump_scout then
            local vy = 999
            pcall(function()
                if type(movement) == "table" and type(movement.get_velocity) == "function" then
                    local v = movement.get_velocity(lp)
                    if v then vy = math.abs(v.Y) end
                end
            end)
            local inacc = has_wep_inacc and (weapon.get_inaccuracy(lp) or 0) or 0
            local apex = (vy < 90)
            local base_lim = is_sniper and 0.014 or 0.030
            local clean_lim = base_lim * (0.5 + cfg.rage_air_loose / 100)
            local clean = (not has_wep_inacc) or (inacc <= clean_lim)
            if clean then
                want_hc = apex and clamp(cfg.rage_hc_jump - 12, 18, 90) or clamp(cfg.rage_hc_jump - 4, 22, 92)
                want_head_hc = clamp(want_hc + 8, 28, 95)
            else
                want_hc = 99
                want_head_hc = 99
            end
        end

        if cfg.rage_zero_spread and has_wep_inacc and not jump_scout then
            local inacc = weapon.get_inaccuracy(lp) or 0
            local sg = cfg.rage_spread_guard / 100
            local strict_lim = (is_sniper and 0.012 or 0.018) * sg
            local warn_lim = (is_sniper and 0.007 or 0.011) * sg
            if inacc > strict_lim then
                want_hc = 99
                want_head_hc = 99
            elseif inacc > warn_lim then
                want_hc = clamp(want_hc + 12, 40, 98)
                want_head_hc = clamp(want_head_hc + 12, 50, 99)
            end
        end

        if cfg.rage_ping_comp and want_hc < 99 and not jump_scout then
            local cut = 0
            if ping_ms >= 110 then cut = clamp(floor((ping_ms - 100) / 12), 0, 8) end
            if cur_enemy_peeking then cut = cut + 4 end
            if cur_closest_dist < 25 then cut = cut + 6 end
            if cur_tick < aggro_until then cut = cut + clamp(2 + local_deaths * 2, 2, 8) end
            if cfg.lc_adapt and lc_extra > 0 then cut = cut + floor(lc_extra * cfg.lc_adapt_str / 100) end
            if spread_penalty > 0 then cut = floor(cut * 0.5) end
            cut = floor(math.min(cut, 24) * cfg.rage_ping_comp_str / 100)
            cur_ping_cut = cut
            if cut > 0 then
                want_hc = clamp(want_hc - cut, 40, 99)
                want_head_hc = clamp(want_head_hc - cut, 50, 99)
            end
        else
            cur_ping_cut = 0
        end

        if cfg.rage_close and cur_closest_dist < cfg.rage_close_dist then
            want_hc = math.min(want_hc, 45)
            want_head_hc = math.min(want_head_hc, 60)
        end
        if target_fd and want_hc < 99 and not jump_scout then
            want_hc = math.min(want_hc, 55)
            want_head_hc = math.min(want_head_hc, 65)
        end
        if cfg.rage_on_peek and peek_enemy_slot and cur_tick < peek_priority_until and want_hc < 99 and not jump_scout then
            want_hc = math.min(want_hc, 55)
            want_head_hc = math.min(want_head_hc, 65)
        end
    end

    if cfg.rage_anti_dt and ad_slot and cur_tick < ad_until and want_hc < 99 then
        want_hc = math.min(want_hc, cfg.rage_ad_hc)
        want_head_hc = math.min(want_head_hc, clamp(cfg.rage_ad_hc + 10, 30, 90))
    end
    if force_shot then
        want_hc = cfg.rage_fs_hc
        want_head_hc = cfg.rage_fs_hc
    end

    if has_ov_hc and last_rage_hc ~= want_hc then
        rage.override_hitchance(want_hc)
        last_rage_hc = want_hc
    end
    if has_ov_hb_hc and last_rage_head_hc ~= want_head_hc then
        rage.override_hitbox_hitchance("head", want_head_hc)
        last_rage_head_hc = want_head_hc
    end

    if cfg.aa_onshot_flick and cfg.aa_preshot_flick and cfg.aa_enable and has_get_target then
        local okt, t = pcall(rage.get_target)
        if okt and t and type(t.hitchance) == "number" and type(t.damage) == "number" then
            local is_head = t.part_name and string.find(string.lower(tostring(t.part_name)), "head")
            local need_hc = is_head and want_head_hc or want_hc
            local need_dmg = mdmg_ov and cfg.rage_ov_dmg or effective_min_dmg()
            if target_hp > 0 and need_dmg > target_hp then need_dmg = target_hp end
            if t.hitchance >= need_hc
               and t.damage >= need_dmg
               and cur_tick >= flick_main_until
               and (cur_tick - last_preflick_tick) >= 24 then
                start_flick(6)
                last_preflick_tick = cur_tick
            end
        end
    end

    if has_ov_hb_prio then
        local close = cfg.rage_close and cur_closest_dist < cfg.rage_close_dist
        local prio_mode = (force_baim_hold or close) and "body" or "head"
        if last_rage_prio_mode ~= prio_mode then
            if prio_mode == "body" then
                rage.override_hitbox_priority({ "pelvis", "chest", "head" })
            else
                rage.override_hitbox_priority({ "head", "chest", "pelvis" })
            end
            last_rage_prio_mode = prio_mode
        end
    end
end

-- ============================================================
-- ГЛАВНЫЙ ТИК
-- ============================================================
local function get_local_player()
    if type(entity) == "table" and type(entity.get_local_player) == "function" then
        local ok, e = pcall(entity.get_local_player)
        if ok then return e end
    end
    return nil
end

local function on_tick(tick)
    cur_tick = tick

    if cfg.res_enable then
        for i = 1, #cached_enemies do
            local en = cached_enemies[i]
            if en and safe_alive(en) then
                pcall(sample_enemy, en, tick)
            end
        end
    end

    cur_dist_scale = compute_dist_scale()

    if cfg.aa_antibf and tick < antibf_until_tick then
        cur_antibf_off = ANTIBF_OFFSETS[((antibf_phase - 1) % #ANTIBF_OFFSETS) + 1] or 0
    else
        cur_antibf_off = 0
    end

    cur_move_state = "Standing"
    local lp = get_local_player()
    if lp then
        if not safe_grounded(lp) then
            cur_move_state = "InAir"
        else
            local ok_sp, sp = false, 0
            if has_speed then
                ok_sp, sp = pcall(entity.get_player_speed, lp)
            end
            if ok_sp and type(sp) == "number" and sp > 13 then cur_move_state = "Running" end
            local anim = safe_anim(lp)
            if anim and (anim.duck_amount or 0) > 0.5 then cur_move_state = "Crouching" end
        end
        update_custom_ragebot(lp, cur_move_state, false, false)
    end
end

if type(events) == "table" and type(events.on_tick) == "function" then
    events.on_tick(on_tick)
end

-- ============================================================
-- МЕНЮ
-- ============================================================
if type(menu) == "table" and type(menu.new_tab) == "function" then
    local tab = menu.new_tab("cyan.none v2", "rbxassetid://10734975692")
    local sec_aa = tab:new_section("Anti-Aim v26 (Improved)", "Left")
    local sec_rage = tab:new_section("Zero-Spread Ragebot v26", "Right")
    local sec_res = tab:new_section("Meta Resolver v26", "Right")

    sec_aa:new_toggle("Enable Custom AA", cfg.aa_enable, function(v)
        cfg.aa_enable = v
        if not v and type(aa) == "table" and type(aa.reset) == "function" then aa.reset() end
    end)
    sec_aa:new_combobox("Yaw Preset", {
        "Meta v27", "Static Meta", "Meta Delay Jitter", "Meta Distortion",
        "Meta Warp", "Meta 3-Way Delay", "64Hz Phase", "Sway Desync",
        "Tank 86°", "Static",
    }, cfg.aa_preset, function(v) cfg.aa_preset = v end)
    sec_aa:new_combobox("Pitch Mode", { "Down", "Up", "Zero" }, cfg.aa_pitch, function(v) cfg.aa_pitch = v end)
    sec_aa:new_toggle("Opposite 172° Desync Split", cfg.aa_opposite_fake, function(v) cfg.aa_opposite_fake = v end)
    sec_aa:new_slider("Desync Angle", 0, 86, cfg.aa_desync, 0, "°", function(v) cfg.aa_desync = v end)
    sec_aa:new_slider("Jitter Scale", 14, 54, cfg.aa_jitter, 0, "°", function(v) cfg.aa_jitter = v end)
    sec_aa:new_slider("Micro-Jitter", 0, 16, cfg.aa_micro_jitter, 0, "°", function(v) cfg.aa_micro_jitter = v end)
    sec_aa:new_combobox("Combo Mode", { "Off", "Dual Phase" }, cfg.aa_combo_mode, function(v) cfg.aa_combo_mode = v end)
    sec_aa:new_slider("Combo Phase Ticks", 1, 8, cfg.aa_combo_phase_ticks, 0, "t", function(v) cfg.aa_combo_phase_ticks = v end)
    sec_aa:new_toggle("Distance-Adaptive Desync", cfg.aa_dist_adapt, function(v) cfg.aa_dist_adapt = v end)
    sec_aa:new_slider("Dist Near", 10, 100, cfg.aa_dist_near, 0, "st", function(v) cfg.aa_dist_near = v end)
    sec_aa:new_slider("Dist Far", 100, 600, cfg.aa_dist_far, 0, "st", function(v) cfg.aa_dist_far = v end)
    sec_aa:new_toggle("On-Shot Flick", cfg.aa_onshot_flick, function(v) cfg.aa_onshot_flick = v end)
    sec_aa:new_combobox("Flick Mode", { "Pitch Up", "Yaw" }, cfg.aa_flick_mode, function(v) cfg.aa_flick_mode = v end)
    sec_aa:new_slider("Flick Angle (Yaw mode)", 60, 180, cfg.aa_flick_angle, 0, "°", function(v) cfg.aa_flick_angle = v end)
    sec_aa:new_toggle("Flick Right Before Shot", cfg.aa_preshot_flick, function(v) cfg.aa_preshot_flick = v end)
    sec_aa:new_toggle("Flick Recover", cfg.aa_flick_recover, function(v) cfg.aa_flick_recover = v end)
    sec_aa:new_toggle("6-Phase Anti-Brute", cfg.aa_antibf, function(v) cfg.aa_antibf = v end)

    sec_rage:new_toggle("Enable Zero-Spread Ragebot", cfg.rage_enable, function(v)
        cfg.rage_enable = v
        if not v and type(rage) == "table" and type(rage.reset) == "function" then
            pcall(function() rage.reset() end)
        end
    end)
    sec_rage:new_toggle("Strict Zero-Spread Gate", cfg.rage_zero_spread, function(v) cfg.rage_zero_spread = v end)
    sec_rage:new_toggle("Smart Lethal BAim", cfg.rage_lethal_baim, function(v) cfg.rage_lethal_baim = v end)
    sec_rage:new_slider("Base Hitchance", 40, 98, cfg.rage_hc_base, 0, "%", function(v) cfg.rage_hc_base = v end)
    sec_rage:new_slider("Head Hitchance", 50, 99, cfg.rage_hc_head, 0, "%", function(v) cfg.rage_hc_head = v end)
    sec_rage:new_slider("In-Air Hitchance", 35, 95, cfg.rage_hc_air, 0, "%", function(v) cfg.rage_hc_air = v end)
    sec_rage:new_slider("Spread Guard", 20, 120, cfg.rage_spread_guard, 0, "%", function(v) cfg.rage_spread_guard = v end)
    sec_rage:new_slider("Jump Scout Hitchance", 30, 90, cfg.rage_hc_jump, 0, "%", function(v) cfg.rage_hc_jump = v end)

    sec_res:new_toggle("Enable Head Resolver", cfg.res_enable, function(v)
        cfg.res_enable = v
        if not v and type(plist) == "table" and type(plist.reset_all) == "function" then
            plist.reset_all()
        end
    end)
    sec_res:new_combobox("Resolver Mode", {
        "Meta v26", "Meta v27", "Meta v25", "Laser v24",
        "Pure Bruteforce", "Animstate Delta",
    }, cfg.res_mode, function(v) cfg.res_mode = v end)
    sec_res:new_toggle("Enemy Freestand Predict", cfg.res_freestand, function(v) cfg.res_freestand = v end)
    sec_res:new_toggle("Hit Memory (per state)", cfg.res_memory, function(v) cfg.res_memory = v end)
    sec_res:new_slider("BAim After Misses", 1, 6, cfg.res_baim, 0, "x", function(v) cfg.res_baim = v end)
    sec_res:new_toggle("SafePoint in Air", cfg.res_safe_air, function(v) cfg.res_safe_air = v end)
    sec_res:new_toggle("Use Safe Point (master)", cfg.res_safepoint, function(v) cfg.res_safepoint = v end)
    sec_res:new_toggle("Anti Fake Duck", cfg.res_anti_fd, function(v) cfg.res_anti_fd = v end)
    sec_res:new_toggle("Pitch Resolver", cfg.res_pitch, function(v) cfg.res_pitch = v end)
    sec_res:new_toggle("Anti Defensive DT", cfg.rage_anti_dt, function(v) cfg.rage_anti_dt = v end)
    sec_res:new_toggle("Console Hit/Miss Logs", cfg.show_logs, function(v) cfg.show_logs = v end)
end
