-- Emberdesk projects (Super+P, or "~query" in Walker): every folder in ~/dev,
-- most recently changed first. Opening one runs `emberdesk-projects open DIR`,
-- which gives the project its own named niri workspace.
Name = "emberdesk-projects"
NamePretty = "Projects"
Icon = "folder-code"
Cache = false
SearchName = true
Action = "~/.local/bin/emberdesk-projects open '%VALUE%'"

function GetEntries()
    local entries = {}
    local root = os.getenv("EMBERDESK_PROJECTS_DIR") or (os.getenv("HOME") .. "/dev")
    local handle = io.popen("find '" .. root .. "' -mindepth 1 -maxdepth 1 -type d ! -name '.*' -printf '%T@\\t%p\\n' 2>/dev/null | sort -rn | cut -f2")
    if not handle then
        return entries
    end
    for path in handle:lines() do
        local name = path:match("([^/]+)$")
        local git = io.open(path .. "/.git", "r")
        local icon = "folder"
        local sub = "map"
        if git then
            git:close()
            icon = "git"
            sub = "git-repository"
        end
        table.insert(entries, { Text = name, Subtext = sub, Value = path, Icon = icon })
    end
    handle:close()
    return entries
end
