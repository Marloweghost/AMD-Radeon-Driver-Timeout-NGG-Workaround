# AMD Radeon Driver Timeout workaround — technical investigation

**Status:** stable in repeated Wardogs gameplay on the author’s RX 7600; independent reproduction pending.  
**Investigation:** October–November 2026; gameplay status updated December 2, 2026.  
**Scope:** recurrent Windows GPU timeouts on one AMD Radeon RX 7600, with emphasis on real, unmodified DirectX 12 game workloads.

## Executive summary

Repeated Driver Timeout events persisted across several AMD driver builds and common troubleshooting measures. Custom Direct3D 12 queue and virtual-memory tests exposed data anomalies, but unresolved cross-queue validation errors prevented their acceptance as valid reproductions of the game failure.

Seven natural WATCHDOG snapshots shared EOP (end-of-pipe) wait/busy and SPI (shader processor input) activity; two forced-reset controls lacked this combination. Investigation shifted to graphics-pipeline progress and the private AMD DX12 user-mode driver setting `OverrideNggLateAllocGs,0`. WinDbg confirmed the selected NGG late-allocation value changing from 63 to 0 in a standalone program. Wardogs, previously subject to TDRs commonly within 5–10 minutes, subsequently ran for about two hours or more and remained stable in additional gameplay reported by December 2.

The evidence supports a practical workaround for this configuration, not a proven deadlock mechanism, hardware defect or universal Radeon fix. See [README.md](README.md) for use and rollback.

## 1. Common troubleshooting methods: outcome and relevance

Outcome labels distinguish reported failure, partial improvement and inconclusive or untested interventions. TDR is a symptom with multiple possible causes; the results below apply to this investigation, not all Radeon systems.

| Method | Outcome in this investigation | Interpretation |
|---|---|---|
| Install an earlier AMD driver or update to a newer one | **Partial.** 26.3.1 and 26.10.1 in Driver Only mode yielded much better periods in some games, but later records still show game TDRs on multiple driver builds. Older drivers may also lack support for newer games. | Version changes can remove a particular driver defect, but no universally stable build was established. |
| Driver Only instead of full Adrenalin | **Partial.** 26.3.1 with Adrenalin produced desktop timeouts around every 10 seconds in one configuration; without Adrenalin, games had stable sessions. 26.10.1 Driver Only ran for hours/sessions, including Assassin's Creed Syndicate (a non-DX12 title with earlier timeouts). Later failures also occurred without Adrenalin or Afterburner. | Strong correlation in some configurations, not evidence that Adrenalin is necessary for the fault. |
| Disable overlays, metrics or third-party monitoring | **Inconclusive as a separately controlled intervention.** Adrenalin/Afterburner were absent during some failures. | Overlay-specific defects really exist; eliminating overlays may help that class, but cannot explain all recorded failures. |
| Clean driver reinstall, DDU / AMD Cleanup Utility | Driver reinstall and installation-mode changes were documented. A separate DDU-only comparison is **not documented**. | Useful when a broken installation or stale components are responsible. No basis to claim repeated cleanup fixes an unchanged code-path bug. |
| Increase `TdrDelay` (e.g. 8 seconds) | **Failed.** It was already set to 8 and the timeout recurred. It delayed recovery rather than preventing the hang. | Changes the watchdog's tolerance; it does not make stalled GPU work complete. |
| Increase `TdrDdiDelay`, change `TdrLimitCount`, or disable TDR entirely | No controlled outcome recorded; **mechanism mismatch** for a persistent underlying stall. | These alter detection/recovery policy, not command execution. Disabling recovery can turn a recoverable TDR into a persistent freeze. Not recommended. |
| Disable hardware-accelerated GPU scheduling (HAGS) | Reported amongst unsuccessful real-game interventions; `HwSchMode=1` was later observed. | Changes scheduling path/timing, but did not establish the target game fix. Exact hardware scheduling state should not be inferred from a registry entry alone. |
| Disable Multiplane Overlay (MPO) | MPO-related fixes were already partly installed. Their exact complete set and a standalone counterfactual are not retained. **Inconclusive.** | MPO primarily concerns presentation/composition. It may solve separate desktop/video faults; it does not directly repair NGG geometry allocation. |
| Disable SAM / Resizable BAR | **Partial.** In early October, two sessions lasted roughly an order of magnitude longer but still crashed and each yielded two WATCHDOG dumps separated by about a minute. | Changes memory placement/access patterns and timing. Association with frequency is not proof of a BAR or page-table root cause. |
| Reduce GPU clock | **Partial / insufficient.** A cap of 2400 MHz was tried; reduced clocks did not eliminate the targeted TDR. | May reduce instability or change pipeline timing and load. Cannot be regarded as correction of an invalid synchronization or allocation policy. |
| FPS cap / lower rendering workload | Reported among unsuccessful interventions; at most a delay in some conditions. | Can alter how often a problematic overlap occurs, without removing its cause. |
| Disable FSR | FSR was disabled in Wardogs; timeouts were still a concern and subsequent experimental profiles did not solve them. Isolated effect on failure rate/FPS was not measured. | Changes shader workload/resolution, not a direct NGG late-allocation override. |
| Disable ray-query-related features or DirectStorage | Prior game-test summaries report these among unsuccessful interventions. Exact flags and per-run time-to-failure are not retained. | Worth testing for workload-dependent faults, but no elimination of the investigated failure was shown. |
| Disable ray tracing / change graphics quality | Workload sensitivity and ray tracing were discussed. No clean isolated quantitative comparison survives in the record. **Inconclusive.** | Ray tracing can alter compute/graphics overlap and resources even if the failing signal is elsewhere. |
| Browser hardware acceleration off | A possible mitigation for secondary desktop/browser failures; no independent successful prevention of the primary game TDR recorded. | Does not directly change the game's geometry submission path. |
| Clear shader caches, verify game files, reinstall Windows, reset BIOS, switch DX11/DX12 | No sufficient isolated test record here. **Not classified as failures.** | Potentially relevant to other mechanisms, but not evidence of a fix or refutation of this one. |
| PSU, cabling, temperatures, RAM, undervolt, PCIe link, hardware replacement | Hardware troubleshooting was outside the scope of this software investigation; hardware causes were not ruled out. | These are legitimate checks for other timeout causes. This document does not certify the hardware as healthy. |

