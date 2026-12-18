-- Splits
rex.bind("cmd+shift+h", "pane.split", { direction = "left" })
rex.bind("cmd+shift+j", "pane.split", { direction = "down" })
rex.bind("cmd+shift+k", "pane.split", { direction = "up" })
rex.bind("cmd+shift+l", "pane.split", { direction = "right" })

-- Panes
rex.bind("cmd+x", "pane.close")
rex.bind("cmd+z", "pane.zoom")

-- Sessions
rex.bind("cmd+s", "session.switch")

-- Project and worktree switchers (tmux prefix g / prefix e).
local terminal = "com.superlogical.terminal"
local shell_flavor = "com.superlogical.terminal.shell"
local home = os.getenv("HOME") or ""

-- The server's PATH can be bare (/usr/bin:/bin on macOS), so look for git and
-- friends in the Nix profiles too.
local exec_env = {
	PATH = table.concat({
		home .. "/.nix-profile/bin",
		"/etc/profiles/per-user/" .. (os.getenv("USER") or "") .. "/bin",
		"/run/current-system/sw/bin",
		"/nix/var/nix/profiles/default/bin",
		os.getenv("PATH") or "/usr/bin:/bin",
	}, ":"),
}

local function sh_quote(s)
	return "'" .. tostring(s):gsub("'", "'\\''") .. "'"
end

local function remote_cmd(argv, cwd)
	local parts = {}
	for i, a in ipairs(argv) do
		parts[i] = sh_quote(a)
	end
	local cmd = table.concat(parts, " ")
	if cwd then
		return "cd -- " .. sh_quote(cwd) .. " && " .. cmd
	end
	return cmd
end

local function run(argv, opts)
	opts = opts or {}
	local exec_opts = { env = exec_env }
	if not opts.stderr then
		exec_opts.stderr = false
	end
	if opts.host then
		local cmd = opts.shell and argv or remote_cmd(argv, opts.cwd)
		return rex.exec({ "ssh", "-o", "BatchMode=yes", "-o", "ConnectTimeout=5", "-T", "--", opts.host, cmd }, exec_opts)
	end
	exec_opts.cwd = opts.cwd
	return rex.exec(argv, exec_opts)
end

