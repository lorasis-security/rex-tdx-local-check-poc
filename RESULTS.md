# Validation, 2026-12-19

**Operator-run demo:** On a GCP TDX VM the operator reported a successful
local check. A Rex for Mac screenshot showed `PASS: TDX quote locally verified`
in the remote session. This is an observed UI result, not an independent
appraisal of the VM or proof of session output. No raw quote or machine
identifier is included here. The screenshot did not exercise the later
change-only monitor.

**Repeatable development checks:** These do not require a TDX guest:

| Check | Observed |
|---|---|
| Build, Linux, Go 1.22.2 | `go build -o rex-tdx-check .` succeeded. |
| Offline Go suite | `go test -v ./...` passed all five top-level tests. Includes a simulated happy path, a replay rejection, debug-mode rejection, and real verifier rejection of an unacceptable TCB, expired collateral and unavailable collateral using offline inputs. |
| Lua script in a Lua interpreter, Rex API stubbed | 5 plain-display cases and 7 result-card cases passed. Raw quote reveal is opt-in for the card and disabled in watch mode. |
| Change-only monitor, simulated runner and clock delays | 30 checks, 4 verdict paints (pass, fail, unavailable, recovery), 1 logo and 1 final stop. Different quote bytes with the same verdict did not cause a repaint. |
| Real Rex Server 1.1.0-preview.1 on a non-TDX Linux host | The one-shot card showed `NOT VERIFIED` and exited 2. A captured right-hand watch pane displayed `Reason: unavailable` with the real checker. This exercises the Rex UI path, not a hardware pass. |
| Real binary on the non-TDX runner | Both default and `--show-quote` printed `unavailable`, exit 2. No quote bytes were printed. |
| Static and module checks | `go vet ./...` passed; `go mod verify` reported `all modules verified`. |

The offline positive test simulates the collector and cryptographic verifier.
It does not demonstrate a genuine quote or live Intel PCS access. The latest
monitor has not been independently qualified on TDX hardware.

### Example disposable test configuration (not the operator's VM)

Candidate: one GCP `c3-standard-4` (4 vCPU, 16 GiB), Intel TDX, `europe-west4-a` (Netherlands), Secure Boot, maintenance policy TERMINATE, no automatic restart, Ubuntu 24.04 LTS amd64 TDX-capable image, 20 GiB auto-delete `pd-balanced` NVMe boot disk. No service account, data disk, persistent address or additional verifier VM. Use a disposable network, one ephemeral external IPv4 for outbound HTTPS, and IAP-only SSH ingress restricted to that instance. No public Rex listener. Madrid isn't on the [C3 TDX list](https://docs.cloud.google.com/confidential-computing/confidential-vm/docs/supported-configurations). Listed support does not establish quota or capacity.

**Budget estimate:** about US$0.24/hour before taxes, assuming negligible outbound data and no paid logging, snapshots or licenses. Breakdown: [regional compute estimate](https://costfluent.com/tools/instances/gcp/c3-standard-4) $0.2117/h, [TDX surcharge](https://cloud.google.com/confidential-computing/confidential-vm/pricing) $0.0209/h, [boot disk](https://cloud.google.com/compute/disks-image-pricing) budget $0.004/h, [in-use IPv4](https://cloud.google.com/vpc/network-pricing) $0.005/h. These are estimates, not an account quote. Allow one hour, with a two-hour test budget of about $0.50. Confirm the authorized disposable project, IAP access, exact image ID and live rates before asking for provisioning approval; none has been selected or authorized.

After approval: install signed Rex and the checker, record the server, kernel and tool versions, run the redacted native check, then run `rex do ./check.lua` inside a private test session. Verify the status and base64 display without saving it. Record only versions, outcome, exit status and timing, not the quote or platform identifiers. Delete the test VM and boot disk, release the ephemeral address, remove only the experiment's firewall rule/subnet/network, and verify the labeled inventory has no resources left. Never alter held infrastructure.
