local args = rex.args or {}
local card = args.view == "card"
local watch = card and args.watch == true

local function wordmark()
  local glyphs = {
    {"#   ", "#   ", "#   ", "#   ", "####"},
    {" ## ", "#  #", "#  #", "#  #", " ## "},
    {"### ", "#  #", "### ", "# # ", "#  #"},
    {" ## ", "#  #", "####", "#  #", "#  #"},
    {" ###", "#   ", " ## ", "   #", "### "},
    {"###",  " # ",  " # ",  " # ",  "###"},
    {" ###", "#   ", " ## ", "   #", "### "},
  }
  local colors = {39, 45, 81, 111, 141, 177, 213}
  for row = 1, 5 do
    local strip = "\27[48;5;17m  "
    for i, glyph in ipairs(glyphs) do
      strip = strip .. ("\27[38;5;%dm%s "):format(colors[i], (glyph[row]:gsub("#", "█")))
    end
    print(strip .. " \27[0m")
  end
end

local function draw(title, subtitle, detail, color)
  local width = 46
  local edge = string.rep("─", width)
  if watch then
    io.write("\27" .. "8\27[J")
  else
    wordmark()
  end
  print("\27[" .. color .. "m╭" .. edge .. "╮")
  for _, line in ipairs({
    title, subtitle, detail, os.date(watch and "!State since: %Y-%m-%d %H:%M:%S UTC" or "!Checked: %Y-%m-%d %H:%M:%S UTC"),
    "Scope: this VM, at the time of this check",
  }) do
    print("│ " .. line .. string.rep(" ", width - 1 - #line) .. "│")
  end
  print("╰" .. edge .. "╯\27[0m")
end

local function check()
  -- rex.exec would run on the CLI machine, not necessarily the session host.
  local called, r = pcall(rex.exec.session, { "rex-tdx-check", "--show-quote" }, { timeout = 40 })
  if not called or not r then return 2 end
  if not r.ok then return r.code == 1 and 1 or 2 end
  if r.truncated then return 1 end
  local payload = (r.output or ""):match("^TDX quote locally verified[\r\n]+([A-Za-z0-9+/=%s]+)$")
  local quote = payload and payload:gsub("%s+", "")
  local padding = quote and quote:match("^[A-Za-z0-9+/]+(=*)$")
  if not padding or #padding > 2 or #quote % 4 ~= 0 then return 1 end
  return 0, quote, #quote / 4 * 3 - #padding
end

local function render(code, quote, bytes)
  if code ~= 0 then
    local reason = code == 1 and "verification failed" or "unavailable"
    if card then
      draw("NOT VERIFIED", "Intel TDX local quote check", "Reason: " .. reason, "1;31")
    else
      print(reason)
    end
  elseif card then
    draw("TRUSTED", "Locally verified Intel TDX quote", ("Evidence: TDX DCAP v4 quote (%d bytes)"):format(bytes), "1;32")
    if args.quote == true and not watch then
      print("DCAP quote (base64; private):")
      for i = 1, #quote, 64 do print(quote:sub(i, i + 63)) end
    end
  else
    print("TDX quote locally verified")
    print(quote)
  end
end

if watch then
  io.write("\27[2J\27[H")
  wordmark()
  print("Local checks: 60s apart | Ctrl+C to stop")
  io.write("\27" .. "7")
  print("Waiting for first local check...")
  io.flush()
  local previous
  for _ = 1, 30 do
    local code, quote, bytes = check()
    -- Fresh challenges change quote bytes even when the verdict hasn't changed.
    if previous ~= code then
      render(code, quote, bytes)
      io.flush()
      previous = code
    end
    rex.sleep(60)
  end
  draw("NOT MONITORING", "Demo check limit reached", "Start a new monitor to check again.", "1;33")
else
  local code, quote, bytes = check()
  render(code, quote, bytes)
  if code ~= 0 then rex.stop(code) end
end
