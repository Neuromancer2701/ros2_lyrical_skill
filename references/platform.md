# Platform & deps — Deep Reference

Companion to the Platform & deps section in `SKILL.md`. Per-distro support detail, RHEL/macOS/Debian tier matrix, and the Pixi-on-Windows install walkthrough.

## Per-distro support detail

### Jazzy Jalisco (LTS — released 2024-05-23, EOL May 2029)

- **Tier 1**: Ubuntu 24.04 Noble (amd64/arm64), Windows 10 + VS 2019.
- **Tier 2**: RHEL 9.
- **Tier 3**: Debian Bookworm, macOS, Yocto.
- **Python**: 3.12.
- **C++**: 17.
- **CMake minimum**: 3.22.
- **Gazebo**: Harmonic.

Jazzy is the previous LTS and remains the recommended choice for long-running deployments until Lyrical Luth GAs.

### Kilted Kaiju (non-LTS — released 2025-05-23, EOL ~Nov 2026)

- **Tier 1**: Ubuntu 24.04 Noble, Windows 10 + VS 2019.
- **Tier 2**: RHEL 9.
- **Tier 3**: macOS, Debian Bookworm.
- **Python**: 3.9+ (3.12 on Noble).
- **C++**: 17.
- **CMake minimum**: 3.28.3.
- **Gazebo**: Ionic.
- **Windows install path**: Pixi/Conda (replaces the prior Chocolatey-style instructions).

Kilted is a standard non-LTS release. Use it if you need any of its new features (Route Server, EventsExecutor in rclpy, action recording in rosbag2) and can accept the shorter support window.

### Lyrical Luth (LTS — releasing 2026-05-22, EOL May 2031)

- **Tier 1**: Ubuntu 26.04 Resolute (amd64/arm64), Windows 11 + VS 2022.
- **Tier 2**: RHEL 10.
- **Tier 3**: macOS, Debian Trixie, Yocto, Ubuntu 24.04 Noble.
- **Python**: 3.12 through 3.14.
- **C++**: 20.
- **CMake minimum**: TBD per the final Lyrical release notes; likely 3.28+.
- **Gazebo**: Jetty.

Lyrical is the new LTS once it GAs. New deployments planned for after May 2026 should target Lyrical on Ubuntu 26.04 Resolute.

## RHEL / macOS / Debian tier matrix

ROS 2 has consistently maintained Tier 2 RHEL and Tier 3 macOS/Debian support, but the specific versions shift each release.

- **RHEL**: Jazzy/Kilted target RHEL 9; Lyrical targets RHEL 10. CI matrices need updating between Kilted and Lyrical.
- **macOS**: T3 throughout. Best-effort builds; don't rely on macOS for production robotics.
- **Debian**: Bookworm (12) for Jazzy/Kilted, Trixie (13) for Lyrical. T3 throughout — packaged via apt/dpkg the same way Ubuntu builds are.
- **Yocto**: T3. Embedded builds; integration is per-image, with build recipes maintained out-of-tree.

## Pixi-on-Windows install walkthrough (Kilted+)

The Chocolatey-based Windows install path is no longer recommended starting in Kilted. The new recommendation is Pixi/Conda:

```powershell
# 1. Install Pixi (one-time)
iwr -useb https://pixi.sh/install.ps1 | iex

# 2. Initialize a new workspace
pixi init my_workspace
cd my_workspace

# 3. Add the desired ROS distro
pixi add ros-kilted-desktop      # or ros-lyrical-desktop when GA'd

# 4. Activate the env
pixi shell

# 5. From this shell, ros2 commands work as on Linux
ros2 run demo_nodes_cpp talker
```

The Pixi env is fully isolated; multiple distros can coexist as separate workspaces without conflict.

## Gazebo version pairings

ROS 2 and Gazebo (the new gz_sim, formerly Ignition) release on parallel cadences. The official pairings:

| ROS 2 distro | Gazebo version | gz_*_vendor packages |
|---|---|---|
| Humble | Fortress | gz_fortress_vendor |
| Iron | Garden | gz_garden_vendor |
| Jazzy | Harmonic | gz_harmonic_vendor |
| Kilted | Ionic | gz_ionic_vendor |
| Lyrical | Jetty | gz_jetty_vendor |

Mismatches (e.g., Jazzy + Ionic) produce ABI mismatches at simulation startup. Always use the matching `gz_*_vendor` packages for the user's distro.

## Sources

- https://docs.ros.org/en/rolling/Releases.html — release timeline and EOL table.
- https://docs.ros.org/en/rolling/Releases/Release-Lyrical-Luth.html — Lyrical-specific platform changes.
- https://docs.ros.org/en/rolling/Releases/Release-Kilted-Kaiju.html — Kilted-specific platform changes (Pixi/Conda Windows path).
- https://www.ros.org/reps/rep-2000.html — REP-2000 platform support reference.