local function tilde(path, target_home)
	local h = target_home or home
	if h ~= "" and (path == h or path:sub(1, #h + 1) == h .. "/") then
		return "~" .. path:sub(#h + 1)
	end
	return path
end

local function pick(prompt)
	local id, why, detail = rex.ui.pick(prompt)
	if id == nil and why ~= "cancelled" then
		rex.log("warn", prompt.title .. ": " .. tostring(why) .. (detail and (" " .. detail) or ""))
	end
	return id
end

-- prefix g: projects ----------------------------------------------------------

local project_roots = {
	{ sub = "/Repositories/github.com", depth = "2" },
	{ sub = "/Experiments", depth = "1" },
}

local function session_ids_by_label()
	local by_label = {}
	local list = rex.call("session.list")
	for _, s in ipairs((list and list.sessions) or {}) do
		by_label[s.label] = by_label[s.label] or s.session_id
	end
	return by_label
end

local function project_items(open, host)
	local items = {}
	local function add_item(path, root_dir, target_home)
		local name = path:match("[^/]+$")
		items[#items + 1] = {
			id = path,
			-- owner/repo for GitHub checkouts, the folder name for experiments.
			title = path:sub(#root_dir + 2),
			subtitle = tilde(path, target_home),
			icon = "folder",
			detail = open[name] and "open" or nil,
		}
	end

	if not host then
		for _, root in ipairs(project_roots) do
			local root_dir = home .. root.sub
			local r = run({ "find", root_dir, "-mindepth", root.depth, "-maxdepth", root.depth, "-type", "d" })
			for path in ((r and r.stdout) or ""):gmatch("[^\n]+") do
				add_item(path, root_dir, home)
			end
		end
	else
		local cmds = { 'printf "%s\\n" "$HOME"' }
		for _, root in ipairs(project_roots) do
			cmds[#cmds + 1] = 'find "$HOME"' .. sh_quote(root.sub) .. " -mindepth " .. root.depth .. " -maxdepth " .. root.depth .. " -type d 2>/dev/null"
		end
		cmds[#cmds + 1] = "true"
		local r = run(table.concat(cmds, "; "), { host = host, shell = true })
		local target_home
		for line in ((r and r.stdout) or ""):gmatch("[^\n]+") do
			if not target_home then
				target_home = line
			else
				for _, root in ipairs(project_roots) do
					local root_dir = target_home .. root.sub
					if line:sub(1, #root_dir + 1) == root_dir .. "/" then
						add_item(line, root_dir, target_home)
						break
					end
				end
			end
		end
	end

	table.sort(items, function(a, b)
		return a.title < b.title
	end)
	return items
end

rex.action({
	name = "sessionizer",
	title = "Go to Project…",
	run = function(ctx)
		local open = session_ids_by_label()
		local dir = pick({
			title = "Go to project",
			placeholder = "Filter projects",
			items = project_items(open, ctx.server),
		})
		if dir == nil then
			return
		end

		local name = dir:match("[^/]+$")
		local session = open[name]
		if not session then
			local created, err = rex.call("session.create", {
				label = name,
				initial_windows = {
					{ layout = rex.layout.block({ flavor = shell_flavor, options = { cwd = dir } }) },
				},
			})
			if not created then
				rex.log("warn", "sessionizer: couldn't create " .. name .. ": " .. tostring(err))
				return
			end
			session = created.session_id
		end
		rex.client.queue("session.select", { session_id = session })
	end,
})
rex.bind("cmd+g", "sessionizer")

-- prefix e: worktrees ---------------------------------------------------------

-- Working directory of the focused pane's foreground program (the shell, or
-- e.g. nvim), like tmux's pane_current_path. Rex's own `pwd` needs the shell
-- to report its directory, which this zsh setup doesn't.
local function process_cwd(p)
	if not p then
		return nil
	end
	if p.foreground and p.foreground.cwd then
		return p.foreground.cwd
	end
	for _, a in ipairs(p.ancestors or {}) do
		if a.cwd then
			return a.cwd
		end
	end
	return p.child and p.child.cwd or nil
end

local function focused_process(ctx)
	local p = ctx.block_id and rex.block.call(terminal, "process", { block_id = ctx.block_id })
	if not p then
		return nil, nil
	end
	return process_cwd(p), p.home
end

-- Return the worktree path containing `dir` (longest match wins, in case one
-- worktree lives inside another).
local function worktree_for_path(dir, worktrees)
	if not dir then
		return nil
	end
	dir = dir:gsub("/+$", "")
	local best, best_len
	for _, wt in ipairs(worktrees) do
		local root = wt.path:gsub("/+$", "")
		if (dir == root or dir:sub(1, #root + 1) == root .. "/") and (not best_len or #root > best_len) then
			best, best_len = wt.path, #root
		end
	end
	return best
end

-- Find which worktree (if any) a window is in, preferring its focused terminal
-- pane and falling back to its other terminal panes.
local function window_worktree(w, worktrees, known_cwds)
	local blocks, seen = {}, {}
	local function check(block_id)
		if not block_id or seen[block_id] then
			return nil
		end
		seen[block_id] = true
		local dir = known_cwds[block_id]
		if dir == nil then
			dir = process_cwd(rex.block.call(terminal, "process", { block_id = block_id }))
		end
		return worktree_for_path(dir, worktrees)
	end

	for _, layer in ipairs(w.layers or {}) do
		for _, b in ipairs(layer.blocks or {}) do
			if b.creator_name == terminal and b.block_id then
				if b.block_id == w.focused_block_id then
					local wt = check(b.block_id)
					if wt then
						return wt
					end
				else
					blocks[#blocks + 1] = b.block_id
				end
			end
		end
	end

	for _, block_id in ipairs(blocks) do
		local wt = check(block_id)
		if wt then
			return wt
		end
	end
	return nil
end

-- `git worktree list --porcelain`, without bare entries, as { path, branch }.
local function list_worktrees(cwd, host)
	local r = cwd and run({ "git", "worktree", "list", "--porcelain" }, { cwd = cwd, host = host })
	if not (r and r.ok) then
		return nil
	end
	local worktrees, current = {}, nil
	for line in (r.stdout .. "\n"):gmatch("([^\n]*)\n") do
		local path = line:match("^worktree (.+)")
		if path then
			current = { path = path, branch = "" }
		elseif current and line:match("^branch ") then
			current.branch = line:gsub("^branch refs/heads/", ""):gsub("^branch ", "")
		elseif current and line == "detached" then
			current.branch = "(detached)"
		elseif current and line == "bare" then
			current.bare = true
		elseif current and line == "" then
			if not current.bare then
				worktrees[#worktrees + 1] = current
			end
			current = nil
		end
	end
	return worktrees
end

-- "New worktree…": the last row of the worktree picker.
local new_worktree_id = ":new-worktree" -- can't clash with a path

-- Ask for a branch, then add its worktree at ~/.worktrees/<project>/<branch>.
-- Offers local and remote branches without a worktree yet; typing a name that
-- isn't listed creates that branch from HEAD. Returns the new worktree's path.
local function add_worktree(cwd, worktrees, target_home, host)
	local used = {}
	for _, wt in ipairs(worktrees) do
		used[wt.branch] = true
	end

	local items, seen, remote_branch, local_branch = {}, {}, {}, {}
	local refs = run({ "git", "for-each-ref", "--format=%(refname)", "refs/heads", "refs/remotes" }, { cwd = cwd, host = host })
	local stdout = (refs and refs.stdout) or ""
	for line in stdout:gmatch("[^\n]+") do
		local b = line:match("^refs/heads/(.+)$")
		if b then
			local_branch[b] = true
			if not used[b] and not seen[b] then
				seen[b] = true
				items[#items + 1] = { id = b, icon = "branch" }
			end
		end
	end
	for line in stdout:gmatch("[^\n]+") do
		local short = line:match("^refs/remotes/(.+)$")
		if short then
			local name = short:match("^[^/]+/(.+)$")
			if name and name ~= "HEAD" and not used[name] and not seen[name] then
				seen[name] = true
				remote_branch[short] = name
				items[#items + 1] = { id = short, title = name, subtitle = short, icon = "globe" }
			end
		end
	end

	local answer = pick({
		title = "New worktree",
		placeholder = "Branch, or a new branch name",
		confirm = "Add worktree",
		allow_other = true,
		items = items,
	})
	if answer == nil then
		return nil
	end

	-- argv after `git worktree add`, given the path.
	local branch, args
	if type(answer) == "table" then
		branch = answer.text:match("^%s*(.-)%s*$")
		if branch == "" then
			return nil, "cancelled"
		end
		if local_branch[branch] then
			args = function(path)
				return { path, branch }
			end -- typed an existing branch
		else
			args = function(path)
				return { "-b", branch, path }
			end
		end
	elseif remote_branch[answer] then
		-- remote/branch: create a local branch tracking it.
		branch = remote_branch[answer]
		args = function(path)
			return { "--track", "-b", branch, path, answer }
		end
	else
		branch = answer
		args = function(path)
			return { path, branch }
		end
	end

	-- The main worktree comes first, and names the project.
	local worktrees_root = (target_home or home) .. "/.worktrees"
	local project = worktrees[1].path:match("[^/]+$")
	local path = worktrees_root .. "/" .. project .. "/" .. branch:gsub("/", "-")
	local argv = { "git", "worktree", "add" }
	for _, a in ipairs(args(path)) do
		argv[#argv + 1] = a
	end
	local r = run(argv, { cwd = cwd, host = host, stderr = true })
	if not (r and r.ok) then
		return nil, "failed", ((r and r.stderr) or ""):gsub("%s+$", "")
	end
	return path
end

rex.action({
	name = "worktrees",
	title = "Go to Worktree…",
	run = function(ctx)
		local host = ctx.server
		local cwd, target_home = focused_process(ctx)
		if not target_home then
			if host then
				local hr = run('printf "%s" "$HOME"', { host = host, shell = true })
				target_home = (hr and hr.ok and hr.stdout ~= "") and hr.stdout or ""
			else
				target_home = home
			end
		end
		local worktrees = list_worktrees(cwd, host)
		if not worktrees then
			rex.log("warn", "worktrees: not in a git repository (" .. tostring(cwd) .. ")")
			return
		end

		-- Match existing tabs by their panes' working directories against the
		-- repo's worktree paths, so tabs don't need custom names.
		local known_cwds = {}
		if ctx.block_id and cwd then
			known_cwds[ctx.block_id] = cwd
		end
		local tabs = {}
		for _, w in ipairs((rex.session.view({}) or {}).windows or {}) do
			local wt_path = window_worktree(w, worktrees, known_cwds)
			if wt_path and not tabs[wt_path] then
				tabs[wt_path] = w.window_id
			end
		end

		local items = {}
		for _, wt in ipairs(worktrees or {}) do
			items[#items + 1] = {
				id = wt.path,
				title = wt.branch,
				subtitle = tilde(wt.path, target_home),
				icon = "branch",
				detail = tabs[wt.path] and "open" or nil,
			}
		end

		items[#items + 1] = { id = new_worktree_id, title = "New worktree…", icon = "plus" }

		local dir = pick({
			title = "Go to worktree",
			placeholder = "Filter worktrees",
			items = items,
		})
		if dir == nil then
			return
		end

		if dir == new_worktree_id then
			local why, detail
			dir, why, detail = add_worktree(cwd, worktrees, target_home, host)
			if dir == nil then
				if why == "failed" then
					-- Show git's complaint (its last line, e.g. "fatal: ...") in the palette.
					rex.ui.pick({
						title = "Couldn't add worktree",
						confirm = "OK",
						items = { { id = "ok", title = (detail or "unknown error"):match("([^\n]*)$") } },
					})
				end
				return
			end
		end

		local window = tabs[dir]
		if not window then
			local created, err = rex.session.new_window({
				layout = rex.layout.block({ flavor = shell_flavor, options = { cwd = dir } }),
			})
			if not created then
				rex.log("warn", "worktrees: couldn't open " .. dir .. ": " .. tostring(err))
				return
			end
			window = created.window_id
			-- HACK: Wait briefly so the Rex app finishes syncing the new window before
			-- the queued session.select runs (otherwise it drops window_id and stays on
			-- the current tab). Remove this once Rex fixes the race.
			run({ "sleep", "0.05" })
		end
		-- Making the tab active on the server doesn't move the app, so ask it to.
		rex.client.queue("session.select", { session_id = ctx.session_id, window_id = window })
	end,
})
rex.bind("cmd+e", "worktrees")

-- Navigation
-- ctrl+h/j/k/l: move pane focus, unless the focused pane runs a program that
-- does its own split navigation; then pass the key through to it. nvim (the
-- rex plugin in rainx0r/nvim) hands focus back with `rex focus` at its edges.
local passthrough = { nvim = true, vim = true, tmux = true }

local function wants_key(ctx)
	-- Function bindings may not get ctx.block_id; without it, Rex uses the
	-- current block.
	local p = rex.block.call(terminal, "process", ctx.block_id and { block_id = ctx.block_id } or {})
	local fg = p and p.foreground
	return fg ~= nil and (passthrough[fg.name] or passthrough[(fg.argv0 or ""):match("[^/]*$")]) == true
end

for key, direction in pairs({ h = "left", j = "down", k = "up", l = "right" }) do
	rex.bind("ctrl+" .. key, function(ctx)
		if wants_key(ctx) then
			return false
		end -- Rex sends the key to the terminal
		-- session.focus_direction stops at layout edges by default; pass wrap = true to wrap.
		local _, err = rex.session.focus_direction({ direction = direction })
		if err then
			rex.log("warn", "focus " .. direction .. " failed: " .. tostring(err))
		end
		return true
	end)
end
