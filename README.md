# Rex: local Intel TDX quote check

One Linux TDX VM, one Rex session. Run `rex do ./check.lua` to request a quote, check it on the same VM and display the outcome. On success, the pane also shows the quote in base64. **This is a local self-check, not a trust decision about the session or its output.** It doesn't authorize anything.

```mermaid
sequenceDiagram
    participant Rex
    participant Check as Local checker
    participant VM as TDX guest interface
    Rex->>Check: rex.exec.session
    Check->>VM: request quote with random report data
    VM-->>Check: quote
    Check->>Check: verify challenge, debug bit and Intel evidence
    Check-->>Rex: local result
```

### Run on an authorized test VM

Use a TDX-capable Linux guest with the `tdx_guest` ConfigFS/TSM provider and a **v4** quote; other formats are refused. The account running Rex needs access to request a TSM report. Don't run the Rex Server as root to work around a missing permission. The VM needs a correct clock and HTTPS access to Intel collateral and revocation services. Use a private, disposable session without terminal recording. Base64 is not redaction: Rex scrollback or session restore can retain the displayed quote. Do not share it.

1. Install [Rex Server for Linux](https://www.superlogical.com/rex/docs/linux/installation) on the guest. Use Go 1.22.2 or later to build from this project directory:

   ```sh
   go mod verify
   go build -o rex-tdx-check .
   mkdir -p "$HOME/.local/bin"
   install -m 0755 rex-tdx-check "$HOME/.local/bin/rex-tdx-check"
   ```

2. Ensure that install directory is on the **Rex session host's** `PATH`. Run `rex-tdx-check` for status only. Run `rex do ./check.lua` from a terminal in the private test session to also display the quote. The script uses [Rex's session-host execution API](https://www.superlogical.com/rex/docs/automate/lua-scripts#running-on-the-sessions-host), not `rex.exec`, which would run where the client is.

| Native exit | Display | Meaning |
|---|---|---|
| 0 | TDX quote locally verified | This invocation passed the local checks. |
| 1 | verification failed | The quote, challenge, policy or collateral couldn't be verified. No positive result. |
| 2 | unavailable | Fresh evidence couldn't be collected. Check TDX, kernel support and guest permissions. |

There is no cached badge and no fixture or “skip verification” switch. The status describes **one invocation**, not all future output.

### What gets checked?

The helper requests a new random 64-byte challenge and checks it against the signed report data. It rejects debug TDs and uses [go-tdx-guest](https://github.com/google/go-tdx-guest) with the embedded Intel trust root, PCS collateral, revocation checks and upstream TCB status checks enabled. The module version is pinned in `go.mod`; the newer pinned revision includes TCB handling not present in the older tagged distribution.

This does **not** match boot measurements to an approved Rex or OS image. There is no claim about an agent, command, result or remote identity. A compromised guest can replace the checker or the displayed result. The host protections and the guest's trust in its own software are different questions. See [Intel TDX](https://www.intel.com/content/www/us/en/developer/tools/trust-domain-extensions/overview.html), [Google CVM attestation](https://docs.cloud.google.com/confidential-computing/confidential-vm/docs/attestation) and [the remote-verifier extension](REMOTE_ATTESTATION.md).

### Reproduce the offline checks

```sh
go test -v ./...
go vet ./...
go run github.com/yuin/gopher-lua/cmd/glua@v1.1.1 test_display.lua
```

Dependency download needs network on the first run; tests don't need Intel PCS, hardware, Rex or a cloud account. Fake providers exist only in tests. Test code compares success text in memory, not as hardware evidence. Policy rejection tests also exercise the actual upstream verifier against its published offline samples, not a new hardware quote. The Lua test substitutes the Rex API; it is **not** a Rex integration test.

License: Apache-2.0. Rex is a separately installed dependency, not bundled with this demo.