Microsoft documents TDR registry keys for driver testing/debugging, not routine end-user fixes [1–2]. AMD's own 26.9.2, 26.10.1 and 26.10.2 release notes identify intermittent crashes/timeouts in Assassin's Creed Black Flag Resynced on RX 7000 products; the issue was still listed in 26.11.2 [3–6]. These release notes support the existence of a software-side problem in that title, but do not identify the same causal chain as Wardogs. AMD also documented specific overlay/HAGS problems fixed in 26.10.2. Those are additional examples of why all TDRs must not be treated as one error.

### Mechanism mismatch

Increasing or disabling TDR changes recovery policy, not GPU forward progress. Suppressing notifications and dumps changes reporting, and manually resetting the driver only addresses the aftermath. Cache clearing or reinstalling unchanged code cannot be assumed to fix a persistent scheduling defect unless installation/cache state is itself the trigger. Underclocking, FPS caps and presentation changes can mitigate load-dependent triggers without correcting their cause. Microsoft reserves TDR registry settings for targeted driver-development testing [2].

## 2. Environment and symptoms

### 2.1 Hardware and software

- GPU: AMD Radeon RX 7600, PCI vendor/device `1002:7480` (Navi 33 / GFX11, RDNA 3), 8 GB VRAM.
- Primary real-game target: Wardogs (Direct3D 12, kernel-level anti-cheat reported). Earlier target: Assassin's Creed Black Flag Resynced. Assassin's Creed Syndicate was used in earlier driver stability observations.
- Windows environment changed during the research. Earlier logs and the ten small dump headers identify build 26300; the later PIX and driver-verification environment identified build 26100. Do not conflate these versions.
- November 11 control: AMD 26.10.2 Driver Only. In the November 26 KMD inspection the installed driver version was `32.0.32029.2010`. Later verified DX12 UMD: `32.0.32012.2034`, with a full Adrenalin installation reported after installing the relevant driver package.
- Earlier Wardogs crash contexts showed AMD 26.3.1 / internal version `32.0.23033.1002`, with D3D12 device removal reasons.
- Historical OS values: `TdrDelay=8`, `HwSchMode=1`; no explicit `TdrLevel`, `TdrDdiDelay`, or `EnablePreemption` was present in the inspection output. DxDiag later reported graphics preemption at Primitive and compute preemption at Dispatch. These are advertised capabilities, not proof of all internal preemption modes.
- I also observed a `0x9F` BSOD associated with `HDAudBus.sys` after several consecutive TDRs without a reboot. Its causal relationship to the GPU failures is unknown.

### 2.2 Primary and secondary failures

A recurring sequence was an initial crash in a game, followed quickly by further loss of GPU output even with a browser open. Several timeouts could precede a BSOD. A possible model is:

```text
initial GPU progress failure
          |
          v
scheduler detects stalled work --> TDR / reset
          |
          v
possible incomplete recovery or persistent triggering state
          |
          v
secondary timeout(s), possibly escalation
```

The first link (timeout detection/recovery) is expected WDDM behavior. The persistent-state link is a hypothesis. Repeated hangs may also be independent events, and Windows itself has an escalation policy: engine timeouts (0x141) are not generally counted as adapter hangs (0x117), but failed engine recovery can escalate; repeated adapter hangs or failed recovery may yield 0x116 [1,7]. An increasing number of TDRs and subsequent BSOD therefore do **not** by themselves prove accumulating memory corruption.

The target is prevention of the initial hang; prevention of follow-on failures is conditional on their causal relationship.

## 3. Earlier real-game and driver experiments (October–12 November)

### 3.1 RGD and the GPU virtual memory hypothesis

Earlier Black Flag research collected approximately 26 Radeon GPU Detective (RGD) GPU-page-fault reports in the earlier investigation. The two archived RGD files supplied for comparison were Black Flag captures from 16 October, not Wardogs captures. The earlier analysis reported all 26 GPU page faults at address zero, spanning five compute PSOs (20 DispatchIndirect and six Dispatch). The two available captures were decoded as follows; these are prior analysis results, not a new independent decode. 

| RGD observation | 19:14 | 21:35 |
|---|---:|---:|
| Fault VA | `0x0` | `0x0` |
| GCVM_L2_PROTECTION_FAULT_STATUS | `0x007013BD` | `0x00A013BD` |
| VMID | 7 | 10 |
| UTCL2 client ID | `0x9` | `0x9` |
| Wave records / PC = 0 | 233 / 233 | 8 / 8 |
| Capture SGPR / VGPR data | Disabled | Disabled |

The client was interpreted as SQC instruction fetch using GFX11 driver definitions. PC=0 and the page-fault state were captured after the failure; they do not prove that the original shader jumped to zero. Missing operand data and incomplete disassembly prevented identification of the faulting operation. A GPU page fault may reflect an invalid shader access, unavailable memory or a driver/hardware issue [8]. No identity with the Wardogs stall was established.

There was an initial hypothesis of GPUVA remapping / stale translations or synchronization between paging, graphics, and compute queues. Preliminary artificial Fault Oracle behavior included resource-lifetime violations; it was not a valid reproduction. GPUVM Guard v0.2/v0.3 verified 2,500/2,500 jobs, but without sustained outstanding-work overlap; these passes did not adequately test the intended race.

Later Fault Lab v0.7.1 made backlog and pre/post input checks visible:

