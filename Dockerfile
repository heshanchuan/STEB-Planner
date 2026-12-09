# STEB-Planner (RA-L 2025) -- ROS 2 Galactic build + headless rosbag demo.
#
# Build:   docker build --progress=plain -t osrr/heshanchuan__steb-planner:demo .
#
# Run the headless demo (default CMD): launches steb_planner_test (no RViz), plays the bundled
# rosbag with --clock, records every published trajectory + execute_time, prints a summary and
# "[demo] RESULT: PASS|FAIL":
#          docker run --rm --name osrr_steb -e ROS_DOMAIN_ID=186 osrr/heshanchuan__steb-planner:demo
#          docker run --rm --name osrr_steb -e ROS_DOMAIN_ID=186 -e BAG=rosbag2_2024_05_03-16_34_11 \
#              osrr/heshanchuan__steb-planner:demo
#
# Original upstream workflow with RViz (Linux host with X11):
#          xhost +local:docker
#          docker run --rm -it --name osrr_steb -e DISPLAY=$DISPLAY -v /tmp/.X11-unix:/tmp/.X11-unix \
#              osrr/heshanchuan__steb-planner:demo bash
#          # inside: ros2 launch steb_planner steb_planner_test.launch.xml &
#          #         ros2 bag play /ws/src/STEB-Planner/rosbags/rosbag2_2025_02_25-16_47_27 --clock
#
# Notes: Galactic is EOL; the ros:galactic image points apt at snapshots.ros.org/galactic/final,
# which still serves all needed packages (incl. ros-galactic-libg2o). CPU only.

FROM ros:galactic

ENV DEBIAN_FRONTEND=noninteractive \
    MAKEFLAGS=-j3

RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential cmake git \
        libeigen3-dev libopencv-dev libsuitesparse-dev libboost-all-dev libpcl-dev \
        ros-galactic-libg2o ros-galactic-cv-bridge ros-galactic-tf2-geometry-msgs \
        ros-galactic-tf2-eigen ros-galactic-rclcpp-components ros-galactic-geographic-msgs \
        ros-galactic-diagnostic-msgs ros-galactic-unique-identifier-msgs \
        ros-galactic-ament-cmake-auto ros-galactic-ament-lint-auto ros-galactic-ament-cmake-ros \
        ros-galactic-pcl-conversions ros-galactic-rosbag2 ros-galactic-rosbag2-storage-default-plugins \
        ros-galactic-ros2bag ros-galactic-visualization-msgs ros-galactic-nav-msgs \
        python3-colcon-common-extensions python3-rosdep \
    && rm -rf /var/lib/apt/lists/*

COPY code_utils /ws/src/STEB-Planner/code_utils
COPY steb_planner /ws/src/STEB-Planner/steb_planner
WORKDIR /ws

# Install any remaining dependencies declared in package.xml files (EOL distro => --include-eol-distros)
RUN apt-get update \
    && (rosdep init 2>/dev/null || true) \
    && rosdep update --include-eol-distros --rosdistro galactic \
    && rosdep install --from-paths src --ignore-src -r -y --rosdistro galactic \
         --skip-keys "autoware_cmake autoware_lint_common" || true \
    && rm -rf /var/lib/apt/lists/*

RUN . /opt/ros/galactic/setup.sh \
    && colcon build --parallel-workers 3 --cmake-args -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=OFF \
       --event-handlers console_cohesion+ \
    && rm -rf build log

COPY . /ws/src/STEB-Planner
RUN chmod +x /ws/src/STEB-Planner/docker/*.sh /ws/src/STEB-Planner/docker/*.py

CMD ["/ws/src/STEB-Planner/docker/run_demo.sh"]
