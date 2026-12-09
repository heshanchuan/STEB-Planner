#!/bin/bash
# Headless STEB-Planner demo: planner node + bundled rosbag (--clock) + trajectory monitor.

source /opt/ros/galactic/setup.bash
source /ws/install/setup.bash
BAG=${BAG:-rosbag2_2025_02_25-16_47_27}
BAGDIR=/ws/src/STEB-Planner/rosbags/$BAG
OUT=/tmp/steb_demo; mkdir -p $OUT
echo "[demo] ROS_DOMAIN_ID=${ROS_DOMAIN_ID:-0} bag=$BAG"

ros2 launch /ws/src/STEB-Planner/docker/steb_headless.launch.xml > $OUT/planner.log 2>&1 &
PLANNER=$!
python3 /ws/src/STEB-Planner/docker/traj_monitor.py $OUT/summary.json > $OUT/monitor.log 2>&1 &
MON=$!
sleep 5
ros2 bag play "$BAGDIR" --clock 2>&1 | tail -3
sleep 3
kill -TERM $MON; wait $MON
kill -TERM $PLANNER; sleep 3; pkill -9 -f steb_planner_test 2>/dev/null; kill -9 $PLANNER 2>/dev/null; wait $PLANNER 2>/dev/null

echo "---- planner log (excerpt) ----"
grep -a -m 12 -E "come on|init cost|via_points|steb time cost|STEBOptimizedPoints|ERROR|error" $OUT/planner.log
echo "..."
NCALLS=$(grep -ac "steb time cost" $OUT/planner.log)
NOK=$(grep -a "steb time cost" $OUT/planner.log | grep -ac " ms, 1")
echo "[demo] planner STEB optimisation calls: $NCALLS (success flag=1: $NOK)"
echo "---- monitor ----"
cat $OUT/monitor.log
python3 - "$OUT/summary.json" "$NCALLS" <<'PY'
import json,sys
s=json.load(open(sys.argv[1])); n=int(sys.argv[2])
ok = s["trajectories"]>0 and s["nonempty_trajectories"]>0 and n>0
print("[demo] RESULT: %s" % ("PASS" if ok else "FAIL"))
PY