| Workload | Bad outputs / 64 | Bad post input probes / 64 | Bad pre probes / 64 |
|---|---:|---:|---:|
| Single queue + NULL map | 0 | 0 | Not measured |
| Split queues + NULL map | 16 | 22 | Not measured |
| Split + direct remap, mode A | 0 | 15 | Not measured |
| Split + direct remap, CPU-serialized mode C | 0 | 0 | Not measured |
| Split + pre/post probes, mode A | 3 | 16 | 1 |

The failing outputs included the checksum for 16,384 zero-valued input words. Heaps were not reused, ruling out reuse of a backing heap as the demonstrated cause in this test.

### 3.2 The decisive negative validation result

On 11–12 November, D3D12 debug validation was examined independently:

| Configuration | ERROR 1047 | WARNING 1328 | Outcome |
|---|---:|---:|---|
| Mode A, GPU-side waits | 46 | 64 | 64/64 outputs appeared correct, despite validation failures |
| Mode C, CPU serialization | 0 | 64 | Cross-queue validation errors disappeared |
| Mode A, CPU gate before mapping | 0 | 64 | Cross-queue validation errors disappeared |
| Mode A, CPU gate after mapping | 58 | 64 | Mapping/resource conflict still reported |

Of the 46 ERROR 1047 messages in mode A, 29 involved mapping while work remained in flight, and 17 involved work while mapping remained in flight. The warning 1328 was associated with committed-buffer creation specifying UAV instead of the effective COMMON initial state. A warning does not independently establish an invalid UAV access.

The intended fence order was:

```text
mapQ.Wait(workFence[previous])
mapQ.UpdateTileMappings(...)
mapQ.Signal(mapFence[current])
workQ.Wait(mapFence[current])
workQ.ExecuteCommandLists(...)
workQ.Signal(workFence[current])
```

Both queues were DIRECT. The queued waits existed in code. Nevertheless, error ID 1047 explicitly exposed a potential resource-use conflict in the test. It remained unknown whether the program misused the API, the debug validation's tracking was insufficient or the runtime/driver's ordering differed from expectations. D3D12 debug mode can also delay dependent command queue submission and change the timing being tested [9–11].

The earlier game experiments with GPU-side queue serialization, forcing compute work onto DIRECT and adding UAV barriers did not eliminate Black Flag TDRs. The official Radeon Developer Panel experiment **Disable compute queue support** reportedly produced intermittent improvement. AMD's documentation explains that its DX12 implementation serializes compute submissions on the graphics queue [12]. Our own substitution was not demonstrated equivalent, and RDP instrumentation may have changed timing/performance. Neither establishes a general async-compute defect.

## 4. WDDM scheduler and KMD settings (26–27 November)

An initial attempt was made to change preemption and paging behavior at the Windows AMD kernel-mode driver layer. The active KMD image had these identifiers:

```text
amdkmdag.sys
File version: 32.0.32029.2010
PE reproducible-build value: 9BC3BBC0
PE checksum: 0561BCDE
Image size: 0568E000
```

The installed INF did not expose the proposed preemption names. Several appeared as UTF-16 strings in the actual driver image. This only demonstrated string presence.

### 4.1 Numbered profiles

| Profile | Recorded intervention | Result / evidence |
|---|---|---|
| 1 | Early profile; complete settings not retained. Earlier records also describe a profile using Unreal Engine reserved-resource/transient-allocator flags. | Game TDR recurred; actual engine flag application was not confirmed. |
| 2 | Proposed `KMD_EnableGfxMidCmdPreemption=0` and `KMD_EnableComputePreemption=0`. | No isolated outcome documented. |
| 3 | `KMD_ComputePreemptionGranularity=200`. | Applied/rebooted, DxDiag still Primitive/Dispatch; game crash recurred. |
| 4 | Proposed `KMD_EnableCWSR=0`. | No isolated result; distinct from the verified `Gmx_EnableCWSR` below. |
| 5–8 | Proposed dispatch tunneling, distinct MES compute VMID, ACE/GFX gang submission and other queue controls. Known candidate names: `KMD_EnableDispatchTunneling`, `KMD_MesUseDifferentVmidCompute`, `KMD_EnableAceGfxGangSubmit`. | No reliable isolated outcomes. |
| 9 | `KMD_EnableRangeInvalidation=0`. | 3/3 VMRemapProbe v0.1 split + NULL runs failed with the null-equivalent output. |
| 10 | `KMD_SinglePacketInvalidation=0` (profile 9 removed). | After reboot, 3/3 split + NULL runs failed at job 1. |
| 11 | `KMD_PagingNode=0`. | After reboot, 3/3 split + NULL runs failed at job 1. |
| Later profile | Further GPUVM/queue changes, including testing idle wait behavior; full mapping not retained. | Additional VMRemapProbe runs still failed; one series failed at jobs 2/3/2, without TDR. |

Profiles 9–11 failed against the synthetic data-error symptom, not necessarily game TDRs. Consumption of many private keys was unverified. Two later KMD experiments prevented normal boot/display and required rollback. These profiles are historical observations, not end-user instructions.

### 4.2 Runtime settings verification from kernel dumps

To distinguish strings from active settings, an offline read-only parser looked for private KMD configuration records inferred from the specific binary above. In the large historical WATCHDOG dump, it reported:

| Inferred setting | Recorded read value | Secondary/internal result if available |
|---|---:|---:|
| KMD_EnableDDAtomicSubmission | 1 | 1 |
| KMD_PreemptionLevelLimit | 0xffffffff | — |
| KMD_EnableDispatchTunneling | 1 | — |
| KMD_EnableGfxMidCmdPreemption | 1 | — |
| KMD_MesUseDifferentVmidCompute | 1 | — |
| KMD_EnableAceGfxGangSubmit | 1 | 1 |
| KMD_ComputePreemptionGranularity | 255 | — |

The parser's layout is reverse-engineered and build-specific, not a documented contract. It could detect multiple/stale objects, and a read value is not proof of a hardware effect. An old dump cannot verify a later profile; absence of a record is inconclusive. The three small 26 November dumps lacked matching records in the earlier scan.

