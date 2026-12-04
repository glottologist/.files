local source = debug.getinfo(1, "S").source:sub(2)
local directory = source:match("(.*/)")
local loader_path = directory .. "../binding-loader.lua"

local registered = {}
local dispatched = {}
local real_print = print

local function action(name)
    return function(value)
        if value == nil then return name end
        return name .. ":" .. tostring(value)
    end
end

local function table_action(name)
    return function(value) return { name = name, args = value } end
end

local active_workspace = nil
local workspace_windows = {}

hl = {
    bind = function(keys, dispatcher, options)
        registered[#registered + 1] = {
            keys = keys,
            dispatcher = dispatcher,
            options = options or {},
        }
    end,
    dispatch = function(dispatcher)
        dispatched[#dispatched + 1] = dispatcher
    end,
    get_active_workspace = function() return active_workspace end,
    get_workspace_windows = function(workspace)
        assert(workspace == active_workspace, "windows must come from the active workspace")
        return workspace_windows
    end,
    dsp = {
        exec_cmd = action("exec"),
        layout = action("layout"),
        exit = action("exit"),
        focus = action("focus"),
        window = {
            close = action("close"),
            pseudo = action("pseudo"),
            fullscreen = action("fullscreen"),
            float = table_action("float"),
            move = table_action("move"),
            swap = action("swap"),
            cycle_next = action("cycle_next"),
            bring_to_top = action("bring_to_top"),
            drag = action("drag"),
            resize = action("resize"),
        },
        workspace = {
            toggle_special = action("toggle_special"),
        },
        group = {
            toggle = action("group_toggle"),
            next = action("group_next"),
            prev = action("group_prev"),
        },
    },
}

local loader = dofile(loader_path)
local catalog = {
    bind = {
        {
            binding = "ALT,Tab,cyclenext";
            group = "Windows";
            description = "Focus next window";
        },
        {
            binding = "ALT,Tab,bringactivetotop";
            group = "Windows";
            description = "Bring active window to top";
        },
        {
            binding = "SUPER,K,exec,list-keybinds";
            group = "Utilities";
            description = "Keybindings";
        },
        {
            binding = "SUPER,1,workspace,1";
            group = "Workspaces";
            description = "Switch to workspace 1";
        },
    },
    bindm = {
        {
            binding = "SUPER,mouse:272,movewindow";
            group = "Windows";
            description = "Move window";
        },
    },
}

loader.register(catalog, {
    exec_overrides = {
        ["list-keybinds"] = function() return "read-only-viewer" end,
    },
})

assert(#registered == 4, "expected one registration per chord")

local function find(keys)
    for _, value in ipairs(registered) do
        if value.keys == keys then return value end
    end
    error("missing registration for " .. keys)
end

local alt_tab = find("ALT + Tab")
assert(alt_tab.options.description == "[Windows] Focus next window / Bring active window to top")
alt_tab.dispatcher()
assert(dispatched[1] == "cycle_next")
assert(dispatched[2] == "bring_to_top")

local viewer = find("SUPER + K")
assert(viewer.dispatcher == "read-only-viewer")
assert(viewer.options.description == "[Utilities] Keybindings")

local mouse = find("SUPER + mouse:272")
assert(mouse.options.mouse == true)
assert(mouse.options.description == "[Windows] Move window")

local direct_options = { locked = true }
loader.bind("Print", "Capture", "Screenshot", "screenshot", direct_options)
local direct = find("Print")
assert(direct.options.locked == true)
assert(direct.options.description == "[Capture] Screenshot")
assert(direct_options.description == nil, "bind must not mutate caller options")

local before_unknown = #registered
local messages = {}
print = function(message) messages[#messages + 1] = message end
loader.register({
    bind = {
        {
            binding = "SUPER,Z,unknown,argument";
            group = "Utilities";
            description = "Unknown";
        },
    },
    bindm = {},
})
print = real_print
assert(#registered == before_unknown, "unknown dispatcher must be omitted")
assert(messages[1]:match("unknown"))

local ok, message = pcall(loader.register, {
    bind = {
        {
            binding = "SUPER,X,exec,first";
            group = "Applications";
            description = "First";
        },
        {
            binding = "SUPER,X,exec,second";
            group = "Utilities";
            description = "Second";
        },
    },
    bindm = {},
})
assert(not ok)
assert(message:match("SUPER %+ X"))
assert(message:match("Applications"))
assert(message:match("Utilities"))

registered = {}
loader.register({
    bind = {
        {
            binding = "SUPER SHIFT,G,togglegroup,";
            group = "Windows";
            description = "Toggle tabbed group";
        },
        {
            binding = "SUPER CONTROL,G,moveoutofgroup,";
            group = "Windows";
            description = "Move window out of group";
        },
        {
            binding = "SUPER,Tab,changegroupactive,f";
            group = "Windows";
            description = "Next tab in group";
        },
        {
            binding = "SUPER SHIFT,Tab,changegroupactive,b";
            group = "Windows";
            description = "Previous tab in group";
        },
        {
            binding = "SUPER ALT,F,exec,toggle-all-floating";
            group = "Windows";
            description = "Toggle all floating";
        },
    },
    bindm = {},
})
assert(#registered == 5, "group and all-floating bindings must all register")
assert(find("SUPER + SHIFT + G").dispatcher == "group_toggle")
local out_of_group = find("SUPER + CONTROL + G").dispatcher
assert(out_of_group.name == "move" and out_of_group.args.out_of_group == true)
assert(find("SUPER + Tab").dispatcher == "group_next")
assert(find("SUPER + SHIFT + Tab").dispatcher == "group_prev")

local toggle_all_floating = find("SUPER + ALT + F").dispatcher
assert(type(toggle_all_floating) == "function", "toggle-all-floating must run as Lua, not as a process")

local function float_dispatches()
    local result = {}
    for _, value in ipairs(dispatched) do
        assert(type(value) == "table" and value.name == "float", "toggle must dispatch only float")
        result[#result + 1] = value.args.action .. ":" .. value.args.window.address
    end
    return table.concat(result, " ")
end

active_workspace = { id = 3 }
workspace_windows = {
    { address = "0xa", floating = false, hidden = false },
    { address = "0xb", floating = true, hidden = false },
    { address = "0xc", floating = false, hidden = true },
}
dispatched = {}
toggle_all_floating()
assert(float_dispatches() == "enable:0xa enable:0xb", "a tiled window floats every visible window")

workspace_windows = {
    { address = "0xa", floating = true, hidden = false },
    { address = "0xb", floating = true, hidden = false },
}
dispatched = {}
toggle_all_floating()
assert(float_dispatches() == "disable:0xa disable:0xb", "all floating tiles every window again")

active_workspace = nil
dispatched = {}
toggle_all_floating()
assert(#dispatched == 0, "no active workspace dispatches nothing")

registered = {}
loader.register({
    bind = {
        {
            binding = "SUPER ALT,F,exec,toggle-all-floating";
            group = "Windows";
            description = "Toggle all floating";
        },
    },
    bindm = {},
}, {
    exec_overrides = {
        ["toggle-all-floating"] = function() return "profile-override" end,
    },
})
assert(find("SUPER + ALT + F").dispatcher == "profile-override", "a profile override beats the built-in")

if arg[1] then
    registered = {}
    loader.register(dofile(arg[1]))
    assert(#registered == 136, "full catalog must register every unique chord")
    for _, value in ipairs(registered) do
        assert(value.options.description:match("^%[[^]]+%] .+"))
    end
end

print("binding-loader: ok")
