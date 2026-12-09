---
venue: RAL
year: 2025
repo: heshanchuan__STEB-Planner
url: https://github.com/heshanchuan/STEB-Planner
commit: 5a39d09
paper: A Real-Time Spatio-Temporal Trajectory Planner for Autonomous Vehicles With Semantic Graph Optimization
languages: C++ (ROS 2 ament_cmake), small Python
ros: ROS 2 Galactic
upstream_docker: none
replication_files: Dockerfile, .dockerignore, docker/run_demo.sh, docker/steb_headless.launch.xml, docker/traj_monitor.py
base_image: ros:galactic
gpu_required: "no"
data: bundled (two rosbag2 recordings in rosbags/, 29 MB + 67 MB)
demo: steb_planner_test node (headless) replans on each Autoware Path from the bundled rosbag played with --clock; monitor counts output Trajectory messages and planning time
run_command: docker build --progress=plain -t osrr/heshanchuan__steb-planner:demo . && docker run --rm --name osrr_steb -e ROS_DOMAIN_ID=186 osrr/heshanchuan__steb-planner:demo
result: success
result_detail: "bag 2025_02_25: 192/192 STEB optimisations succeeded, 192 non-empty trajectories (47 pts, ~40 m), mean 33.3 ms; bag 2024_05_03: 304/304, mean 34.4 ms (CPU, load ~4-12)"
fixes: "EOL Galactic: use ros:galactic image whose apt already points at snapshots.ros.org/galactic/final; rosdep update --include-eol-distros; headless launch without RViz; demo shell must use SIGTERM + spin_once loop (background jobs ignore SIGINT)"
image_size: 4.2 GB
build_minutes: 7
work_minutes: 30
date: "2026-12-06"
---

## Summary

STEB-Planner (spatio-temporal elastic band planner, g2o graph optimisation, ROS 2 Galactic, Autoware message types) builds unmodified in a `ros:galactic` container (all 37 colcon packages, incl. vendored Autoware utilities and messages). The headless demo plays the two rosbags bundled in the repo through the planner exactly as the README describes (minus RViz) and records the published trajectories: every incoming path produced a successful optimisation and a non-empty output trajectory, with about 33 ms planning time per cycle on CPU. That is consistent with the paper's real-time claim. CPU only, no GPU needed.

## Repository

- `steb_planner/`: the method. `steb_planner_node.cpp` subscribes to odometry, the Autoware behaviour path (which carries the drivable-area grid) and predicted objects. On each path it runs `STEBPlanner::plan()` (g2o graph of PoseST vertices with velocity, acceleration, kinematics, time, via-point and static/dynamic obstacle edges) and publishes an `autoware_auto_planning_msgs/Trajectory` plus a Float32 execute time.
- `code_utils/`: vendored Autoware packages (autoware_cmake, msgs, motion_utils, tier4_autoware_utils, ...).
- `rosbags/`: two rosbag2 sqlite3 recordings (23 s and 37 s) with path, objects, odometry and tf.
- Dependencies: Eigen, OpenCV, SuiteSparse, g2o (`ros-galactic-libg2o`), Boost. No upstream Docker.

## Steps

1. Read the README, package.xml/CMakeLists and node source. The README targets Ubuntu 20.04 + ROS 2 Galactic (EOL Dec 2022).
2. Pulled `ros:galactic`: its apt source already points at `snapshots.ros.org/galactic/final`, and `ros-galactic-libg2o`, `cv-bridge`, etc. are still installable. The ROS GPG key problem does not apply.
3. Wrote the `Dockerfile` (apt deps, `rosdep update --include-eol-distros` + `rosdep install` ("All required rosdeps installed successfully"), `colcon build --parallel-workers 3`, Release, BUILD_TESTING=OFF). The first build succeeded: "Summary: 37 packages finished [3min 24s]", steb_planner 1 min 12 s, only compiler warnings. Total build about 7 min (host load 4-10, other replications running).
4. Demo scripts: `docker/steb_headless.launch.xml` (upstream launch without RViz), `docker/traj_monitor.py` (subscribes to `/planning/scenario_planning/trajectory` and `/steb_planner_test/debug/execute_time`), `docker/run_demo.sh` (launch, monitor, `ros2 bag play --clock`, summary, PASS/FAIL).
5. First run: `set -u` broke `/opt/ros/galactic/setup.bash` (`AMENT_TRACE_SETUP_FILES: unbound variable`). Removed it.
6. Second run hung after the bag finished. Background jobs of a non-interactive bash ignore SIGINT, so `kill -INT` was a no-op. Switching to SIGTERM still hung because `rclpy.spin()` blocks in C and the Python handler never runs. Fixed with a `spin_once(timeout=0.2)` loop and a SIGTERM/SIGINT flag. I also restructured the Dockerfile so `docker/` is copied after the colcon step and script edits do not trigger a rebuild.
7. Third run: PASS. Ran the second bag as well: PASS.

## Result

Bag `rosbag2_2025_02_25-16_47_27` (default; host load average 4.6):
```
[steb_planner_test-1] >>>>> via_points size : 100
[steb_planner_test-1] [*********] steb time cost: 34.1905 ms, 1
[steb_planner_test-1] >>>>> STEBOptimizedPoints size : 48
...
[demo] planner STEB optimisation calls: 192 (success flag=1: 192)
 "trajectories": 192, "nonempty_trajectories": 192,
 "points": mean 47, "length_m": mean 40.14, "vmax_mps": 7.81,
 "execute_time_ms": {"mean": 33.26, "median": 33.05, "max": 41.68, "min": 30.78}
[demo] RESULT: PASS
```
Bag `rosbag2_2024_05_03-16_34_11` (host load average 4.1):
```
[demo] planner STEB optimisation calls: 304 (success flag=1: 304)
 "trajectories": 304, "nonempty_trajectories": 304,
 "points": mean 37.5 (36-38), "length_m": mean 36.5 (35.4-36.9), "vmax_mps": mean 3.19,
 "execute_time_ms": {"mean": 34.37, "median": 30.59, "max": 64.55, "min": 27.27}
[demo] RESULT: PASS
```
The demo takes about 40 s per bag.

## How to reproduce

```bash
git clone -b osrr-replication https://github.com/OpenSourceRoboticsRepos/heshanchuan__STEB-Planner.git
cd heshanchuan__STEB-Planner
docker build --progress=plain -t osrr/heshanchuan__steb-planner:demo .
docker run --rm --name osrr_steb -e ROS_DOMAIN_ID=186 osrr/heshanchuan__steb-planner:demo
docker run --rm --name osrr_steb -e ROS_DOMAIN_ID=186 -e BAG=rosbag2_2024_05_03-16_34_11 osrr/heshanchuan__steb-planner:demo
```
To view results in RViz, see the Dockerfile header (X11, upstream `steb_planner_test.launch.xml`).

## Limitations / notes

- Visual output (RViz trajectories and obstacle markers, as in README figures) was not inspected; the check is quantitative: every path produced a successful optimisation and a non-empty trajectory.
- In the 2025 bag the output trajectory is nearly identical every cycle (47 points, 40.14 m, 7.81 m/s). This suggests the recorded ego and path barely change in that bag, or that the parameter `current_velocity_for_debug`/`global_plan_velocity_set` dominates the timing. The 2024 bag shows varying trajectories.
- Timings are on a shared host with parallel builds running (load 4-12). The paper's scenario experiments (CARLA/Autoware closed loop, comparisons) are not reproduced; only the bundled rosbag replay is.