A stronger check was used for CWSR (compute wave save/restore). A candidate GFX configuration object was identified by multiple matching virtual-table RVAs, and its inferred fields were compared between the historical crash dump and a newly collected live kernel dump after setting `Gmx_EnableCWSR=0`:

| Field | Original | After override |
|---|---:|---:|
| TrapHandlerHeap | 0 | 0 |
| CWSRRegionSize | 16,384 (0x4000) | 0 |
| CWSRCombinedSize | 15,515,648 (0xECC000) | 0 |
| CWSRHeapSelect | 0 | 0 |

The inferred configuration store also returned 0, supporting application of the override to these allocations. With CWSR disabled, three v0.3 VMRemapProbe runs still failed; all drained with device-removed reason 0. No conclusion about real-game TDR prevention follows from this lab result.

## 5. D3D12 probes: load, queue ordering and resource visibility

### 5.1 QueueProbe v0.1 and v0.2

v0.1 performed queue/indirect-dispatch and readback tests; v0.2 added graphics passes, larger compute dispatches and greater texture memory use.

| Test | Duration | Verified jobs | Result |
|---|---:|---:|---|
| v0.1 split, indirect, depth 4, GPU-based validation | 10 s | 24,590 | PASS |
| v0.1 split, indirect, depth 8 | 90 s | 1,165,866 | PASS |
| v0.1 split, indirect, allocation churn | 90 s | 48,971 | PASS |
| v0.2 heavy, 1024 groups, 256 MiB requested, GBV | 10 s | 7,053 | PASS |
| v0.2 heavy default, 4096 groups, 2 gfx passes | 90 s | 109,947 | PASS |
| v0.2 heavy, 8192 groups, 256 rounds, 4 gfx passes, 2048 MiB requested | 180 s | 106,940 | PASS |

In the last case, local memory usage was about 2,085 MiB against a 7,365 MiB DXGI budget. Across these initial runs no failure was reproduced. The apparent counts represent completed sampled-output checks, not exhaustive validation of all GPU memory.

A later heavy QueueProbe run in the forced-reset investigation stopped at job 28,600, `DATA_MISMATCH`, with `DEVICE_REMOVED_REASON=0x887A0007` (DXGI_ERROR_DEVICE_RESET). This was a real device-reset condition, but the session included manual/forced TDR work. The available log does not prove the reset was spontaneous. An output mismatch after removal is not an independent reproduction of the game root cause.

Increasing synthetic workload intensity alone did not reliably reproduce the natural game failure within the short tested durations. It is possible for two workloads of equal GPU utilization to stress different queues, memory paths and geometry resources.

### 5.2 VMRemapProbe v0.1: controlled mapping contrast

The test used a one-tile reserved buffer (64 KiB, 16,384 32-bit words), 65 backing heaps (about 4.06 MiB) and a fixed virtual address, with mapping and work submitted on separate DIRECT queues or the same queue.

| Mode | Result |
|---|---|
| Split, 1 job, depth 1, no intermediate NULL map | PASS 1/1 |
| Split, 256 jobs, depth 32, no intermediate NULL map | PASS 256/256 |
| Split, NULL-unmap, depth 32 | Repeated DATA_MISMATCH; `got=cad64fff`, full null signature |
| Split, NULL-unmap, CPU sync | PASS 256/256; backlog 1 |
| Single queue, NULL-unmap, depth 32 | PASS 256/256 |
| Split, NULL-unmap, GBV | D3D12 validation ERROR 1047; invalid run |

The failing split/NULL test usually stopped in the first few jobs and returned `DEVICE_REMOVED_REASON=0x00000000`. The constant `0xcad64fff` matched the output computed from zero input, not proof of physically zeroed VRAM.

### 5.3 v0.2 Audit: pre- and post-dispatch snapshots

v0.2 removed intermediate NULL mappings by default, sampled inputs before/after dispatch, checked readback after the fence and drained outstanding work on failure.

In a 256-job depth-32 split run:

```text
INPUT_MISMATCH job=3 phase=after bad=16384/16384 zero=16384/16384
CHECK job=3 pre=OK dispatch=OK post=BAD
FAILURE_DRAIN_COMPLETE completed=34 device=0x00000000
```

An alternative run after a configuration change reproduced the same pattern at job 5. Depth 1 passed 256/256. The result suggested a time-dependent resource-visibility problem in the harness instead of only a wrong shader calculation.

### 5.4 v0.3 CopyVsShader: independent access methods

To distinguish a broken readback copy from a genuine GPU-visible input change, v0.3 added a sentinel to the post-copy destination and a second compute shader reading the reserved input into a different committed output buffer. The expected sentinel was overwritten, the whole tile read as zero, and the second shader produced the same null signature:

```text
INPUT_MISMATCH job=1 phase=after bad=16384/16384
zero=16384/16384 sentinel=0/16384
SECOND_SHADER_MISMATCH job=1 got=cad64fff nullSignature=16384/16384
CHECK job=1 pre=OK dispatch=OK postCopy=BAD postShader=BAD
FAILURE_DRAIN_COMPLETE completed=32 device=0x00000000
```

In other runs, the first dispatch also failed. Independent read methods seeing zero-equivalent data weigh against a simple isolated CPU readback-copy error. They do not eliminate resource lifetime/state/order bugs in the test itself. The test kept passing when CPU synchronization serialized outstanding jobs.

Default D3D12 runtime and an explicit Agility SDK 620 run also reproduced the data mismatch. The critical control with its debug layer produced:

```text
D3D12_VALIDATION_ERROR id=1047
Resource ... is still referenced by GPU write operations in-flight
on another Command Queue ...
STOP Validation error; this run is invalid
DEVICE_REMOVED_REASON=0x00000000
```

**Conclusion:** a reproducible data anomaly in a workload with unresolved D3D12 validation errors, not a valid reproducer of the game TDR. Outstanding work retired without device removal. A shared GPUVM cause was not established.

