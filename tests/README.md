# Local checks

Run `make test` as a logged-in user. It builds the app, checks the runtime method signatures and exercises the power policy, including missing sensor data.

Optional integration checks on a Mac within reach:

- `build/check lease` requests a four-second idle display assertion, stops refreshing it, verifies OS expiry, then reacquires and releases it.
- `build/check display` creates a temporary screen. Open the lid and stop any earlier instance first. Expect a brief display reconfiguration. Both requested rates must be observed.
- Install with the lid open. Verify both toggles are off and 30 Hz is selected on first launch, enable both and confirm independent display output. Test 60 → 30 → 60 Hz. Verify the closed-lid cancellation prompt from another client with physical access nearby.
- With AC and adequate charge, compare `make status` and `pmset -g assertions` before and after closing and reopening the lid. Disconnect the client, wait, and reconnect. Check manual lock and unlock. Do not disconnect power unless local recovery is possible.
- With the lid open, verify login opt-in and removal after logout/login. After an OS update confirm both screen rates before leaving the machine unattended.

For sustained testing, compare display off, display only, and server enabled at both refresh rates at the same workload. Record lid state, power source, charge, client activity, thermal pressure, app and WindowServer RSS and restart counts over 24–72 hours. Do not infer energy savings from the refresh rate alone.
