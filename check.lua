-- rex.exec would run on the CLI machine, not necessarily the session host.
local r = rex.exec.session({ "rex-tdx-check", "--show-quote" })
if not r or not r.ok then
  print(r and r.code == 1 and "verification failed" or "unavailable")
  rex.stop(r and r.code == 1 and 1 or 2)
  return
end
local quote = (r.output or ""):match("^TDX quote locally verified[\r\n]+([A-Za-z0-9+/=%s]+)$")
if not quote or not quote:find("%S") then
  print("verification failed")
  rex.stop(1)
  return
end
print("TDX quote locally verified")
print(quote:gsub("%s+", "") .. "")