## 6. Capture evidence and limitations

- **ETW/WPR:** traces of passing/failing synthetic runs and a forced TDR were collected; they did not establish a causal scheduling violation.
- **WinDbg:** breakpoints can affect scheduling. A debugger-induced TDR was excluded from natural-failure evidence.
- **PIX:** captures confirmed the mapping/work queue and fence sequence. GPU validation crashed in `D3D12SDKLayers.dll` rather than producing a usable validation report, without a corresponding new recorded Display/AMD System event.
- **DRED/RGD:** Wardogs used D3D12Core 1.616.1.0.20250611.6. Crash contexts contained no usable DRED breadcrumbs or page-fault data. No Wardogs RGD capture was obtained; the available RGD data came from Black Flag. Instrumentation can alter performance and failure frequency [13].
- **Unreal Engine flags:** `r.Nanite.Streaming.ReservedResources` and `r.GPUScene.UseReservedResources` were not found as literal strings in the Wardogs executable; there is no evidence these overrides took effect.

The game was not instrumented by the delivered workaround. All standalone probes were run outside the protected game.

## 7. Natural WATCHDOG evidence (26–28 November)

### 7.1 The Windows stack detects the end of progress

The large 26 November 07:27 report showed `VIDEO_ENGINE_TIMEOUT_DETECTED (0x141)`, `amdkmdag.sys` and the WDDM recovery stack. The recorded process context was `dwm.exe`. A later browser/desktop failure can appear in the recovery sequence after a game failure; the current process in a kernel dump is not automatically the origin of the GPU work that caused the earlier hang.

The key frames, in approximate causal order rather than printed stack order:

```text
dxgmms2!VidSchiCheckHwProgress
dxgmms2!VidSchiPrepareToResetEngine
dxgmms2!VidSchiPreemptEngineNodes
dxgmms2!VidSchiWaitForCompletePreemption
dxgmms2!VidSchiResetEngine
```

These establish detection/preemption/reset activity, not the original command, bad instruction or dependency. A responsible-driver owner tag and bucket `LKD_0x141_IMAGE_amdkmdag.sys` are useful for attribution to the device stack, but do not demonstrate that the specific named instruction caused the failure.

### 7.2 Differential GPU register state

Ten WATCHDOG files were compared using their Windows header codes and decoded AMD secondary diagnostic data, interpreted against GFX11 register definitions [14].

| Snapshot (2026, local time) | Header code | CP_STALLED_STAT2 | CP_BUSY_STAT | SPI activity | Prior classification |
|---|---|---|---|---|---|
| Nov 26 02:59 | 0x141 | 00210000 | 00040000 | Both SEs | Natural |
| Nov 26 03:00 | 0x141 | 00210000 | 00048000 | Both SEs | Natural |
| Nov 26 07:26 | 0x141 | 00210000 | 00040000 | Both SEs | Natural |
| Nov 28 02:32 | 0x141 | 00210000 | 00040000 | SE0 | Natural |
| Nov 28 02:33 | 0x117 | 00210000 | 00040000 | SE0 | Natural |
| Nov 28 03:09 | 0x141 | 00200000 | 00060000 | Both SEs | Natural |
| Nov 28 03:10 | 0x141 | 00200000 | 00060000 | Both SEs | Natural |
| Nov 27 18:03 | 0x141 | Common natural signature absent | — | — | Forced-reset control |
| Nov 27 18:04 | 0x141 | Common natural signature absent | — | — | Forced-reset control |
| Nov 27 18:04 (`WATCHDOG4400`) | 0x1B8 | Common natural signature absent | — | — | Post-reset comparison |

Values are hexadecimal. A dash indicates an unavailable field value. Natural/forced classification is based on the circumstances of capture, not header codes alone.

**Shared decoded indicators in the seven natural snapshots:**

- `CP_STALLED_STAT2 & 0x00200000`: `QU_STALLED_ON_EOP_DONE_PULSE` (waiting for an EOP completion indication).
- `CP_BUSY_STAT & 0x00040000`: `EOP_DONE_BUSY`.
- `GRBM_STATUS & 0x00400000`: `SPI_BUSY` (per-SE SPI mask is `0x08000000`).

The decoded snapshots showed this combination in 7/7 natural snapshots and 0/2 forced-reset controls; the separate late/post-reset snapshot did not share it. Primary snapshots 02:59 and 07:26 showed `GRBM_STATUS=AD40302C` and CP/SPI/SC/DB busy indicators; secondary snapshots could have SC/DB already idle. The earlier analysis reported no latched `GCVM_L2_PROTECTION_FAULT_STATUS` in the fresh November 28 samples; a zero snapshot does not exclude a prior memory fault.

| Consecutive snapshots | CP_RB_RPTR | CP_RB_WPTR | CP_IB1_BASE |
|---|---|---|---|
| Nov 28 02:32 → 02:33 | `0x4A25` | `0x4C00` | `0x3B76C0000` |
| Nov 28 03:09 → 03:10 | `0x2025` | `0x2200` | `0x3BAC10000` |

The values were unchanged within each pair (approximately 50.7 s and 18.4 s apart, respectively), while another queue advanced in the prior analysis. This is stronger evidence of a sustained local graphics stall than a single busy-bit snapshot. 

These data are a small, single-system set, and successive captures may originate from the same hang or recovery. The fractions must not be treated as independent statistical samples. Register names describe observed state, not direction of causality: EOP waiting may be the consequence of another blocked stage, and SPI activity is not sufficient to prove the exact stage, wave or buffer involved. Lack of equivalent activity after an artificially forced reset merely distinguishes the observed snapshots; it does not exclude shaders as an eventual trigger.

### 7.3 Shader/trap-handler investigation

This analysis tested whether the recorded program counters belonged to a trap handler, a regular shader, or a user-queue/virtual-memory failure path.

