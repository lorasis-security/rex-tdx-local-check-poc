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
