# Local checks

Run `make test` as a logged-in user. It builds the app, checks the runtime method signatures and exercises the power policy, including missing sensor data, the 20% cutoff and 22% restart threshold. A separate fake OS layer tests failed renewals, display enumeration errors and identity mismatches without modifying a screen.

Run `make test-menu` to simulate offline, sleeping and mismatched displays, retry exhaustion, stale compatibility results and menu actions. Run `bash research/test-selection.sh` for six mock backend selection cases. None of these checks establish that a remote client can reconnect.

Optional integration checks on a Mac within reach:

- `build/check lease` checks short-lived system and display assertions, including the transition from closed standby to display protection, OS expiry and release.
- `build/check display` creates a temporary screen. Open the lid and stop any earlier instance first. Expect a brief display reconfiguration. Both requested rates must be observed.
- Install with the lid open. Verify all three toggles are off and 30 Hz is selected on first launch, enable both and confirm independent display output. Test 60 → 30 → 60 Hz. Verify the closed-lid cancellation prompt from another client with physical access nearby.
- With AC and adequate charge, compare `make status` and `pmset -g assertions` before and after closing and reopening the lid. Disconnect the client, wait, and reconnect. Check manual lock and unlock. Do not disconnect power unless local recovery is possible.
- With the lid open, verify login opt-in and removal after logout/login. After an OS update confirm both screen rates before leaving the machine unattended.

For sustained testing, compare display off, display only, and server enabled at both refresh rates at the same workload. Record lid state, power source, charge, client activity, thermal pressure, app and WindowServer RSS and restart counts over 24–72 hours. Do not infer energy savings from the refresh rate alone.

## Pending 0.4.0 hardware validation

Keep the Mac within reach with work saved. Record AC settings and other assertions before each run. Do not change system settings silently. Open the lid if reconnection fails.

1. On upgrade, verify that the old result is rejected. Confirm the new build in the report, matching screen layout and nominal rates. Re-enable the virtual screen after the check passes.
2. Close the lid on AC, lock manually and disconnect. Test reconnection at 15 and 60 minutes. Check the power log for sleep and distinguish other active assertions. If the virtual display sleeps, verify `Dummy-Poko Closed Standby` and confirm the display lease returns on wake. If it never sleeps, mark that transition untested.
3. Check that opening the lid and changing display topology restore the intended rate without targeting another screen. While closed, an offline display must not be destroyed or recreated.
4. With a local recovery path, check battery handoff and short power interruptions. Verify no new wake requests when the virtual display is unavailable. A long outage may need physical recovery.