- The KMD configuration and user-queue-manager candidates referenced trap code at RVA `0x117BA20` (size `0xDC8`), but its presence does not establish that a stalled wave was executing it.
- Late snapshots at 03:00 and 07:27 showed interpreted `UTC_ERROR=1`, `FATAL_HALT=1`, `PRIV=1`, with PCs `0x1003BB848` and `0x1000EB848` in different VMIDs. These fields may reflect recovery or aftermath rather than the initial fault.
- PM4-like packets and shader-prefetch ranges associated the latter PC with candidate ES and CS bases at `0x1000EB800`. Extracted AMDGPU ELF sections matched candidate register checksums `0xA6B6145B` (ES) and `0x002DCB4D` (CS). A candidate compute shader performed a buffer store (`buffer_store_format_xyzw`) followed by `s_sendmsg(MSG_DEALLOC_VGPRS)` and `s_endpgm` at offset `0x48`. The saved scalar registers `s12–s15` matched `s3–s6` in all eight reported waves, consistent with the shader’s register-copy sequence. Candidate output buffers were 16 KiB and 4 KiB, filled with `0xFFFFFFFF`. This strengthened the identification of a clear-like secondary workload, not its causal role in the first hang.
- Freed `Vi49` GPUVA pool records were found near candidate indirect-buffer references. A fragment matching part of an AMD allocation object had the same GPUVA but lacked expected leading virtual tables. Teardown, reused memory or reconstruction errors could explain these records; an active use-after-free was not established.

Without verified VMID/command-buffer ownership or a continuous pre-TDR trace, neither the exact stalled shader nor a broken shader instruction could be identified.

### 7.4 ClearProbe: test the candidate shader class

The clear-like workload hypothesis was tested in simple, unprotected D3D11 and D3D12 programs:

| API | Buffer size | Duration | Verified operations | Device removed |
|---|---:|---:|---:|---|
| D3D11 | 4,096 B | 15 s | 60,992 | 0 |
| D3D12 | 4,096 B | 15 s | 1,610,624 | 0 |
| D3D11 | 16,384 B | 15 s | 60,992 | 0 |
| D3D12 | 16,384 B | 15 s | 1,095,168 | 0 |

All passed. This observation argued against a simple deterministic failure of every small buffer clear, but did not replicate the original allocation pressure, mixed pipeline state or exact shader execution schedule.

## 8. UMD settings: from PWS to NGG

The investigation shifted from kernel-wide scheduling changes to **user-mode driver configuration**, using public PAL code and GFX11 headers to guide runtime verification of the Windows DX12 UMD.

### 8.1 Verified driver binary

The verified AMD DX12 UMD:

```text
amdxc64.dll
File version: 32.0.32012.2034
Product version: 8.18.10.0514
PE reproducible-build value: 9CF53CDE
Checksum: 088DB08F
Image size: 0888B000
SHA-256: 50e667db5b584f79ba449b0b1dc4e9717e752dd324ac28ea4e39d7fa23c2ff6f
```

Runtime field changes were verified with WinDbg in a standalone DX12 ClearProbe. The offsets below apply only to this binary. Reading a key, applying an internal setting, programming a hardware register, and preventing real-game failures are distinct levels of evidence.

### 8.2 PWS (pipeline synchronization hypothesis)

The first private UMD setting pursued was `PwsMode`. A version-specific hashed registry name `#3140416126` was identified in the DXC configuration reader. Registering a string value of 0 under the AMD adapter's UMD/DXC registry subkey did not change the internal field:

```text
PWS_REG_FOUND
Type=1  "0"
PWS_LOOKUP_SCOPE=2
PwsMode=1
```

The driver found the registry entry despite the final value remaining 1. It was removed. This distinguishes a recognized override name from an effective source/scope/type/precedence for that setting.

The process-local `amdPalSettings.cfg` override `PwsMode,0` was accepted by the driver:

```text
PWS_CFG_PARSED
"0"
PwsMode=0 PwsMode=0
```

The file mechanism changed the internal value, but a subsequent game test still produced a TDR. The subsequent game test failed to establish a useful workaround; in-game setting application was not measured.

### 8.3 Other graphics settings

At a common initialization breakpoint the standalone probe recorded:

```text
SpiThrottle=1 LockThreshold=1 MaxTiles=1 Postamble=1
SpiCntl2=0001544d

WaitOnFlush=0 LateAllocGS=-1 GSThrottle=0 ReplaceEvents=1
```

These are previously reverse-engineered software field labels, not by themselves hardware register dumps. They supplied hypotheses about resource throttling, pipe flushes and geometry scheduling.

An override that led to `WaitOnFlush=7` was independently confirmed in WinDbg before the game test; **another game crash occurred**. Thus this launch configuration did not eliminate the target issue; in-game setting application was not measured. No reliable isolated gameplay outcome for every throttle/postamble candidate is retained, and those fields are not included in the released config.

### 8.4 NGG late allocation: direct override

The next candidate was `OverrideNggLateAllocGs,0`. A standalone runtime check sampled the candidate original value and override during initialization, followed by the selected final setting:

```text
OriginalLateAlloc=63 Override=0
FinalLateAlloc=0 FinalWaitOnFlush=0
```

Reproduction details for this exact UMD: initialization RVAs `0x45BF72` and `0x45C2A4`; fields `dwo(@r9+0xec)` (selected value), `dwo(@rbx+0x478)` (override), and `dwo(@rbx+0x3d8)` (inferred wait setting). The log verifies software-side application without a binary patch. During the publication review, the supplied DLL’s SHA-256, PE identifiers and both breakpoint RVAs were rechecked against the binary; the first breakpoint precedes the conditional assignment to `[r9+0xec]`, and the second follows final settings processing.

This establishes software application on the verified binary. Subsequent repeated stable gameplay makes this a stronger candidate than an unverified registry entry. The setting is private and unsupported as an end-user interface; future driver versions may ignore, clamp or change its meaning.

## 9. Architecture: why 63 → 0 is plausible

### 9.1 Which resource is affected?

