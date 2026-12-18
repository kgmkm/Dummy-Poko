# Display backend laboratory

This target is separate from the app. The menu app supports both implementations. Build on a Mac you can reach physically. Never run these experiments on a remote-only machine. Save work first. Do not run two display owners at once.

1. Open the lid, use AC power and disconnect external screens. Select Off and quit Dummy-Poko. Verify only the internal panel is active.
2. Run `make research`. The A executable links VirtualDisplay.m. B links CoreDisplayBackend.m instead. Both use DisplayChecks.m and the same Probe.m worker and supervisor.
3. Run `bash research/select.sh auto`. A is preferred. Only a failed compatibility preflight (code 11) can select B. The script stops on an unknown error, failed screen test, or incomplete cleanup.
4. Run `bash research/select.sh simulate-missing-A` to inject code 11 before creation. This does not change the OS. Check for PASS and matching layout.
5. Only after an open-lid pass, run `build/probe-B lid` locally. Close within 15 seconds of Ping and reopen at Glass or after 30 seconds even if silent. If Ping is absent keep the lid open. The clock does not guarantee recovery from a frozen OS. Test remote video separately.
6. Reopen the app after verifying that the temporary screen is gone.

## Scope

B uses inferred CoreDisplay types and settings. No stable ABI is assumed. It refuses any build except arm64 25G83. Successful symbol lookup alone does not prove compatibility. Both implementations depend on the same system display services. A missing Objective-C wrapper and a system-wide refusal to create displays are different failures.

Production selection should persist successful checks by device, OS build, app version, backend and mode. Invalidate after an update. Require local confirmation for retries after an ambiguous failure and never retry through B on a permissions failure. Running a second owner while A is still alive can leave the first display mirrored after teardown.

## Observations on MacBookPro18,4 (25G83)

A used CoreDisplay creation with options and dictionary-based settings in a local debugger trace of a separate test client. B called those operations directly. Both passed the 1080p 60/30 Hz and guard checks with matching layouts in sequential tests. B was selected by simulating an unavailable A. An earlier A check failed at 60 Hz and recovered on retest. There is no evidence yet of an OS where A is absent and B works. No production compatibility claim is implied.
