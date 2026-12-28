# Test mods

`legacytest` plays two songs with the scripts and charts of old Psych Engine versions: a 0.4 to 0.7 chart and a 1.0 one, and
`scripts/legacy.lua` and `legacy.hx` with those versions' names. Copy it into the `mods` folder of a test build and run

    MegaMixEngine.exe --smoke 0 legacytest

with `SMOKE_SHOTS=4` and `SMOKE_OUT=<folder>`. `smoke.log` has a PASS or FAIL for each thing, and what a song changed that wasn't put
back. The game exits with 1 if anything failed. Codename Engine's test mods are in `codename/`.