Next Generation Geometry (NGG) is AMD's geometry-processing path. Geometry produces vertex positions and primitive data needed by later pipeline stages. Pipeline stages consume and release shared finite resources as work advances.

The AMD PAL interface documents `nggLateAllocGs` specifically as a late-allocation control for position/primitive allocations, **not** the parameter cache. Its range is limited to 127 [15]. The settings loader permits an override and contains circumstances that explicitly choose zero, including a GFX11 small/harvested-GPU condition; that branch also changes other CU/WGP masks/settings. An additional workaround path uses zero in conjunction with tessellation-distribution requirements [16].

This establishes that zero is a meaningful value in an AMD implementation rather than a nonsensical negative or out-of-range value. It does **not** establish the conditions apply to RX 7600, that the Windows DX12 UMD is identical, or that the full multi-setting workaround in PAL can be safely reduced to one field for every GPU.

### 9.2 The register equation

GFX11 headers define the GS late-allocation field in `SPI_SHADER_PGM_RSRC4_GS` [14]. In the earlier decode, the field is named `SPI_SHADER_LATE_ALLOC_GS`; shift 16, mask 0x007F0000 (seven bits).

For a register word R and selected value L, encoding is:

```text
mask = 0x007F0000
field(L) = (L << 16) & mask
R_new = (R_old & ~mask) | field(L)
```

Substitution:

| L | Encoded field contribution |
|---:|---:|
| 63 | 0x003F0000 |
| 0 | 0x00000000 |
| Maximum 127 | 0x007F0000 |

The arithmetic is exact for the named field. It does not say 63 equals 63 physically resident waves or 63% of any memory; internal hardware semantics may include special encodings. Conceptually, zero changes the late allocation policy, rather than simply disabling all geometry execution.

Crucially, the software value 63 → 0 was observed, **not** the actual before/after hardware register contents. The equation predicts what the field contribution would be if this selected value is passed unchanged to that register.

### 9.3 Candidate dependency model

NGG position/primitive storage is finite. Allocation policy changes when work is admitted or committed relative to downstream consumption and retirement. A plausible failure mode is that outstanding work occupies resources needed for other work to retire, stalling forward progress. Changing late allocation may alter that overlap. No occupancy or dependency graph was measured, so this is a hypothesis, not a derivation of the driver's actual allocation algorithm.

A possible sequence consistent with the captured state is:

```text
geometry/graphics workload admitted under a late-allocation policy
        |
        v
one or more pipeline stages fail to make forward progress
        |
        v
completion (EOP) cannot retire / signal as expected
        |
        v
CP waits for EOP; SPI remains active
        |
        v
WDDM preemption attempt and, eventually, TDR
```

This is **not** a reconstruction of the actual cycle of ownership. We have no traced occupancy/dependency graph, no proven specific resource exhaustion or hardware fault, and no evidence that the NGG setting inevitably causes such a cycle. Zero could prevent the observed symptom by changing timing rather than correcting an underlying bug.

### 9.4 Why load, RT, SAM and cards/versions could appear related

- Heavier scenes tend to change draw/dispatch volume, occupancy and outstanding work. This could increase the chance of a rare allocation/scheduling interaction without high utilization alone being sufficient. The heavy QueueProbe passes support that distinction.
- Ray tracing can change the work mix and the balance of graphics, compute and memory requests. It need not be the faulty unit to affect a stall's probability.
- SAM / Resizable BAR changes CPU access to VRAM and may affect resource placement/transfer behavior. Its observed effect on failure frequency is compatible with a timing-sensitive defect, but neither proves nor directly follows from the NGG hypothesis.
- Different RDNA configurations, CU/WGP resources, driver defaults, shader workloads and other driver settings can change the selected allocation limit or its consequences. These variables could account for why reports span several RX models/drivers, but only RX 7600 and one verified DX12 UMD have been tested with this exact override.
- Adrenalin/overlay work may add scheduling pressure or produce separate failures. The full installation present in the later successful session makes it less likely that removing Adrenalin was the entire explanation for that session. It does not rule out separate Adrenalin bugs.

In short: the observations are compatible with this hypothesis, not a logical derivation of it. Compatibility is weaker than causal proof.

## 10. Practical results

