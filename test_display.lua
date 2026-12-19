-- Test double for Rex only; no hardware status is printed by this test.
local cases = {
  { {ok=true, output="TDX quote locally verified\r\nYWJj\r\n"}, 0, "TDX quote locally verified", "YWJj" },
  { {ok=false, code=1, output="do not display"}, 1, "verification failed" },
  { {ok=false, code=2}, 2, "unavailable" },
  { nil, 2, "unavailable" },
  { {ok=true, output="garbage"}, 1, "verification failed" },
}
local display = print
for _, c in ipairs(cases) do
  local lines, status = {}, 0
  print = function(s) lines[#lines+1] = s end
  rex = {
    exec = { session = function(args)
      assert(#args == 2 and args[1] == "rex-tdx-check" and args[2] == "--show-quote")
      return c[1]
    end },
    stop = function(code) status = code end,
  }
  dofile("check.lua")
  assert(status == c[2] and lines[1] == c[3] and lines[2] == c[4])
end
display("SIMULATED Rex display: 5 cases passed")

local sample = {ok=true, output="TDX quote locally verified\nYWJjZA==\n"}
local function render(r, show_quote)
  local lines, code = {}, 0
  print = function(s) lines[#lines+1] = s end
  rex = {
    args = {view="card", quote=show_quote},
    exec = {session=function(argv, opts)
      assert(argv[1] == "rex-tdx-check" and argv[2] == "--show-quote" and opts.timeout == 40)
      return r
    end},
    stop = function(c) code = c end,
  }
  dofile("check.lua")
  return code, table.concat(lines, "\n")
end

local code, text = render(sample)
assert(code == 0 and text:find("TRUSTED", 1, true) and text:find("Locally verified Intel TDX quote", 1, true))
assert(text:find("\27[38;5;39m", 1, true) and text:find("\27[38;5;213m", 1, true))
assert(text:find("TDX DCAP v4 quote (4 bytes)", 1, true) and not text:find("YWJjZA==", 1, true))
assert(text:match("Checked: %d%d%d%d%-%d%d%-%d%d %d%d:%d%d:%d%d UTC"))
local shown, full = render(sample, true)
assert(shown == 0 and full:find("YWJjZA==", 1, true))
for _, bad in ipairs({
  {ok=true, truncated=true, output=sample.output},
  {ok=true, output="TDX quote locally verified\nYW=Jj"},
  {ok=true, output="TDX quote locally verified\n"},
  {ok=false, code=1, output=sample.output},
  {ok=false, code=2, output=sample.output},
}) do
  local status, failure = render(bad, true)
  assert(status ~= 0 and failure:find("NOT VERIFIED", 1, true))
  assert(not failure:find("TRUSTED", 1, true) and not failure:find("YWJjZA==", 1, true))
end
display("SIMULATED result card: 7 cases passed")

local counters, paints = {checks=0, sleeps=0}, {}
local events = {}
local old_write, old_flush = io.write, io.flush
print = function(s) events[#events+1] = s end
io.write = print
io.flush = function() end
rex = {
  args = {view="card", watch=true, quote=true},
  exec = {session=function()
    counters.checks = counters.checks + 1
    local checks = counters.checks
    if checks == 2 then return {ok=true, output="TDX quote locally verified\nYQ=="} end
    if checks == 3 then return {ok=false, code=1} end
    if checks == 4 then return {ok=true, truncated=true, output=sample.output} end
    if checks == 5 then error("SIMULATED session error") end
    if checks == 6 then return nil end
    return sample
  end},
  sleep = function(seconds)
    assert(seconds == 60)
    counters.sleeps = counters.sleeps + 1
    paints[counters.checks] = #events
  end,
}
dofile("check.lua")
print, io.write, io.flush = display, old_write, old_flush
assert(counters.checks == 30 and counters.sleeps == 30)
for i=2,30 do
  local changed = i == 3 or i == 5 or i == 7
  assert((paints[i] > paints[i-1]) == changed, "unexpected redraw policy on check " .. i)
end
local all = table.concat(events, "\n")
assert(not all:find("YWJjZA==", 1, true) and not all:find("YQ==", 1, true))
local function count_line(s)
  local n = 0
  for _, line in ipairs(events) do if line:find(s,1,true) then n = n+1 end end
  return n
end
assert(count_line("\27[2J") == 1 and count_line("\27[38;5;39m") == 5)
assert(count_line("TRUSTED") == 2 and count_line("NOT VERIFIED") == 2)
assert(count_line("Reason: unavailable") == 1 and count_line("NOT MONITORING") == 1)
assert(table.concat(events, "\n", paints[30]+1):find("NOT MONITORING",1,true))
display("SIMULATED monitor: 30 checks, 4 verdict paints, 1 logo, 1 final stop")
