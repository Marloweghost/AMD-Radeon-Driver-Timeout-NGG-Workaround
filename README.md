# AMD Radeon Driver Timeout workaround — NGG Late Allocation (RX 7000 / RDNA 3)

A reversible workaround for recurring AMD GPU Driver Timeout (TDR) crashes in DirectX 12 games. **Working in Wardogs on the author's RX 7600**, with additional stable gameplay after the initial two-hour session. Other games, Radeon models and driver versions need community testing.

This targets a possible graphics-pipeline stall, not the Windows timeout detector. It uses a private AMD driver setting; it is not an official AMD fix or a universal solution for GPU crashes.

## Quick start

Download the complete repository using **Code → Download ZIP**, then extract it. Keep the `config` folder next to the launchers. No installer, administrator access, driver reinstall or reboot is required.

### Steam

1. Close running games and exit Steam completely (**Steam → Exit**).
2. Double-click `Launch-Steam-with-Workaround.cmd`. If Steam is still running, the script asks you to close it.
3. Launch the game normally from Steam.

### Other launchers or standalone games

1. Exit the game and its launcher completely, including background/tray instances.
2. Drag the game's normal `.exe` or its official launcher's `.exe` onto `Launch-Game-with-Workaround.cmd`. Alternatively, double-click the script and paste the EXE path.
3. If you selected a launcher (Epic, GOG, EA, Ubisoft, etc.), launch the game normally from it.

The generic launcher uses Windows PowerShell and the selected EXE's folder as its working directory. It does not accept shortcuts or store URLs. For custom arguments or working directories, use the manual method below. Use the official launch path for games with DRM or anti-cheat; do not bypass their normal startup.

The game must inherit the environment variable from the new launcher process. Existing background processes or service-based startup can prevent this. Non-Steam launch paths remain untested on Windows.

### Undo

Exit the game and its launcher completely, then start them normally. No system or user environment variable is permanently changed. If you separately created a persistent `AMD_CONFIG_DIR` override, remove that separately.

## Tested configuration and results

| Item | Result |
| --- | --- |
| GPU | Radeon RX 7600 (Navi 33 / RDNA 3) |
| Driver verified | AMD DX12 UMD `32.0.32012.2034` (`amdxc64.dll`), full Adrenalin installation present |
| Windows | Windows 11, build 26100 in the verification environment |
| Game | Wardogs, DirectX 12 |
| Before | Repeated TDRs, commonly within 5–10 minutes |
| After | Approximately two hours or more in one session, followed by additional stable play; no further TDR reported with the workaround as of December 2, 2026 |
| Other games / GPUs | Not yet verified; reports welcome |

This is repeated practical success on one system, not a measured failure-rate reduction or proof of permanent stability. Performance and frame-time impact have not been quantified. If the workaround causes a regression or does not help, revert to normal launch.

## What the workaround changes

The launchers set `AMD_CONFIG_DIR` for the newly started process and its descendants. The directory contains `amdPalSettings.cfg` with one line:

```text
OverrideNggLateAllocGs,0
```

This overrides NGG (Next Generation Geometry) late allocation, a control related to position/primitive storage in the geometry pipeline. Restricting this allocation policy may avoid a stall involving shared graphics resources and end-of-pipe completion. WinDbg confirmed the selected value changing from 63 to 0 in a standalone DX12 program; the hardware register and internal value in Wardogs were not directly measured.

Read [INVESTIGATION.md](INVESTIGATION.md) for the diagnostic evidence, failed fixes, WATCHDOG register comparison and architecture analysis. The root cause is not proven. `DXGI_ERROR_DEVICE_HUNG`, `amdkmdag.sys`, `LiveKernelEvent 141` and other TDR symptoms can have unrelated causes, including hardware faults.

## Safety and compatibility

The launchers do not write registry settings, modify game/driver binaries, disable TDR, inject code or attach a debugger. The Steam launcher only reads the installed Steam path. The private PAL setting may be ignored or behave differently on another driver. Online-game/anti-cheat compatibility cannot be guaranteed; follow game rules and revert if startup fails. Do not debug protected games to verify the setting.

## Manual launch (optional)

Open PowerShell in the extracted repository after closing the game and its launcher:

```powershell
$previous = $env:AMD_CONFIG_DIR
try {
    $env:AMD_CONFIG_DIR = (Resolve-Path '.\config').Path
    $exe = 'C:\Games\Example\Game.exe'
    Start-Process -FilePath $exe -WorkingDirectory (Split-Path -Parent $exe)
} finally {
    $env:AMD_CONFIG_DIR = $previous
}
```

Replace the example path with the normal game or launcher executable. Use `-ArgumentList` or a different `-WorkingDirectory` if required. The child process keeps its inherited environment after the parent restores its own.

## Report your results

Open an Issue using the **Compatibility report** template. Please report both success and failure, including GPU, driver, game/API, session durations before and after, SAM/Resizable BAR, ray tracing and any performance or visual regressions. Keep other settings unchanged where practical. Do not deliberately trigger hangs or upload raw memory dumps, proprietary binaries or private information.

## Credits

Investigated and developed by the repository maintainer in collaboration with ChatGPT (OpenAI). The maintainer performed the Windows experiments and gameplay testing; ChatGPT assisted with diagnostic tools, binary and dump analysis, hypothesis development and documentation.

Unofficial community project; not affiliated with or endorsed by AMD, Microsoft, Valve or the game developer.

## License

This project is distributed under the [MIT License](LICENSE).