Use the [README launch instructions](README.md#quick-start) to apply the single `OverrideNggLateAllocGs,0` setting. The distributed launchers use process-local environment inheritance [17]; they do not change driver or game files.

| Condition | Observed |
|---|---|
| Earlier comparable Wardogs sessions | TDR commonly after 5–10 min |
| First NGG override session | At least three times longer; no TDR or new WATCHDOG dump reported; game exit may have been manual |
| Later NGG override session | About two hours or slightly more without a TDR |
| Additional gameplay (reported December 2) | Continued stability in Wardogs; total hours not recorded |
| Driver installation | Full Adrenalin present during later testing |

The maintainer considers the workaround stable for Wardogs on the tested system after repeated use. The two-hour session exceeds the earlier typical failure times by 12–24 times, but it ended without a recorded TDR (right-censored); this is not a measured failure-rate improvement. Controlled comparison and independent tests are still needed. FPS/frame-time impact was not measured.

## 11. Remaining questions and community verification

A useful independent report records GPU model, driver and Windows build, graphics API, game, settings, launcher, approximate time to failure before and after the override, and performance or visual regressions. Compare ordinary sessions with other settings unchanged where practical. A return-to-stock test is optional, not a requirement to deliberately cause a crash. Report negative results too. See the [Compatibility report template](.github/ISSUE_TEMPLATE/compatibility-report.md).

| Open question | Current status |
|---|---|
| Does the protected game inherit the override and program the expected register? | Software value verified only in the standalone UMD test; no game-side or hardware-register trace. |
| Is the stall a resource deadlock, starvation, firmware bug or another timing-sensitive issue? | Unresolved; busy flags and the response to the override are not a causal proof. |
| Does the override help other games, APIs, GPUs or driver builds? | Unknown. Wardogs is the only game with positive repeated observations. |
| Does it prevent independent desktop/browser timeouts? | Not independently tested. |
| Are Black Flag page faults, Wardogs EOP/SPI stalls and VMRemap data anomalies the same defect? | Not demonstrated. |

Do not attach debuggers to protected games or deliberately use invalid GPU workloads as a test of the fix. Publish sanitized findings rather than raw memory dumps or proprietary binaries.

## 12. Evidence provenance and sources

### Local investigation records (summarized, not distributed)

- October driver installation and SAM observations; earlier Black Flag Radeon GPU Detective investigation.
- AMD RX 7600 GPUVM sync-gate report, 2026-11-11; D3D12 validation findings, 2026-11-12, including the 64-job debug InfoQueue records and CPU gate controls.
- QueueProbe v0.1/v0.2 and VMRemapProbe v0.1/v0.2 Audit/v0.3 CopyVsShader console output and read-only parser sources.
- Ten WATCHDOG files from November 26–28, the November 26 07:27 WinDbg report and dump-scan excerpts. Header codes and module identifiers were rechecked; decoded register fields are from the earlier secondary-data analysis.
- Wardogs CrashContext snippets, PIX and system event results, D3D12 debug layer outputs, local WinDbg/UMD configuration verification logs.
- Gameplay observations through December 2, 2026 (additional stability reported without a cumulative duration).

Earlier exact settings, timestamps and per-run results are not always available. Missing or inconclusive results are labeled rather than reconstructed. The register masks and DLL identity were checked for publication; the historical AMD diagnostic block decoding and gameplay reports are summarized from the prior investigation, not independently reproduced here.

### Primary technical references

1. Microsoft — [WDDM support for Timeout Detection and Recovery](https://learn.microsoft.com/en-us/windows-hardware/drivers/display/timeout-detection-and-recovery).
2. Microsoft — [TDR registry keys for driver development](https://learn.microsoft.com/en-us/windows-hardware/drivers/display/tdr-registry-keys).
3. AMD — [Adrenalin 26.9.2 release notes](https://www.amd.com/en/resources/support-articles/release-notes/RN-RAD-WIN-26-9-2.html).
4. AMD — [Adrenalin 26.10.1 release notes](https://www.amd.com/en/resources/support-articles/release-notes/RN-RAD-WIN-26-10-1.html).
5. AMD — [Adrenalin 26.10.2 release notes](https://www.amd.com/en/resources/support-articles/release-notes/RN-RAD-WIN-26-10-2.html).
6. AMD — [Adrenalin 26.11.2 release notes](https://www.amd.com/en/resources/support-articles/release-notes/RN-RAD-WIN-26-11-2.html).
7. Microsoft — [0x141 live dump](https://learn.microsoft.com/en-us/windows-hardware/drivers/debugger/bug-check-0x141---video-engine-timeout-detected); [0x116 recovery failure](https://learn.microsoft.com/en-us/windows-hardware/drivers/debugger/bug-check-0x116---video-tdr-failure).
8. AMD GPUOpen — [Radeon GPU Detective manual](https://gpuopen.com/manuals/rgd_manual/help_manual/).
9. Microsoft — [ID3D12CommandQueue::Wait](https://learn.microsoft.com/en-us/windows/win32/api/d3d12/nf-d3d12-id3d12commandqueue-wait); [UpdateTileMappings](https://learn.microsoft.com/en-us/windows/win32/api/d3d12/nf-d3d12-id3d12commandqueue-updatetilemappings).
10. Microsoft — [Dependent command queue synchronization in the D3D12 debug layer](https://learn.microsoft.com/en-us/windows/win32/api/d3d12sdklayers/nf-d3d12sdklayers-id3d12debug1-setenablesynchronizedcommandqueuevalidation).
11. Microsoft — [D3D12 resource barriers and state promotion](https://learn.microsoft.com/en-us/windows/win32/direct3d12/using-resource-barriers-to-synchronize-resource-states-in-direct3d-12); [Tile resources](https://learn.microsoft.com/en-us/windows-hardware/drivers/display/tile-resources).
12. AMD GPUOpen — [Radeon Developer Panel, Driver Experiments](https://gpuopen.com/manuals/rdp_manual/system/).
13. Microsoft — [Use DRED to diagnose GPU faults](https://learn.microsoft.com/en-us/windows/win32/direct3d12/use-dred).
14. AMD register definitions contributed to Linux — [GFX11 register bit mask header](https://github.com/torvalds/linux/blob/master/drivers/gpu/drm/amd/include/asic_reg/gc/gc_11_0_0_sh_mask.h); [source browser](https://codebrowser.dev/linux/linux/drivers/gpu/drm/amd/include/asic_reg/gc/gc_11_0_0_sh_mask.h.html). Related [GFX11 register offsets](https://github.com/torvalds/linux/blob/master/drivers/gpu/drm/amd/include/asic_reg/gc/gc_11_0_0_offset.h).
15. AMD GPUOpen PAL — [palDevice.h, nggLateAllocGs](https://github.com/GPUOpen-Drivers/pal/blob/dev/inc/core/palDevice.h).
16. AMD GPUOpen PAL — [gfx9SettingsLoader.cpp, NGG allocation overrides and architecture workarounds](https://github.com/GPUOpen-Drivers/pal/blob/dev/src/core/hw/gfxip/gfx9/gfx9SettingsLoader.cpp).
17. Microsoft — [Environment variables and process inheritance](https://learn.microsoft.com/en-us/windows/win32/procthread/environment-variables).

The public code and vendor documentation give architectural and diagnostic context. The exact private Windows-driver field interpretations are the result of build-specific local observations, not official AMD documentation.

---

Investigation by the repository maintainer in collaboration with ChatGPT (OpenAI). The maintainer carried out Windows experiments and gameplay testing; ChatGPT assisted with test tools, analysis, hypotheses and documentation. No affiliation with or endorsement by AMD, Microsoft, Valve or the game developer.
